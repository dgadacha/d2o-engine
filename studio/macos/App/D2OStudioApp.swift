import AppKit
import SwiftUI

@main
struct D2OStudioApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = StudioModel()

    var body: some Scene {
        Window("D2O Studio", id: "main") {
            WorkspaceView()
                .environmentObject(model)
                .frame(minWidth: 1024, minHeight: 640)
                .onAppear { appDelegate.start(model: model) }
        }
        .defaultSize(width: 1440, height: 900)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Open Project…") { model.chooseProject() }
                    .keyboardShortcut("o")
            }
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private weak var model: StudioModel?
    private var selfTest: SelfTest?
    private var started = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Needed when the binary is started outside of its bundle (tests, CI).
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationWillTerminate(_ notification: Notification) {
        model?.close()
    }

    /// Applies the command line once the main window exists.
    func start(model: StudioModel) {
        guard !started else { return }
        started = true
        self.model = model
        let options = LaunchOptions(arguments: CommandLine.arguments)
        if let project = options.project {
            model.open(projectRoot: project)
        }
        if let report = options.selfTestReport {
            let test = SelfTest(model: model, reportURL: report)
            selfTest = test
            test.run()
        }
    }
}

/// `--project <folder>` opens a project; `--self-test <report.json>` runs the automated checks.
struct LaunchOptions {
    var project: URL?
    var selfTestReport: URL?

    init(arguments: [String]) {
        var iterator = arguments.dropFirst().makeIterator()
        while let argument = iterator.next() {
            switch argument {
            case "--project":
                project = iterator.next().map { URL(fileURLWithPath: $0) }
            case "--self-test":
                selfTestReport = iterator.next().map { URL(fileURLWithPath: $0) }
            default:
                break  // AppKit passes its own arguments
            }
        }
    }
}
