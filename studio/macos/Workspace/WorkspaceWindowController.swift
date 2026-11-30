import AppKit
import EngineBridge
import StudioKit

/// The window of an open project: native toolbar and the split panels.
@MainActor
final class WorkspaceWindowController: NSWindowController, NSWindowDelegate, NSToolbarDelegate {
    let split: WorkspaceSplitViewController
    private let commands: CommandRegistry
    private let dispatcher: CommandDispatcher
    /// Called when the user closes the window.
    var onClose: (() -> Void)?

    private static let toolbarCommands = ["view.toggleNavigator", "view.toggleDrawer", "view.toggleInspector"]

    init(
        model: StudioModel, session: EngineSession, layout: WorkspaceLayout, commands: CommandRegistry,
        dispatcher: CommandDispatcher
    ) {
        split = WorkspaceSplitViewController(model: model, session: session, layout: layout)
        self.commands = commands
        self.dispatcher = dispatcher
        let window = NSWindow(
            contentRect: NSRect(
                x: 0, y: 0, width: WorkspaceLayout.windowDefault.width, height: WorkspaceLayout.windowDefault.height),
            styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        super.init(window: window)

        window.isReleasedWhenClosed = false
        window.tabbingMode = .disallowed
        window.title = model.projectName ?? "D2O Studio"
        window.subtitle = model.snapshot?.scene.name ?? ""
        window.representedURL = model.projectURL
        window.contentViewController = split
        window.contentMinSize = NSSize(
            width: WorkspaceLayout.windowMinimum.width, height: WorkspaceLayout.windowMinimum.height)
        window.setContentSize(
            NSSize(width: WorkspaceLayout.windowDefault.width, height: WorkspaceLayout.windowDefault.height))
        window.center()
        window.delegate = self

        let toolbar = NSToolbar(identifier: "workspace")
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        window.toolbar = toolbar
        window.toolbarStyle = .unified
        // Tab moves from the navigator to the viewport and back.
        window.autorecalculatesKeyViewLoop = true
        window.initialFirstResponder = split.viewport
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("WorkspaceWindowController is created in code")
    }

    func windowWillClose(_ notification: Notification) {
        onClose?()
    }

    // MARK: Toolbar

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [
            NSToolbarItem.Identifier("view.toggleNavigator"), .flexibleSpace,
            NSToolbarItem.Identifier("view.toggleDrawer"), NSToolbarItem.Identifier("view.toggleInspector"),
        ]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        toolbarDefaultItemIdentifiers(toolbar)
    }

    func toolbar(
        _ toolbar: NSToolbar, itemForItemIdentifier identifier: NSToolbarItem.Identifier,
        willBeInsertedIntoToolbar flag: Bool
    ) -> NSToolbarItem? {
        guard Self.toolbarCommands.contains(identifier.rawValue),
            let command = commands.command(identifier.rawValue)
        else { return nil }
        let item = CommandToolbarItem(itemIdentifier: identifier)
        item.commandID = command.id
        item.commands = commands
        item.image = command.systemImage.flatMap { NSImage(systemSymbolName: $0, accessibilityDescription: nil) }
        item.isBordered = true
        item.target = dispatcher
        item.action = #selector(CommandDispatcher.runToolbarItem(_:))
        item.validate()
        return item
    }
}

/// A toolbar button bound to a command: same title, same enabling.
@MainActor
final class CommandToolbarItem: NSToolbarItem {
    var commandID = ""
    weak var commands: CommandRegistry?

    override func validate() {
        guard let command = commands?.command(commandID) else { return }
        let title = command.title()
        label = title
        toolTip = command.shortcut.map { "\(title) (\($0.display))" } ?? title
        isEnabled = command.isEnabled()
    }
}
