import XCTest

@testable import EngineBridge

/// Runs against the real Rust library. `D2O_REPO_ROOT` is set by scripts/build-studio.sh.
@MainActor
final class EngineSessionTests: XCTestCase {
    private var repoRoot: URL {
        get throws {
            let path = try XCTUnwrap(
                ProcessInfo.processInfo.environment["D2O_REPO_ROOT"],
                "run the tests with scripts/build-studio.sh test")
            return URL(fileURLWithPath: path)
        }
    }

    func testABIVersionMatchesTheHeader() {
        XCTAssertEqual(EngineSession.abiVersion, EngineSession.expectedABIVersion)
    }

    func testMissingProjectIsAReadableError() {
        XCTAssertThrowsError(try EngineSession(projectRoot: URL(fileURLWithPath: "/nonexistent/d2o"))) { error in
            let message = String(describing: error)
            XCTAssertTrue(message.contains("does not exist"), message)
            XCTAssertFalse((error as? EngineError)?.isFatal ?? true)
        }
    }

    func testFolderWithoutProjectFileIsAReadableError() throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("d2o-empty-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        XCTAssertThrowsError(try EngineSession(projectRoot: folder)) { error in
            XCTAssertTrue(String(describing: error).contains("project.json"), "\(error)")
        }
    }

    func testSessionLoadsTheSceneAndTicksWithoutAViewport() throws {
        let session = try EngineSession(
            projectRoot: try repoRoot.appendingPathComponent("examples/basic-scene"))
        defer { session.close() }

        let before = try session.stats()
        XCTAssertEqual(before.objects, 8)
        XCTAssertFalse(before.viewportAttached)
        for _ in 0..<30 { try session.tick() }
        let after = try session.stats()
        XCTAssertEqual(after.ticks, before.ticks + 30)

        XCTAssertThrowsError(try session.resizeViewport(ViewportSize(widthPx: 10, heightPx: 10, scale: 2)))
        XCTAssertThrowsError(try session.requestScreenshot(to: URL(fileURLWithPath: "/tmp/never.png")))
        try session.detachViewport()  // no viewport: allowed, does nothing
    }

    func testInputMovesTheEditorCamera() throws {
        let session = try EngineSession(
            projectRoot: try repoRoot.appendingPathComponent("templates/empty-3d/project"))
        defer { session.close() }
        let start = try session.cameraState()

        try session.pointerMoved(x: 100, y: 100)
        try session.pointerButton(.primary, pressed: true)
        try session.pointerMoved(x: 180, y: 130)
        try session.pointerButton(.primary, pressed: false)
        try session.scroll(dx: 0, dy: 120)
        try session.tick()

        let end = try session.cameraState()
        XCTAssertNotEqual(end.yaw, start.yaw)
        XCTAssertNotEqual(end.pitch, start.pitch)
        XCTAssertLessThan(end.distance, start.distance)
        XCTAssertEqual(end.pivot, start.pivot)
    }

    func testClosedSessionReportsErrorsInsteadOfCrashing() throws {
        let session = try EngineSession(
            projectRoot: try repoRoot.appendingPathComponent("templates/empty-3d/project"))
        session.close()
        session.close()
        XCTAssertFalse(session.isOpen)
        XCTAssertThrowsError(try session.tick())
    }

    func testTwentySessionsCanBeOpenedAndClosed() throws {
        let root = try repoRoot.appendingPathComponent("templates/empty-3d/project")
        for _ in 0..<20 {
            let session = try EngineSession(projectRoot: root)
            try session.tick()
            session.close()
        }
    }

    func testSceneSnapshotDescribesTheLoadedScene() throws {
        let session = try EngineSession(
            projectRoot: try repoRoot.appendingPathComponent("examples/basic-scene"))
        defer { session.close() }
        let json = try session.sceneSnapshotJSON()
        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
        XCTAssertEqual(root["revision"] as? Int, 0)
        XCTAssertEqual(try session.editorState().sceneRevision, 0)
        let scene = try XCTUnwrap(root["scene"] as? [String: Any])
        let objects = try XCTUnwrap(scene["objects"] as? [[String: Any]])
        XCTAssertEqual(objects.count, try session.stats().objects)
        XCTAssertNotNil((root["project"] as? [String: Any])?["name"] as? String)
        XCTAssertNotNil(UUID(uuidString: try XCTUnwrap(objects.first?["id"] as? String)))
    }

    // MARK: Editing

    /// A private copy of the example: these tests edit and save.
    private func scratchProject() throws -> URL {
        let copy = FileManager.default.temporaryDirectory.appendingPathComponent("d2o-bridge-\(UUID().uuidString)")
        try FileManager.default.copyItem(at: try repoRoot.appendingPathComponent("examples/basic-scene"), to: copy)
        addTeardownBlock { try? FileManager.default.removeItem(at: copy) }
        return copy
    }

    private func objects(_ session: EngineSession) throws -> [[String: Any]] {
        let root = try XCTUnwrap(
            JSONSerialization.jsonObject(with: Data(try session.sceneSnapshotJSON().utf8)) as? [String: Any])
        return try XCTUnwrap((root["scene"] as? [String: Any])?["objects"] as? [[String: Any]])
    }

    private func id(named name: String, in session: EngineSession) throws -> String {
        try XCTUnwrap(try objects(session).first { $0["name"] as? String == name }?["id"] as? String)
    }

    func testCatalogListsTheBuiltInComponents() throws {
        let root = try XCTUnwrap(
            JSONSerialization.jsonObject(with: Data(try EngineSession.catalogJSON().utf8)) as? [String: Any])
        let names = (root["components"] as? [[String: Any]])?.compactMap { $0["name"] as? String }
        XCTAssertEqual(
            names,
            [
                "Transform", "MeshRenderer", "Camera", "DirectionalLight", "Collider", "RigidBody", "Health",
                "CharacterMotor", "PlayerInput", "FirstPersonCamera", "KillZone", "Checkpoint",
            ])
    }

    func testEditUndoRedoAndModifiedFlag() throws {
        let session = try EngineSession(projectRoot: try scratchProject())
        defer { session.close() }
        let cube = try id(named: "Cube", in: session)
        XCTAssertFalse(try session.editorState().modified)
        XCTAssertFalse(try session.undo())

        let answer = try session.execute(
            requestJSON: #"{"label":"Rename","commands":[{"type":"rename","id":"\#(cube)","name":"Crate"}]}"#)
        XCTAssertTrue(answer.contains("\"revision\":1"), answer)
        var state = try session.editorState()
        XCTAssertTrue(state.modified && state.canUndo && !state.canRedo)
        XCTAssertEqual(try id(named: "Crate", in: session), cube)
        XCTAssertTrue(try session.sceneSnapshotJSON().contains("\"undoLabel\":\"Rename\""))

        XCTAssertTrue(try session.undo())
        state = try session.editorState()
        XCTAssertTrue(!state.modified && state.canRedo)
        XCTAssertEqual(state.sceneRevision, 2)
        XCTAssertEqual(try id(named: "Cube", in: session), cube)
        XCTAssertTrue(try session.redo())
        XCTAssertEqual(try id(named: "Crate", in: session), cube)
    }

    func testAFailedTransactionChangesNothing() throws {
        let session = try EngineSession(projectRoot: try scratchProject())
        defer { session.close() }
        let cube = try id(named: "Cube", in: session)
        let before = try session.sceneSnapshotJSON()
        let request = """
            {"label":"Bad","commands":[{"type":"rename","id":"\(cube)","name":"Crate"},
             {"type":"reparent","id":"\(cube)","parent":"\(cube)"}]}
            """
        XCTAssertThrowsError(try session.execute(requestJSON: request)) { error in
            XCTAssertTrue(String(describing: error).contains("inside itself"), "\(error)")
            XCTAssertFalse((error as? EngineError)?.isFatal ?? true)
        }
        XCTAssertEqual(try session.sceneSnapshotJSON(), before)
        XCTAssertThrowsError(try session.execute(requestJSON: "{ nonsense"))
    }

    func testSaveAndReopenGiveBackTheSameScene() throws {
        let project = try scratchProject()
        let scenePath = project.appendingPathComponent("scenes/Main.scene.json")
        let untouched = try String(contentsOf: scenePath, encoding: .utf8)
        let session = try EngineSession(projectRoot: project)
        let cube = try id(named: "Cube", in: session)
        let pedestal = try id(named: "Pedestal", in: session)
        let request = """
            {"label":"Edit","commands":[
             {"type":"setProperty","id":"\(cube)","component":"Transform","path":["position","0"],"value":0.1},
             {"type":"createObject","name":"Lamp","parent":"\(pedestal)","components":{"Mystery":{"level":7}}},
             {"type":"addComponent","id":"\(pedestal)","component":"RigidBody"}]}
            """
        let answer = try session.execute(requestJSON: request)
        XCTAssertTrue(answer.contains("\"created\":[\""), answer)
        XCTAssertEqual(try session.selection().count, 1, "the new object is selected")
        XCTAssertEqual(try String(contentsOf: scenePath, encoding: .utf8), untouched, "nothing is written before Save")

        try session.save()
        XCTAssertFalse(try session.editorState().modified)
        let edited = try objects(session)
        session.close()

        let saved = try String(contentsOf: scenePath, encoding: .utf8)
        XCTAssertTrue(saved.contains("0.1,"), "the number is written as typed")
        XCTAssertFalse(saved.contains("0.10000000"), "no float noise in the file")
        XCTAssertTrue(saved.contains("\"Mystery\""))

        let reopened = try EngineSession(projectRoot: project)
        defer { reopened.close() }
        XCTAssertEqual(
            try JSONSerialization.data(withJSONObject: try objects(reopened), options: [.sortedKeys]),
            try JSONSerialization.data(withJSONObject: edited, options: [.sortedKeys]))
        XCTAssertEqual(try reopened.stats().objects, edited.count)
    }

    func testSelectionAndToolsRoundTrip() throws {
        let session = try EngineSession(projectRoot: try scratchProject())
        defer { session.close() }
        let cube = try XCTUnwrap(UUID(uuidString: try id(named: "Cube", in: session)))
        let before = try session.editorState()
        XCTAssertEqual(before.tool, .select)
        XCTAssertTrue(before.grid)

        try session.setSelection([UUID(), cube])
        XCTAssertEqual(try session.selection(), [cube], "unknown ids are ignored")
        XCTAssertEqual(try session.editorState().selectionRevision, before.selectionRevision + 1)

        try session.setTool(.rotate)
        try session.setSpace(.local)
        try session.setGrid(visible: false)
        let after = try session.editorState()
        XCTAssertEqual(after.tool, .rotate)
        XCTAssertEqual(after.space, .local)
        XCTAssertFalse(after.grid)

        // Deleting the selected object empties the selection.
        _ = try session.execute(
            requestJSON: #"{"label":"Delete","commands":[{"type":"deleteObjects","ids":["\#(cube.uuidString)"]}]}"#)
        XCTAssertEqual(try session.selection(), [])
        try session.focusSelection()
        try session.cancelInteraction()
    }

    func testObjectCountStaysExactAcrossManyEdits() throws {
        let session = try EngineSession(projectRoot: try scratchProject())
        defer { session.close() }
        let cube = try id(named: "Cube", in: session)
        let count = try session.stats().objects
        for index in 0..<50 {
            _ = try session.execute(
                requestJSON: #"{"label":"Move","commands":[{"type":"setProperty","id":"\#(cube)","component":"Transform","path":["position","1"],"value":\#(index)}]}"#)
            try session.tick()
        }
        XCTAssertEqual(try session.stats().objects, count)
        for _ in 0..<50 { XCTAssertTrue(try session.undo()) }
        XCTAssertEqual(try session.stats().objects, count)
        XCTAssertFalse(try session.editorState().modified)
    }

    func testTheEngineOpensAProjectThatRecordsItsTemplate() throws {
        // Studio writes a "template" entry in project.json; the engine must not choke on it.
        let copy = FileManager.default.temporaryDirectory.appendingPathComponent("d2o-origin-\(UUID().uuidString)")
        try FileManager.default.copyItem(at: try repoRoot.appendingPathComponent("templates/empty-3d/project"), to: copy)
        addTeardownBlock { try? FileManager.default.removeItem(at: copy) }
        try #"{"schemaVersion":1,"name":"From Template","mainScene":"scenes/Main.scene.json","template":{"id":"empty-3d","version":"1.0.0"}}"#
            .write(to: copy.appendingPathComponent("project.json"), atomically: true, encoding: .utf8)
        let session = try EngineSession(projectRoot: copy)
        defer { session.close() }
        // Empty 3D: a camera and a light, nothing else.
        XCTAssertEqual(try session.stats().objects, 2)
        XCTAssertTrue(try session.sceneSnapshotJSON().contains("\"name\":\"From Template\""))
    }

    // MARK: Play

    func testPlayRunsInItsOwnWorldAndStopLeavesTheSceneUntouched() throws {
        let session = try EngineSession(projectRoot: try scratchProject())
        defer { session.close() }
        let cube = try id(named: "Cube", in: session)
        // An unsaved edit: Play must use the scene as it is now.
        _ = try session.execute(
            requestJSON: #"{"label":"Add Health","commands":[{"type":"addComponent","id":"\#(cube)","component":"Health"},{"type":"setProperty","id":"\#(cube)","component":"Health","path":["initial"],"value":40}]}"#)
        let before = try session.sceneSnapshotJSON()
        XCTAssertEqual(try session.playValuesJSON(), "{}")

        try session.play()
        XCTAssertEqual(try session.editorState().play, .playing)
        XCTAssertThrowsError(try session.play(), "already running")
        for _ in 0..<30 { try session.tick() }
        let values = try XCTUnwrap(
            JSONSerialization.jsonObject(with: Data(try session.playValuesJSON().utf8)) as? [String: [String: [String: Any]]])
        XCTAssertEqual(values[cube.lowercased()]?["Health"]?["current"] as? Double, 40)
        XCTAssertEqual(values.filter { $0.value["Health"] != nil }.count, 1, "only the object with Health reports it")
        XCTAssertEqual(values.count, 8, "every object reports its position")

        // The scene cannot be edited while the game runs.
        XCTAssertThrowsError(
            try session.execute(requestJSON: #"{"label":"Rename","commands":[{"type":"rename","id":"\#(cube)","name":"X"}]}"#)
        ) { XCTAssertTrue(String(describing: $0).contains("Stop the game"), "\($0)") }
        XCTAssertFalse(try session.undo())

        try session.setPaused(true)
        XCTAssertEqual(try session.editorState().play, .paused)
        try session.setPaused(false)
        try session.stop()
        XCTAssertEqual(try session.editorState().play, .stopped)
        XCTAssertEqual(try session.sceneSnapshotJSON(), before, "Stop leaves the edited scene exactly as it was")
        XCTAssertThrowsError(try session.setPaused(true))
        try session.stop()  // stopping twice is harmless
        XCTAssertTrue(try session.undo(), "editing works again")
    }

    func testPlayIsRefusedWithoutAnActiveCamera() throws {
        let session = try EngineSession(projectRoot: try scratchProject())
        defer { session.close() }
        let camera = try id(named: "Camera", in: session)
        _ = try session.execute(
            requestJSON: #"{"label":"Off","commands":[{"type":"setActive","id":"\#(camera)","active":false}]}"#)
        XCTAssertThrowsError(try session.play()) { error in
            XCTAssertTrue(String(describing: error).contains("no active camera"), "\(error)")
        }
        XCTAssertEqual(try session.editorState().play, .stopped)
    }

    func testADisabledBehaviorIsAbsentFromTheGame() throws {
        let session = try EngineSession(projectRoot: try scratchProject())
        defer { session.close() }
        let cube = try id(named: "Cube", in: session)
        _ = try session.execute(
            requestJSON: #"{"label":"Health off","commands":[{"type":"addComponent","id":"\#(cube)","component":"Health"},{"type":"setProperty","id":"\#(cube)","component":"Health","path":["enabled"],"value":false}]}"#)
        try session.play()
        try session.tick()
        XCTAssertFalse(try session.playValuesJSON().contains("Health"))
        try session.stop()
    }

    func testTwentyPlayStopCyclesWithoutAViewport() throws {
        let session = try EngineSession(projectRoot: try scratchProject())
        defer { session.close() }
        let before = try session.sceneSnapshotJSON()
        for _ in 0..<20 {
            try session.play()
            for _ in 0..<5 { try session.tick() }
            try session.stop()
            try session.tick()
        }
        XCTAssertEqual(try session.sceneSnapshotJSON(), before)
        XCTAssertEqual(try session.stats().objects, 8)
    }
}
