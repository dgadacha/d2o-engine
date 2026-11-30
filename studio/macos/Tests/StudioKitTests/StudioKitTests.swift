import XCTest

@testable import StudioKit

final class DesignTokenTests: XCTestCase {
    func testTextContrastMeetsWCAGAAInBothModes() {
        for (text, surface) in [
            (DS.Color.textPrimary, DS.Color.window), (DS.Color.textPrimary, DS.Color.panel),
            (DS.Color.textSecondary, DS.Color.window), (DS.Color.textSecondary, DS.Color.panel),
            (DS.Color.onBrandAccent, DS.Color.brandAccent),
        ] {
            XCTAssertGreaterThanOrEqual(DS.contrast(text.light, surface.light), 4.5)
            XCTAssertGreaterThanOrEqual(DS.contrast(text.dark, surface.dark), 4.5)
        }
    }

    func testWhiteOnDarkModeOrangeIsNotReadable() {
        // The reason `onBrandAccent` is dark in dark mode.
        XCTAssertLessThan(DS.contrast(0xFFFFFF, DS.Color.brandAccent.dark), 3.0)
    }

    func testContrastBounds() {
        XCTAssertEqual(DS.contrast(0x000000, 0xFFFFFF), 21, accuracy: 0.01)
        XCTAssertEqual(DS.contrast(0x777777, 0x777777), 1, accuracy: 0.001)
    }
}

@MainActor
final class CommandRegistryTests: XCTestCase {
    func testDisabledCommandDoesNotRun() {
        let registry = CommandRegistry()
        var enabled = false
        var runs = 0
        registry.register(
            StudioCommand(
                id: "test.run", category: .file, title: { "Run" }, shortcut: KeyShortcut("r"),
                isEnabled: { enabled }, perform: { runs += 1 }))
        XCTAssertFalse(registry.perform("test.run"))
        XCTAssertEqual(runs, 0)
        enabled = true
        XCTAssertTrue(registry.perform("test.run"))
        XCTAssertEqual(runs, 1)
        XCTAssertFalse(registry.perform("missing"))
    }

    func testShortcutDisplayFollowsMacOrder() {
        XCTAssertEqual(KeyShortcut("n", [.command, .shift]).display, "⇧⌘N")
        XCTAssertEqual(KeyShortcut("0", [.command, .option]).display, "⌥⌘0")
        XCTAssertEqual(KeyShortcut("K").display, "⌘K")
    }
}

final class FuzzyMatchTests: XCTestCase {
    func testLettersMustAppearInOrder() {
        XCTAssertNotNil(FuzzyMatch.score("insp", in: "Hide Inspector"))
        XCTAssertNil(FuzzyMatch.score("xyz", in: "Hide Inspector"))
        XCTAssertNil(FuzzyMatch.score("rotcepsni", in: "Inspector"))
    }

    func testWordStartsAndShortTitlesRankFirst() {
        let titles = ["Open Project…", "Close Project", "Show Inspector", "New Project…", "Appearance: Dark"]
        XCTAssertEqual(FuzzyMatch.rank(titles, query: "np", limit: 5) { $0 }.first, "New Project…")
        XCTAssertEqual(FuzzyMatch.rank(titles, query: "insp", limit: 5) { $0 }, ["Show Inspector"])
        XCTAssertEqual(FuzzyMatch.rank(titles, query: "dark", limit: 5) { $0 }.first, "Appearance: Dark")
    }

    func testEmptyQueryKeepsOrderAndLimit() {
        XCTAssertEqual(FuzzyMatch.rank([1, 2, 3, 4], query: "  ", limit: 2) { "\($0)" }, [1, 2])
    }
}

final class ProjectTests: XCTestCase {
    private var folder: URL!
    private var defaults: UserDefaults!
    private let suite = "d2o-studiokit-tests-\(UUID().uuidString)"

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("d2o kit tests é \(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defaults = UserDefaults(suiteName: suite)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: folder)
        defaults.removePersistentDomain(forName: suite)
    }

    private func makeTemplate() throws -> ProjectTemplate {
        let root = folder.appendingPathComponent("templates/empty-3d")
        try FileManager.default.createDirectory(
            at: root.appendingPathComponent("scenes"), withIntermediateDirectories: true)
        try #"{"schemaVersion":1,"name":"Empty 3D","mainScene":"scenes/Main.scene.json"}"#
            .write(to: root.appendingPathComponent("project.json"), atomically: true, encoding: .utf8)
        try "{}".write(to: root.appendingPathComponent("scenes/Main.scene.json"), atomically: true, encoding: .utf8)
        let library = TemplateLibrary(directory: folder.appendingPathComponent("templates"))
        XCTAssertEqual(library.templates.map(\.title), ["Empty 3D"])
        return try XCTUnwrap(library.templates.first)
    }

