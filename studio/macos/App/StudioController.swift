import AppKit
import EngineBridge
import StudioKit

/// Owns the windows, the open project and the command registry. Every user
/// action of Studio goes through a command registered here.
@MainActor
final class StudioController {
    let model = StudioModel()
    let commands = CommandRegistry()
    let welcomeModel: WelcomeModel
    private(set) var workspace: WorkspaceWindowController?
    private(set) lazy var dispatcher = CommandDispatcher(commands: commands)

    private let defaults: UserDefaults
    private let recentsStore: RecentProjectsStore
    private let layoutStore: WorkspaceLayoutStore
    let preferences: PreferencesStore
    let templates: TemplateLibrary

    private lazy var welcome = WelcomeWindowController(controller: self)
    private lazy var settings = SettingsWindowController(controller: self)
    private(set) lazy var palette = CommandPaletteController(controller: self)
    private var menuBuilder: MainMenuBuilder?
    private var isClosingProject = false

    init(defaults: UserDefaults, templatesDirectory: URL?) {
        self.defaults = defaults
        recentsStore = RecentProjectsStore(defaults: defaults)
        layoutStore = WorkspaceLayoutStore(defaults: defaults)
        preferences = PreferencesStore(defaults: defaults)
        templates = TemplateLibrary(directory: templatesDirectory)
        welcomeModel = WelcomeModel(recents: recentsStore.load())
        registerCommands()
        applyAppearance()
    }

    var recents: [RecentProject] { recentsStore.load() }
    var isWelcomeVisible: Bool { welcome.window?.isVisible ?? false }
    var welcomeHasSheet: Bool { welcome.window?.attachedSheet != nil }
    var hasProject: Bool { model.session != nil }

    func installMenu() {
        let builder = MainMenuBuilder(
            commands: commands, dispatcher: dispatcher, recents: { [unowned self] in recents },
            openRecent: { [unowned self] in openProject(at: $0.url) },
            clearRecents: { [unowned self] in welcomeModel.recents = recentsStore.clear() })
        builder.install()
        menuBuilder = builder
    }

    // MARK: Commands

