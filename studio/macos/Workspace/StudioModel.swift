import AppKit
import EngineBridge
import SwiftUI

/// Presentation state of the Studio window. The engine stays the source of
/// truth; this only holds what the UI shows.
@MainActor
final class StudioModel: ObservableObject {
    @Published private(set) var session: EngineSession?
    @Published private(set) var projectName: String?
    @Published private(set) var errorMessage: String?
    @Published private(set) var stats: EngineStats?
    @Published var showsDiagnostics = true

    /// The live viewport, for the self-test. Not retained.
    private(set) weak var viewport: MetalViewportView?
    private var statsTimer: Timer?

    func open(projectRoot: URL) {
        close()
        do {
            session = try EngineSession(projectRoot: projectRoot)
            projectName = projectRoot.lastPathComponent
            errorMessage = nil
            startStatsTimer()
        } catch {
            errorMessage = String(describing: error)
        }
    }

    func close() {
        statsTimer?.invalidate()
        statsTimer = nil
        viewport?.detach()
        session?.close()
        session = nil
        stats = nil
        projectName = nil
    }

    func chooseProject() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.message = "Choose a D2O project folder"
        panel.prompt = "Open"
        if panel.runModal() == .OK, let url = panel.url {
            open(projectRoot: url)
        }
    }

    func register(viewport: MetalViewportView) {
        self.viewport = viewport
    }

    func engineFailed(_ message: String) {
        errorMessage = message
    }

    /// Engine numbers are read four times a second, never once per frame.
    private func startStatsTimer() {
        statsTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let session = self.session else { return }
                self.stats = try? session.stats()
            }
        }
    }
}