    func testCreateCopiesTheTemplateAndNamesTheProject() throws {
        let template = try makeTemplate()
        let created = try ProjectCreator.create(name: "  Île déserte ", in: folder, from: template)
        XCTAssertEqual(created.lastPathComponent, "Île déserte")
        XCTAssertEqual(try ProjectManifest.read(from: created).name, "Île déserte")
        XCTAssertTrue(FileManager.default.fileExists(atPath: created.appendingPathComponent("scenes/Main.scene.json").path))
        // The template itself is untouched.
        XCTAssertEqual(try ProjectManifest.read(from: template.url).name, "Empty 3D")
    }

    func testCreateNeverOverwrites() throws {
        let template = try makeTemplate()
        let existing = folder.appendingPathComponent("Taken", isDirectory: true)
        try FileManager.default.createDirectory(at: existing, withIntermediateDirectories: true)
        try "mine".write(to: existing.appendingPathComponent("note.txt"), atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try ProjectCreator.create(name: "Taken", in: folder, from: template)) { error in
            XCTAssertEqual(error as? ProjectError, .alreadyExists(existing))
        }
        XCTAssertEqual(try String(contentsOf: existing.appendingPathComponent("note.txt"), encoding: .utf8), "mine")
        // No staging folder is left behind.
        let leftovers = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.contains(".creating-") }
        XCTAssertEqual(leftovers, [])
    }

    func testInvalidNamesAndMissingParentAreRefused() throws {
        let template = try makeTemplate()
        for name in ["", "   ", "a/b", "a:b", ".hidden"] {
            XCTAssertThrowsError(try ProjectCreator.validate(name: name), name)
        }
        let missing = folder.appendingPathComponent("nowhere")
        XCTAssertThrowsError(try ProjectCreator.create(name: "Game", in: missing, from: template)) { error in
            XCTAssertEqual(error as? ProjectError, .parentMissing(missing))
        }
    }

    func testManifestErrorsAreReadable() throws {
        XCTAssertThrowsError(try ProjectManifest.read(from: folder)) { error in
            XCTAssertTrue(error.localizedDescription.contains("no project.json"), error.localizedDescription)
        }
        try "{ not json".write(to: folder.appendingPathComponent("project.json"), atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try ProjectManifest.read(from: folder)) { error in
            XCTAssertTrue(error.localizedDescription.contains("cannot be read"), error.localizedDescription)
        }
    }

    func testRecentsAreOrderedDeduplicatedAndBounded() {
        let store = RecentProjectsStore(defaults: defaults)
        XCTAssertEqual(store.load(), [])
        for index in 0..<15 {
            store.noteOpened(URL(fileURLWithPath: "/tmp/p\(index)"), name: "P\(index)", at: Date(timeIntervalSince1970: Double(index)))
        }
        store.noteOpened(URL(fileURLWithPath: "/tmp/p10"), name: "P10 again")
        let list = store.load()
        XCTAssertEqual(list.count, RecentProjectsStore.limit)
        XCTAssertEqual(list.first?.name, "P10 again")
        XCTAssertEqual(list.filter { $0.path == "/tmp/p10" }.count, 1)
        XCTAssertEqual(store.remove(path: "/tmp/p10").first?.name, "P14")
    }

    func testRecentOnAMissingDiskIsKeptAndMarkedUnavailable() {
        let store = RecentProjectsStore(defaults: defaults)
        store.noteOpened(URL(fileURLWithPath: "/Volumes/NotMounted-\(UUID().uuidString)/Game"), name: "Game")
        let list = store.load()
        XCTAssertEqual(list.count, 1)
        XCTAssertFalse(list[0].isAvailable)
    }

    func testDamagedDefaultsGiveDefaultsNotErrors() {
        defaults.set(Data("garbage".utf8), forKey: "recentProjects")
        defaults.set(Data("garbage".utf8), forKey: "workspaceLayouts")
        defaults.set("neon", forKey: "appearance")
        XCTAssertEqual(RecentProjectsStore(defaults: defaults).load(), [])
        XCTAssertEqual(WorkspaceLayoutStore(defaults: defaults).layout(for: folder), WorkspaceLayout())
        XCTAssertEqual(PreferencesStore(defaults: defaults).appearance, .system)
    }

    func testLayoutIsStoredPerProjectAndClamped() {
        let store = WorkspaceLayoutStore(defaults: defaults)
        var layout = WorkspaceLayout()
        layout.inspectorVisible = false
        layout.navigatorWidth = 5000
        layout.drawerHeight = .nan
        let first = folder.appendingPathComponent("A"), second = folder.appendingPathComponent("B")
        store.save(layout, for: first)
        let read = store.layout(for: first)
        XCTAssertFalse(read.inspectorVisible)
        XCTAssertEqual(read.navigatorWidth, WorkspaceLayout.navigatorRange.upperBound)
        XCTAssertEqual(read.drawerHeight, 200)
        XCTAssertEqual(store.layout(for: second), WorkspaceLayout())
    }

    func testPreferencesRoundTrip() {
        let preferences = PreferencesStore(defaults: defaults)
        XCTAssertFalse(preferences.reopensLastProject)
        preferences.appearance = .dark
        preferences.reopensLastProject = true
        XCTAssertEqual(PreferencesStore(defaults: defaults).appearance, .dark)
        XCTAssertTrue(PreferencesStore(defaults: defaults).reopensLastProject)
    }
}