    private func registerCommands() {
        commands.register(
            StudioCommand(
                id: "app.settings", category: .app, title: { "Settings…" }, systemImage: "gearshape",
                shortcut: KeyShortcut(","), perform: { [unowned self] in settings.show() }))
        commands.register(
            StudioCommand(
                id: "file.newProject", category: .file, title: { "New Project…" }, systemImage: "plus.square",
                shortcut: KeyShortcut("n", [.command, .shift]),
                isEnabled: { [unowned self] in !templates.templates.isEmpty },
                perform: { [unowned self] in
                    showWelcome()
                    welcomeModel.isCreatingProject = true
                }))
        commands.register(
            StudioCommand(
                id: "file.openProject", category: .file, title: { "Open Project…" }, systemImage: "folder",
                shortcut: KeyShortcut("o"), perform: { [unowned self] in chooseProject() }))
        commands.register(
            StudioCommand(
                id: "file.closeProject", category: .file, title: { "Close Project" }, systemImage: "xmark.square",
                shortcut: KeyShortcut("w", [.command, .shift]), isEnabled: { [unowned self] in hasProject },
                perform: { [unowned self] in closeProject() }))
        commands.register(
            StudioCommand(
                id: "file.showInFinder", category: .file, title: { "Show Project in Finder" },
                systemImage: "folder.badge.gearshape", isEnabled: { [unowned self] in hasProject },
                perform: { [unowned self] in
                    if let url = model.projectURL { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                }))

        let panels: [(WorkspacePanel, String, String, KeyShortcut)] = [
            (.navigator, "view.toggleNavigator", "sidebar.leading", KeyShortcut("0")),
            (.inspector, "view.toggleInspector", "sidebar.trailing", KeyShortcut("0", [.command, .option])),
            (.drawer, "view.toggleDrawer", "rectangle.bottomthird.inset.filled", KeyShortcut("y", [.command, .shift])),
        ]
        for (panel, id, image, shortcut) in panels {
            commands.register(
                StudioCommand(
                    id: id, category: .view,
                    title: { [unowned self] in
                        "\(workspace?.split.isVisible(panel) == true ? "Hide" : "Show") \(panel.title)"
                    },
                    systemImage: image, shortcut: shortcut, isEnabled: { [unowned self] in hasProject },
                    perform: { [unowned self] in
                        guard let split = workspace?.split else { return }
                        split.setVisible(panel, !split.isVisible(panel))
                        saveLayout()
                    }))
        }
        commands.register(
            StudioCommand(
                id: "view.commandPalette", category: .view, title: { "Command Palette…" }, systemImage: "command",
                shortcut: KeyShortcut("k"), perform: { [unowned self] in palette.toggle() }))
        for mode in AppearanceMode.allCases {
            commands.register(
                StudioCommand(
                    id: "view.appearance.\(mode.rawValue)", category: .view, title: { "Appearance: \(mode.title)" },
                    systemImage: "circle.lefthalf.filled", isOn: { [unowned self] in preferences.appearance == mode },
                    perform: { [unowned self] in setAppearance(mode) }))
        }
    }

    // MARK: Appearance

    func setAppearance(_ mode: AppearanceMode) {
        preferences.appearance = mode
        applyAppearance()
    }

    private func applyAppearance() {
        switch preferences.appearance {
        case .system: NSApp.appearance = nil
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }

    // MARK: Projects

    func showWelcome() {
        welcomeModel.recents = recents
        welcome.show()
    }

    /// What Studio shows at launch when no project is given.
    func showInitialWindow() {
        if preferences.reopensLastProject, let last = recents.first, last.isAvailable,
            openProject(at: last.url, reportingErrors: false)
        {
            return
        }
        showWelcome()
    }

    func chooseProject() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.message = "Choose a D2O project folder"
        panel.prompt = "Open"
        if panel.runModal() == .OK, let url = panel.url { openProject(at: url) }
    }

    /// Opens a project and shows its window. On failure nothing changes and
    /// the reason is shown. Returns whether the project is open.
    @discardableResult
    func openProject(at url: URL, reportingErrors: Bool = true) -> Bool {
        let url = url.standardizedFileURL
        if hasProject, model.projectURL == url {
            workspace?.window?.makeKeyAndOrderFront(nil)
            return true
        }
        do {
            // Studio's own check first: its message tells the user what to do.
            let manifest = try ProjectManifest.read(from: url)
            if hasProject { closeProject(showingWelcome: false) }
            try model.open(projectRoot: url)
            guard let session = model.session else { return false }
            welcomeModel.recents = recentsStore.noteOpened(url, name: manifest.name)

            let controller = WorkspaceWindowController(
                model: model, session: session, layout: layoutStore.layout(for: url), commands: commands,
                dispatcher: dispatcher)
            controller.onClose = { [unowned self] in closeProject(windowIsClosing: true) }
            workspace = controller
            // The new window comes first: the app quits when its last window closes.
            controller.showWindow(nil)
            controller.window?.makeKeyAndOrderFront(nil)
            dismissWelcome()
            return true
        } catch {
            // The previous project may already be closed: never leave Studio
            // without a window.
            if !hasProject { showWelcome() }
            if reportingErrors { report(error, title: "The project could not be opened.") }
            return false
        }
    }

    /// Welcome goes away, with the New Project sheet if it is still open.
    private func dismissWelcome() {
        welcomeModel.isCreatingProject = false
        if let window = welcome.window, let sheet = window.attachedSheet { window.endSheet(sheet) }
        welcome.close()
    }

    /// `windowIsClosing` is true when the user closed the project window
    /// (red button, ⌘W): AppKit is already closing it.
    func closeProject(showingWelcome: Bool = true, windowIsClosing: Bool = false) {
        guard hasProject, !isClosingProject else { return }
        isClosingProject = true
        defer { isClosingProject = false }
        saveLayout()
        palette.close()
        if showingWelcome { showWelcome() }
        model.close()
        let window = workspace?.window
        workspace = nil
        window?.delegate = nil
        if !windowIsClosing { window?.close() }
    }

    func saveLayout() {
        guard let url = model.projectURL, let split = workspace?.split else { return }
        layoutStore.save(split.currentLayout(), for: url)
    }

    /// Creates a project from a template and opens it.
    func createProject(name: String, in parent: URL, template: ProjectTemplate) throws {
        let url = try ProjectCreator.create(name: name, in: parent, from: template)
        defaults.set(parent.path, forKey: "lastProjectLocation")
        openProject(at: url)
    }

    var defaultProjectLocation: URL {
        if let path = defaults.string(forKey: "lastProjectLocation"),
            FileManager.default.fileExists(atPath: path)
        {
            return URL(fileURLWithPath: path, isDirectory: true)
        }
        return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser
    }

    func removeRecent(_ project: RecentProject) {
        welcomeModel.recents = recentsStore.remove(path: project.path)
    }

    /// Shows an error with its cause, on the window the user is looking at.
    func report(_ error: Error, title: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = (error as? LocalizedError)?.errorDescription ?? String(describing: error)
        lastReportedError = alert.informativeText
        guard presentsAlerts else { return }
        if let window = NSApp.keyWindow ?? welcome.window {
            alert.beginSheetModal(for: window)
        } else {
            alert.runModal()
        }
    }

    /// The self-test turns alerts off and reads the message instead.
    var presentsAlerts = true
    private(set) var lastReportedError: String?

    func prepareToTerminate() {
        saveLayout()
        model.close()
    }
}
