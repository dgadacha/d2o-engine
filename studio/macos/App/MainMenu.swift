import AppKit
import StudioKit

/// Target of every menu item and toolbar button made from a command.
@MainActor
final class CommandDispatcher: NSObject, NSMenuItemValidation {
    private let commands: CommandRegistry

    init(commands: CommandRegistry) {
        self.commands = commands
    }

    @objc func runMenuItem(_ sender: NSMenuItem) {
        if let id = sender.representedObject as? String { commands.perform(id) }
    }

    @objc func runToolbarItem(_ sender: NSToolbarItem) {
        commands.perform(sender.itemIdentifier.rawValue)
    }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        guard let id = item.representedObject as? String, let command = commands.command(id) else { return false }
        item.title = command.title()
        if let isOn = command.isOn { item.state = isOn() ? .on : .off }
        return command.isEnabled()
    }
}

/// Builds the menu bar. Items that run a Studio command are made from the
/// registry; the others are the standard AppKit actions.
@MainActor
final class MainMenuBuilder: NSObject, NSMenuDelegate {
    private let commands: CommandRegistry
    private let dispatcher: CommandDispatcher
    private let recents: () -> [RecentProject]
    private let openRecent: (RecentProject) -> Void
    private let clearRecents: () -> Void

    init(
        commands: CommandRegistry, dispatcher: CommandDispatcher, recents: @escaping () -> [RecentProject],
        openRecent: @escaping (RecentProject) -> Void, clearRecents: @escaping () -> Void
    ) {
        self.commands = commands
        self.dispatcher = dispatcher
        self.recents = recents
        self.openRecent = openRecent
        self.clearRecents = clearRecents
    }

    func install() {
        let main = NSMenu()
        let appName = "D2O Studio"

        let app = submenu(main, appName)
        app.addItem(standard("About \(appName)", #selector(NSApplication.orderFrontStandardAboutPanel(_:))))
        app.addItem(.separator())
        app.addItem(item("app.settings"))
        app.addItem(.separator())
        let services = NSMenuItem(title: "Services", action: nil, keyEquivalent: "")
        services.submenu = NSMenu(title: "Services")
        NSApp.servicesMenu = services.submenu
        app.addItem(services)
        app.addItem(.separator())
        app.addItem(standard("Hide \(appName)", #selector(NSApplication.hide(_:)), "h"))
        app.addItem(standard("Hide Others", #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]))
        app.addItem(standard("Show All", #selector(NSApplication.unhideAllApplications(_:))))
        app.addItem(.separator())
        app.addItem(standard("Quit \(appName)", #selector(NSApplication.terminate(_:)), "q"))

        let file = submenu(main, "File")
        file.addItem(item("file.newProject"))
        file.addItem(item("file.openProject"))
        let recent = NSMenuItem(title: "Open Recent", action: nil, keyEquivalent: "")
        let recentMenu = NSMenu(title: "Open Recent")
        recentMenu.delegate = self
        recent.submenu = recentMenu
        file.addItem(recent)
        file.addItem(.separator())
        file.addItem(item("file.closeProject"))
        file.addItem(standard("Close Window", #selector(NSWindow.performClose(_:)), "w"))
        file.addItem(.separator())
        file.addItem(item("file.showInFinder"))

        let edit = submenu(main, "Edit")
        edit.addItem(standard("Undo", Selector(("undo:")), "z"))
        edit.addItem(standard("Redo", Selector(("redo:")), "z", [.command, .shift]))
        edit.addItem(.separator())
        edit.addItem(standard("Cut", #selector(NSText.cut(_:)), "x"))
        edit.addItem(standard("Copy", #selector(NSText.copy(_:)), "c"))
        edit.addItem(standard("Paste", #selector(NSText.paste(_:)), "v"))
        edit.addItem(standard("Select All", #selector(NSText.selectAll(_:)), "a"))

        let view = submenu(main, "View")
        view.addItem(item("view.toggleNavigator"))
        view.addItem(item("view.toggleInspector"))
        view.addItem(item("view.toggleDrawer"))
        view.addItem(.separator())
        view.addItem(item("view.commandPalette"))
        view.addItem(.separator())
        let appearance = NSMenuItem(title: "Appearance", action: nil, keyEquivalent: "")
        let appearanceMenu = NSMenu(title: "Appearance")
        for mode in AppearanceMode.allCases { appearanceMenu.addItem(item("view.appearance.\(mode.rawValue)")) }
        appearance.submenu = appearanceMenu
        view.addItem(appearance)
        view.addItem(.separator())
        view.addItem(standard("Enter Full Screen", #selector(NSWindow.toggleFullScreen(_:)), "f", [.command, .control]))

        let window = submenu(main, "Window")
        window.addItem(standard("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m"))
        window.addItem(standard("Zoom", #selector(NSWindow.performZoom(_:))))
        window.addItem(.separator())
        window.addItem(standard("Bring All to Front", #selector(NSApplication.arrangeInFront(_:))))
        NSApp.windowsMenu = window

        // An empty Help menu still gives the system search of every menu item.
        NSApp.helpMenu = submenu(main, "Help")

        NSApp.mainMenu = main
    }

    private func submenu(_ main: NSMenu, _ title: String) -> NSMenu {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let menu = NSMenu(title: title)
        item.submenu = menu
        main.addItem(item)
        return menu
    }

    private func standard(
        _ title: String, _ action: Selector, _ key: String = "", _ modifiers: NSEvent.ModifierFlags = .command
    ) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = modifiers
        return item
    }

    /// A menu item that runs a registered command.
    private func item(_ id: String) -> NSMenuItem {
        guard let command = commands.command(id) else {
            preconditionFailure("menu refers to the unknown command \(id)")
        }
        let item = NSMenuItem(
            title: command.title(), action: #selector(CommandDispatcher.runMenuItem(_:)),
            keyEquivalent: command.shortcut?.key ?? "")
        if let shortcut = command.shortcut {
            var flags: NSEvent.ModifierFlags = []
            if shortcut.modifiers.contains(.command) { flags.insert(.command) }
            if shortcut.modifiers.contains(.shift) { flags.insert(.shift) }
            if shortcut.modifiers.contains(.option) { flags.insert(.option) }
            if shortcut.modifiers.contains(.control) { flags.insert(.control) }
            item.keyEquivalentModifierMask = flags
        }
        item.target = dispatcher
        item.representedObject = id
        return item
    }

    // MARK: Open Recent

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let list = recents()
        for (index, project) in list.enumerated() {
            let item = NSMenuItem(title: project.name, action: #selector(openRecentItem(_:)), keyEquivalent: "")
            item.target = self
            item.tag = index
            item.toolTip = project.path
            item.isEnabled = project.isAvailable
            menu.addItem(item)
        }
        if !list.isEmpty { menu.addItem(.separator()) }
        let clear = NSMenuItem(title: "Clear Menu", action: #selector(clearRecentItems(_:)), keyEquivalent: "")
        clear.target = self
        clear.isEnabled = !list.isEmpty
        menu.addItem(clear)
        menu.autoenablesItems = false
    }

    @objc private func openRecentItem(_ sender: NSMenuItem) {
        let list = recents()
        if list.indices.contains(sender.tag) { openRecent(list[sender.tag]) }
    }

    @objc private func clearRecentItems(_ sender: NSMenuItem) {
        clearRecents()
    }
}