final class SceneSnapshotTests: XCTestCase {
    private let json = """
        {"revision":3,"project":{"schemaVersion":1,"name":"Demo","mainScene":"scenes/Main.scene.json"},
         "scene":{"schemaVersion":1,"id":"scene-main","name":"Main","objects":[
          {"id":"00000000-0000-0000-0000-000000000001","name":"Rig","parent":null,"active":true,
           "components":{"Transform":{"position":[1,2,3],"rotation":[0,0.7071068,0,0.7071068],"scale":[1,1,1]}}},
          {"id":"00000000-0000-0000-0000-000000000002","name":"Camera","parent":"00000000-0000-0000-0000-000000000001","active":true,
           "components":{"Camera":{"fovY":0.785398,"near":0.1,"far":1000},"Transform":{}}},
          {"id":"00000000-0000-0000-0000-000000000003","name":"Crate","parent":null,"active":false,
           "components":{"MeshRenderer":{"mesh":{"primitive":"cube"},"color":[1,0.5,0,1]},"Mystery":{"level":7,"tags":["a","b"]}}},
          {"id":"00000000-0000-0000-0000-000000000004","name":"Orphan","parent":"00000000-0000-0000-0000-0000000000FF","active":true,"components":{}}
         ]}}
        """

    func testDecodesAndBuildsTheTreeInFileOrder() throws {
        let snapshot = try SceneSnapshot.decode(json)
        XCTAssertEqual(snapshot.revision, 3)
        XCTAssertEqual(snapshot.project.name, "Demo")
        XCTAssertEqual(snapshot.roots.map(\.object.name), ["Rig", "Crate", "Orphan"])
        XCTAssertEqual(snapshot.roots[0].children?.map(\.object.name), ["Camera"])
        XCTAssertNil(snapshot.roots[1].children)
    }

    func testFilterKeepsAncestors() throws {
        let snapshot = try SceneSnapshot.decode(json)
        let filtered = snapshot.roots(matching: "cam")
        XCTAssertEqual(filtered.map(\.object.name), ["Rig"])
        XCTAssertEqual(filtered[0].children?.map(\.object.name), ["Camera"])
        XCTAssertEqual(snapshot.roots(matching: "zzz"), [])
    }

    func testUnknownComponentsAreKeptAndDescribed() throws {
        let crate = try XCTUnwrap(try SceneSnapshot.decode(json).scene.objects.first { $0.name == "Crate" })
        XCTAssertEqual(crate.componentNames, ["MeshRenderer", "Mystery"])
        XCTAssertEqual(crate.components["Mystery"]?.display, "level: 7, tags: a, b")
        XCTAssertEqual(crate.systemImage, "cube")
        XCTAssertFalse(crate.active)
    }

    func testTransformDefaultsAndDegrees() throws {
        let snapshot = try SceneSnapshot.decode(json)
        let rig = snapshot.scene.objects[0].transform
        XCTAssertEqual(rig.position, [1, 2, 3])
        XCTAssertEqual(rig.rotationDegrees[0], 0, accuracy: 0.001)
        XCTAssertEqual(rig.rotationDegrees[1], 90, accuracy: 0.001)
        XCTAssertEqual(rig.rotationDegrees[2], 0, accuracy: 0.001)
        XCTAssertEqual(snapshot.scene.objects[1].transform, TransformValues(nil))
    }

