import AppKit
import EngineBridge
import StudioKit
import SwiftUI

/// Presentation state of the open project. The engine stays the source of
/// truth for the scene; this holds what the windows show.
@MainActor
final class StudioModel: ObservableObject {
    @Published private(set) var session: EngineSession?
    @Published private(set) var projectURL: URL?
    @Published private(set) var snapshot: SceneSnapshot?
    @Published var selection: UUID?
    /// Set when the engine stops with an error it cannot recover from.
    @Published private(set) var errorMessage: String?

    /// Numbers that change several times a second live in their own object,
    /// so that the navigator and the inspector are not redrawn with them.
    let diagnostics = DiagnosticsModel()

    /// The live viewport. Not retained.
    private(set) weak var viewport: MetalViewportView?
    private var statsTimer: Timer?

    var projectName: String? { snapshot?.project.name ?? projectURL?.lastPathComponent }
    var selectedObject: SceneObject? { snapshot?.object(selection) }

    /// Opens a project folder: creates the engine session and reads the scene.
    func open(projectRoot: URL) throws {
        close()
        let session = try EngineSession(projectRoot: projectRoot)
        do {
            snapshot = try SceneSnapshot.decode(try session.sceneSnapshotJSON())
        } catch {
            session.close()
            throw error
        }
        self.session = session
        projectURL = projectRoot
        selection = nil
        errorMessage = nil
        startStatsTimer()
    }

    func close() {
        statsTimer?.invalidate()
        statsTimer = nil
        viewport?.detach()
        viewport = nil
        session?.close()
        session = nil
        snapshot = nil
        selection = nil
        projectURL = nil
        diagnostics.stats = nil
    }

    func register(viewport: MetalViewportView) {
        self.viewport = viewport
    }

    func engineFailed(_ message: String) {
        errorMessage = message
    }

    /// Engine numbers are read four times a second, never once per frame. The
    /// scene is read again only when its revision changed.
    private func startStatsTimer() {
        let timer = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        RunLoop.main.add(timer, forMode: .common)
        statsTimer = timer
    }

    private func refresh() {
        guard let session, let stats = try? session.stats() else { return }
        diagnostics.stats = stats
        if stats.sceneRevision != snapshot?.revision,
            let json = try? session.sceneSnapshotJSON(), let fresh = try? SceneSnapshot.decode(json)
        {
            snapshot = fresh
            if fresh.object(selection) == nil { selection = nil }
        }
    }
}

@MainActor
final class DiagnosticsModel: ObservableObject {
    @Published var stats: EngineStats?
}
