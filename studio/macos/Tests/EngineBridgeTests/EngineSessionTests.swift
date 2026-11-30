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
            projectRoot: try repoRoot.appendingPathComponent("templates/empty-3d"))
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
            projectRoot: try repoRoot.appendingPathComponent("templates/empty-3d"))
        session.close()
        session.close()
        XCTAssertFalse(session.isOpen)
        XCTAssertThrowsError(try session.tick())
    }

    func testTwentySessionsCanBeOpenedAndClosed() throws {
        let root = try repoRoot.appendingPathComponent("templates/empty-3d")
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
        XCTAssertEqual(try session.stats().sceneRevision, 0)
        let scene = try XCTUnwrap(root["scene"] as? [String: Any])
        let objects = try XCTUnwrap(scene["objects"] as? [[String: Any]])
        XCTAssertEqual(objects.count, try session.stats().objects)
        XCTAssertNotNil((root["project"] as? [String: Any])?["name"] as? String)
        XCTAssertNotNil(UUID(uuidString: try XCTUnwrap(objects.first?["id"] as? String)))
    }
}