    func testEulerAnglesMatchKnownQuaternions() {
        func quaternion(yaw: Double, pitch: Double, roll: Double) -> (Double, Double, Double, Double) {
            // q = Ry(yaw) * Rx(pitch) * Rz(roll)
            let (cy, sy) = (cos(yaw / 2), sin(yaw / 2))
            let (cx, sx) = (cos(pitch / 2), sin(pitch / 2))
            let (cz, sz) = (cos(roll / 2), sin(roll / 2))
            return (
                cy * sx * cz + sy * cx * sz, sy * cx * cz - cy * sx * sz, cy * cx * sz - sy * sx * cz,
                cy * cx * cz + sy * sx * sz
            )
        }
        for (pitch, yaw, roll) in [(30.0, 45.0, 10.0), (-60.0, 170.0, -25.0), (0.0, -90.0, 0.0), (89.0, 12.0, 3.0)] {
            let q = quaternion(yaw: yaw * .pi / 180, pitch: pitch * .pi / 180, roll: roll * .pi / 180)
            let euler = TransformValues.eulerDegrees(x: q.0, y: q.1, z: q.2, w: q.3)
            XCTAssertEqual(euler[0], pitch, accuracy: 0.001)
            XCTAssertEqual(euler[1], yaw, accuracy: 0.001)
            XCTAssertEqual(euler[2], roll, accuracy: 0.001)
        }
        XCTAssertEqual(TransformValues.eulerDegrees(x: 0, y: 0, z: 0, w: 0), [0, 0, 0])
        // Straight up: no NaN, pitch 90.
        let up = quaternion(yaw: 0.5, pitch: .pi / 2, roll: 0)
        XCTAssertEqual(TransformValues.eulerDegrees(x: up.0, y: up.1, z: up.2, w: up.3)[0], 90, accuracy: 0.01)
    }

    func testNumberFormatting() {
        XCTAssertEqual(Vector3Value.format(-0.00001), "0")
        XCTAssertEqual(Vector3Value.format(1.23456), "1.235")
        XCTAssertEqual(Vector3Value.format(12000), "12000")
    }

    func testKnownComponentsGetLabelsAndUnits() throws {
        let objects = try SceneSnapshot.decode(json).scene.objects
        let camera = ComponentPresentation.lines(component: "Camera", value: try XCTUnwrap(objects[1].components["Camera"]))
        XCTAssertEqual(camera.map(\.label), ["Far", "Field of View", "Near"])
        XCTAssertEqual(camera[1].value, .text("45°"))
        XCTAssertEqual(camera[0].value, .text("1000 m"))
        let mesh = ComponentPresentation.lines(component: "MeshRenderer", value: try XCTUnwrap(objects[2].components["MeshRenderer"]))
        XCTAssertEqual(mesh, [
            PropertyLine(label: "Color", value: .color([1, 0.5, 0, 1])), PropertyLine(label: "Mesh", value: .text("Cube")),
        ])
        let unknown = ComponentPresentation.lines(component: "Mystery", value: try XCTUnwrap(objects[2].components["Mystery"]))
        XCTAssertEqual(unknown.map(\.label), ["Level", "Tags"])
    }

    func testColliderShapeIsUnfolded() throws {
        let value = try JSONDecoder().decode(
            JSONValue.self, from: Data(#"{"shape":{"capsule":{"radius":0.4,"height":1.8}},"sensor":false}"#.utf8))
        let lines = ComponentPresentation.lines(component: "Collider", value: value)
        XCTAssertEqual(lines.map(\.label), ["Sensor", "Shape", "Height", "Radius"])
        XCTAssertEqual(lines[1].value, .text("Capsule"))
        XCTAssertEqual(lines[0].value, .text("No"))
    }

    func testHumanize() {
        XCTAssertEqual(ComponentPresentation.humanize("fovY"), "Fov Y")
        XCTAssertEqual(ComponentPresentation.humanize("MeshRenderer"), "Mesh Renderer")
        XCTAssertEqual(ComponentPresentation.humanize("rigid_body"), "Rigid Body")
        XCTAssertEqual(ComponentPresentation.humanize("dynamic"), "Dynamic")
    }
}
