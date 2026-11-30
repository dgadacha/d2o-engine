import AppKit
import EngineBridge
import QuartzCore
import StudioKit

/// Automated check of the native viewport integration, run with
/// `--self-test <report.json>`. It drives the real window and exits with a
/// failing code if a check fails. What it cannot see (how the picture looks
/// on screen, trackpad feel, a second display) is listed in docs/STATUS.md.
@MainActor
final class SelfTest {
    struct Check: Codable {
        let name: String
        let passed: Bool
        let detail: String
    }

    struct Report: Codable {
        var checks: [Check] = []
        var measurements: [String: Double] = [:]
        var notes: [String] = []
    }

    private let controller: StudioController
    private var model: StudioModel { controller.model }
    private let reportURL: URL
    private var report = Report()

    init(controller: StudioController, reportURL: URL) {
        self.controller = controller
        controller.presentsAlerts = false
        self.reportURL = reportURL
    }

    func run() {
        Task { @MainActor in
            await execute()
            finish()
        }
    }

    // MARK: Helpers

    private func check(_ name: String, _ passed: Bool, _ detail: String = "") {
        report.checks.append(Check(name: name, passed: passed, detail: detail))
        print("SELFTEST \(passed ? "PASS" : "FAIL") \(name)\(detail.isEmpty ? "" : " — \(detail)")")
    }

    private func pause(_ seconds: Double) async {
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }

    private func waitUntil(_ timeout: Double, _ condition: () -> Bool) async -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            await pause(0.05)
        }
        return condition()
    }

    private func ticks() -> UInt64 {
        (try? model.session?.stats())?.ticks ?? 0
    }

    /// Resident memory the system charges to this process, in MiB.
    private func footprintMiB() -> Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : -1
    }

    /// The layer, the view and the engine must agree on the drawable.
    private func verifyGeometry(_ label: String) {
        guard let view = model.viewport, let window = view.window, let layer = view.metalLayer,
            let expected = view.backingSize, let stats = try? model.session?.stats()
        else {
            check("geometry \(label)", false, "viewport, window or engine missing")
            return
        }
        let drawable = layer.drawableSize
        let agrees =
            layer.contentsScale == window.backingScaleFactor
            && UInt32(drawable.width) == expected.widthPx && UInt32(drawable.height) == expected.heightPx
            && stats.viewportWidthPx == expected.widthPx && stats.viewportHeightPx == expected.heightPx
            && layer.frame.size == view.bounds.size
        check(
            "geometry \(label)", agrees,
            "view \(Int(view.bounds.width))x\(Int(view.bounds.height)) pt @\(window.backingScaleFactor)x, "
                + "expected \(expected.widthPx)x\(expected.heightPx) px, layer \(Int(drawable.width))x\(Int(drawable.height)), "
                + "engine \(stats.viewportWidthPx)x\(stats.viewportHeightPx)")
    }

    /// Number of different colors on a 32 x 32 grid of the picture. A blank or
    /// single-color frame gives 1.
    private func distinctColors(in url: URL) -> Int {
        guard let data = try? Data(contentsOf: url), let bitmap = NSBitmapImageRep(data: data) else { return 0 }
        var seen = Set<UInt32>()
        for row in 0..<32 {
            for column in 0..<32 {
                let x = (bitmap.pixelsWide - 1) * column / 31
                let y = (bitmap.pixelsHigh - 1) * row / 31
                guard let color = bitmap.colorAt(x: x, y: y) else { continue }
                let r = UInt32(color.redComponent * 255), g = UInt32(color.greenComponent * 255)
                let b = UInt32(color.blueComponent * 255)
                seen.insert(r << 16 | g << 8 | b)
            }
        }
        return seen.count
    }

    private func mouseEvent(_ type: NSEvent.EventType, _ view: NSView, x: CGFloat, y: CGFloat) -> NSEvent? {
        guard let window = view.window else { return nil }
        return NSEvent.mouseEvent(
            with: type, location: view.convert(CGPoint(x: x, y: y), to: nil), modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
            context: nil, eventNumber: 0, clickCount: 1, pressure: 1)
    }

    // MARK: Scenario

    private func execute() async {
        guard model.session != nil else {
            check("project opened", false, controller.lastReportedError ?? "pass --project <folder>")
            return
        }
        check("project opened", true)

        guard await waitUntil(5, { model.viewport?.isAttached == true }),
            let view = model.viewport, let window = view.window, let session = model.session
        else {
            check("viewport attached", false, model.errorMessage ?? "the view never attached")
            return
        }
        check("viewport attached", true)

        // macOS does not present frames for a window it considers hidden, and
        // the engine then skips drawing. Bring the window forward first.
        let visibleAtLaunch = window.occlusionState.contains(.visible)
        window.orderFrontRegardless()
        NSApp.activate(ignoringOtherApps: true)
        await pause(0.5)
        check(
            "window is visible on screen", window.occlusionState.contains(.visible),
            "visible at launch: \(visibleAtLaunch), key: \(window.isKeyWindow), screen: \(window.screen?.localizedName ?? "none")"
                + (window.occlusionState.contains(.visible) ? "" : " — unlock the screen and keep the window uncovered, then run again"))
        let ticking = await waitUntil(5) { ticks() >= 60 }
        check("engine ticks from the display link", ticking, "\(ticks()) ticks")
        check(
            "backing layer is the CAMetalLayer the engine draws into",
            view.metalLayer != nil && view.layer === view.metalLayer && (view.layer?.sublayers ?? []).isEmpty,
            "sublayers: \(view.layer?.sublayers?.count ?? 0)")
        verifyGeometry("at launch")

        // Window resizes, including the minimum size.
        for (width, height) in [(1100, 700), (1440, 900), (1024, 640), (1300, 820)] {
            window.setContentSize(NSSize(width: width, height: height))
            await pause(0.4)
            verifyGeometry("after resize to \(width)x\(height)")
        }

        // Continuous resize: one new size per frame, as a drag would produce.
        let beforeDrag = ticks()
        for step in 0..<60 {
            window.setContentSize(NSSize(width: 1040 + step * 6, height: 650 + step * 3))
            await pause(1.0 / 60.0)
        }
        await pause(0.3)
        verifyGeometry("after a 60-step continuous resize")
        check("engine kept drawing during the continuous resize", ticks() > beforeDrag + 30, "\(ticks() - beforeDrag) ticks")

        // Pointer input through the AppKit event handlers.
        if let before = try? session.cameraState(),
            let down = mouseEvent(.leftMouseDown, view, x: 200, y: 200),
            let drag = mouseEvent(.leftMouseDragged, view, x: 320, y: 150),
            let up = mouseEvent(.leftMouseUp, view, x: 320, y: 150)
        {
            view.mouseDown(with: down)
            check("a click gives the viewport keyboard focus", window.firstResponder === view)
            view.mouseDragged(with: drag)
            view.mouseUp(with: up)
            await pause(0.15)
            let after = (try? session.cameraState()) ?? before
            // 120 pt right and 50 pt up at 0.006 rad per point.
            let yawOK = abs((after.yaw - before.yaw) - (-0.72)) < 0.001
            let pitchOK = abs((after.pitch - before.pitch) - (-0.30)) < 0.001
            check(
                "drag orbits the camera by the expected angle", yawOK && pitchOK,
                String(format: "yaw %+.3f, pitch %+.3f", after.yaw - before.yaw, after.pitch - before.pitch))

            if let cgScroll = CGEvent(
                scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: 60, wheel2: 0, wheel3: 0),
                let scroll = NSEvent(cgEvent: cgScroll)
            {
                view.scrollWheel(with: scroll)
                await pause(0.15)
                let zoomed = (try? session.cameraState()) ?? after
                check(
                    "scroll zooms the camera", zoomed.distance < after.distance,
                    String(format: "distance %.3f -> %.3f", after.distance, zoomed.distance))
            } else {
                check("scroll zooms the camera", false, "could not build a scroll event")
            }
        } else {
            check("drag orbits the camera by the expected angle", false, "could not build mouse events")
        }

        // Picture of what the engine presented.
        let picture = reportURL.deletingLastPathComponent().appendingPathComponent("studio-viewport.png")
        try? FileManager.default.removeItem(at: picture)
        do {
            try session.requestScreenshot(to: picture)
            let written = await waitUntil(5) { FileManager.default.fileExists(atPath: picture.path) }
            await pause(0.2)
            let image = NSImage(contentsOf: picture)?.representations.first
            let expected = view.backingSize
            let colors = distinctColors(in: picture)
            check(
                "viewport picture shows a lit scene, not a blank frame", colors >= 24,
                "\(colors) distinct colors on a 32x32 sample grid")
            check(
                "viewport picture has the drawable's size",
                written && image?.pixelsWide == Int(expected?.widthPx ?? 0) && image?.pixelsHigh == Int(expected?.heightPx ?? 0),
                "\(image?.pixelsWide ?? 0)x\(image?.pixelsHigh ?? 0) at \(picture.path)")
        } catch {
            check("viewport picture has the drawable's size", false, "\(error)")
        }

        // Detach and attach the surface repeatedly, watching memory.
        await pause(0.5)
        let memoryBefore = footprintMiB()
        var cyclesOK = true
        let cycles = Int(ProcessInfo.processInfo.environment["D2O_SELFTEST_CYCLES"] ?? "") ?? 20
        for cycle in 0..<cycles {
            if cycle > 0, cycle % 20 == 0 {
                print(String(format: "SELFTEST cycle %d footprint %.1f MiB", cycle, footprintMiB()))
            }
            view.detach()
            cyclesOK = cyclesOK && !view.isAttached && (try? session.stats().viewportAttached) == false
            view.reattach()
            cyclesOK = cyclesOK && view.isAttached
            await pause(0.1)
        }
        await pause(0.5)
        let memoryAfter = footprintMiB()
        report.measurements["footprint_before_cycles_mib"] = memoryBefore
        report.measurements["footprint_after_20_cycles_mib"] = memoryAfter
        check("\(cycles) detach/attach cycles", cyclesOK && view.lastError == nil, view.lastError ?? "")
        // Footprint readings move by about 20 MiB from one second to the next
        // (GPU allocations are released lazily). A leak of one surface per cycle
        // would be far above 5 %.
        check(
            "memory stable across the cycles (under 5 % growth)", memoryAfter < memoryBefore * 1.05,
            String(format: "%.1f -> %.1f MiB", memoryBefore, memoryAfter))
        verifyGeometry("after the detach/attach cycles")

        // Close the project and open it again: a new engine session and a new view.
        let project = session.projectRoot
        var reopenFailures: [String] = []
        for round in 1...3 {
            let oldView = model.viewport
            controller.closeProject()
            await pause(0.3)
            if oldView?.isAttached == true { reopenFailures.append("round \(round): old view still attached") }
            controller.openProject(at: project)
            let attached = await waitUntil(5) { model.viewport.map { $0 !== oldView && $0.isAttached } ?? false }
            if !attached { reopenFailures.append("round \(round): new view did not attach") }
            let start = ticks()
            let ticking = await waitUntil(3) { ticks() > start + 20 }
            if !ticking { reopenFailures.append("round \(round): no ticks") }
        }
        check(
            "project closed and reopened 3 times", reopenFailures.isEmpty && model.errorMessage == nil,
            (reopenFailures + [model.errorMessage ?? ""]).joined(separator: " "))
        report.measurements["footprint_after_3_reopens_mib"] = footprintMiB()
        verifyGeometry("after reopening the project")

        await shellChecks(project: project)

        guard let liveView = model.viewport, let liveWindow = liveView.window else { return }

        // Minimise and restore.
        liveWindow.miniaturize(nil)
        await pause(1.5)
        let hiddenStart = ticks()
        await pause(0.5)
        report.measurements["ticks_per_second_while_minimised"] = Double(ticks() - hiddenStart) * 2
        liveWindow.deminiaturize(nil)
        await pause(1.5)
        let restoredStart = ticks()
        let resumed = await waitUntil(3) { ticks() > restoredStart + 20 }
        check("drawing resumes after minimise", resumed && liveView.lastError == nil, liveView.lastError ?? "")
        verifyGeometry("after minimise and restore")

        // Full screen and back.
        liveWindow.toggleFullScreen(nil)
        await pause(2.5)
        check("window entered full screen", liveWindow.styleMask.contains(.fullScreen))
        verifyGeometry("in full screen")
        liveWindow.toggleFullScreen(nil)
        await pause(2.5)
        check("window left full screen", !liveWindow.styleMask.contains(.fullScreen))
        verifyGeometry("after leaving full screen")

        // Steady-state cost of a frame on the main thread.
        await pause(0.5)
        let steadyStart = ticks()
        await pause(4)  // more than the 240 ticks the engine keeps, at 60 Hz
        let steadyTicks = Double(ticks() - steadyStart)
        let refresh = Double(liveWindow.screen?.maximumFramesPerSecond ?? 60)
        report.measurements["display_refresh_hz"] = refresh
        report.measurements["ticks_per_second"] = steadyTicks / 4
        if let stats = try? model.session?.stats() {
            report.measurements["tick_ms_p50"] = Double(stats.tickMsP50)
            report.measurements["tick_ms_p95"] = Double(stats.tickMsP95)
            report.measurements["tick_ms_max"] = Double(stats.tickMsMax)
            report.measurements["drawable_width_px"] = Double(stats.viewportWidthPx)
            report.measurements["drawable_height_px"] = Double(stats.viewportHeightPx)
            check(
                "frame cost p95 leaves half the frame to the UI", Double(stats.tickMsP95) < 500 / refresh,
                String(format: "p50 %.2f ms, p95 %.2f ms, max %.2f ms, budget %.2f ms", stats.tickMsP50, stats.tickMsP95, stats.tickMsMax, 1000 / refresh))
        }
        check(
            "engine ticks at the display rate", steadyTicks / 4 > refresh * 0.9,
            String(format: "%.1f ticks/s on a %.0f Hz display", steadyTicks / 4, refresh))
        report.measurements["footprint_end_mib"] = footprintMiB()
        check("no engine error during the run", liveView.lastError == nil && model.errorMessage == nil, model.errorMessage ?? "")
    }

    /// Draws a window's content into a PNG next to the report, for a human to
    /// look at, title bar included. The Metal viewport stays blank in it: its
    /// pixels live on the GPU.
    private func savePicture(of window: NSWindow?, named name: String) {
        guard let window, let frameView = window.contentView?.superview ?? window.contentView,
            let layer = frameView.layer
        else { return }
        let scale = window.backingScaleFactor
        let width = Int(frameView.bounds.width * scale), height = Int(frameView.bounds.height * scale)
        guard width > 0, height > 0,
            let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return }
        context.scaleBy(x: scale, y: scale)
        // The presentation layer holds what is on screen, animations included.
        (layer.presentation() ?? layer).render(in: context)
        guard let image = context.makeImage() else { return }
        let url = reportURL.deletingLastPathComponent().appendingPathComponent(name)
        try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: url)
    }

    // MARK: Shell

    private func menuItems(_ menu: NSMenu?) -> [NSMenuItem] {
        (menu?.items ?? []).flatMap { [$0] + menuItems($0.submenu) }
    }

    /// Panels, commands, menus, palette, appearance, layout and project
    /// life cycle, driven through the same commands the user triggers.
    private func shellChecks(project: URL) async {
        guard let split = controller.workspace?.split, let view = model.viewport, let window = view.window,
            let snapshot = model.snapshot, let stats = try? model.session?.stats()
        else {
            check("workspace is ready for the shell checks", false)
            return
        }
        let commands = controller.commands

        // The palette and the keyboard focus need Studio to be the active application.
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        let active = await waitUntil(3) { NSApp.isActive && window.isKeyWindow }
        check(
            "Studio is the active application", active,
            active ? "" : "another application took the focus — leave the Mac alone during the self-test")

        // Scene model read from the engine.
        check(
            "navigator model lists the engine's objects",
            !snapshot.scene.objects.isEmpty && snapshot.scene.objects.count == stats.objects
                && snapshot.revision == stats.sceneRevision,
            "\(snapshot.scene.objects.count) objects, engine reports \(stats.objects)")
        if let first = snapshot.scene.objects.first {
            model.selection = first.id
            await pause(0.1)
            check("selecting an object feeds the inspector", model.selectedObject?.id == first.id, first.name)
        }
        check(
            "window shows the project and the scene", window.title == snapshot.project.name
                && window.subtitle == snapshot.scene.name, "\(window.title) — \(window.subtitle)")

        // Smallest window: every panel keeps its minimum and nothing overlaps.
        window.setContentSize(
            NSSize(width: WorkspaceLayout.windowMinimum.width, height: WorkspaceLayout.windowMinimum.height))
        await pause(0.5)
        let navigator = split.thickness(.navigator), inspector = split.thickness(.inspector)
        let drawer = split.thickness(.drawer)
        check(
            "panels keep their minimum sizes at 1024x640, without overlap",
            navigator >= WorkspaceLayout.navigatorRange.lowerBound
                && inspector >= WorkspaceLayout.inspectorRange.lowerBound
                && drawer >= WorkspaceLayout.drawerRange.lowerBound
                && view.bounds.width >= WorkspaceLayout.viewportMinimum.width
                && view.bounds.height >= WorkspaceLayout.viewportMinimum.height
                && navigator + inspector + view.bounds.width <= WorkspaceLayout.windowMinimum.width
                && drawer + view.bounds.height <= split.view.bounds.height,
            "navigator \(Int(navigator)), viewport \(Int(view.bounds.width))x\(Int(view.bounds.height)), inspector \(Int(inspector)), bottom \(Int(drawer))")
        verifyGeometry("at the minimum window size with every panel open")

        // Each panel hides and comes back through its command.
        let attachCount = view.attachCount
        var toggleFailures: [String] = []
        for (panel, id) in [
            (WorkspacePanel.navigator, "view.toggleNavigator"), (.inspector, "view.toggleInspector"),
            (.drawer, "view.toggleDrawer"),
        ] {
            let sizeBefore = split.thickness(panel)
            let viewportBefore = view.bounds.size
            let titleBefore = commands.command(id)?.title() ?? ""
            commands.perform(id)
            await pause(0.5)
            let grew = panel == .drawer ? view.bounds.height > viewportBefore.height : view.bounds.width > viewportBefore.width
            if split.isVisible(panel) || split.thickness(panel) != 0 || !grew { toggleFailures.append("\(panel.title) did not hide") }
            if commands.command(id)?.title() == titleBefore || !titleBefore.hasPrefix("Hide") {
                toggleFailures.append("\(panel.title) title did not change")
            }
            commands.perform(id)
            await pause(0.5)
            if !split.isVisible(panel) || abs(split.thickness(panel) - sizeBefore) > 1 || view.bounds.size != viewportBefore {
                toggleFailures.append("\(panel.title) came back at \(Int(split.thickness(panel))) instead of \(Int(sizeBefore))")
            }
        }
        check("each panel hides and returns at its size", toggleFailures.isEmpty, toggleFailures.joined(separator: "; "))
        check(
            "hiding panels never recreates the viewport surface",
            view.attachCount == attachCount && view === model.viewport && view.isAttached,
            "\(view.attachCount) surface(s)")
        verifyGeometry("after toggling the panels")

        // Menus are built from the registry.
        let items = menuItems(NSApp.mainMenu)
        let inMenus = Set(items.compactMap { $0.representedObject as? String })
        let registered = Set(commands.commands.map(\.id))
        check(
            "every command has a menu item and every menu command exists", inMenus == registered,
            "missing \(registered.subtracting(inMenus).sorted()), unknown \(inMenus.subtracting(registered).sorted())")
        let keys = items.filter { !$0.keyEquivalent.isEmpty }
            .map { "\($0.keyEquivalentModifierMask.rawValue)+\($0.keyEquivalent)" }
        check("no two menu items share a shortcut", Set(keys).count == keys.count, "\(keys.count) shortcuts")
        let closeItem = items.first { $0.representedObject as? String == "file.closeProject" }
        check(
            "menu enabling follows the command", closeItem.map { controller.dispatcher.validateMenuItem($0) } == true)

        // Command palette.
        let palette = controller.palette
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        _ = await waitUntil(3) { NSApp.isActive && window.isKeyWindow }
        let activeForPalette = NSApp.isActive
        commands.perform("view.commandPalette")
        await pause(0.4)
        let opened = palette.isOpen
        palette.model.query = "insp"
        await pause(0.2)
        savePicture(of: palette.window, named: "studio-palette.png")
        let firstResult = palette.model.results.first?.id
        palette.runSelection()
        await pause(0.5)
        check(
            "palette finds and runs a command", opened && firstResult == "view.toggleInspector" && !palette.isOpen
                && !split.isVisible(.inspector),
            "opened: \(opened), Studio active: \(activeForPalette), first result for “insp”: \(firstResult ?? "none")")
        // Back to a known state whatever happened above.
        split.setVisible(.inspector, true, animated: false)
        await pause(0.3)
        if let target = snapshot.scene.objects.last {
            commands.perform("view.commandPalette")
            await pause(0.3)
            palette.model.query = target.name
            let found = palette.model.results.first { $0.kind == .object }
            palette.model.selectedIndex = palette.model.results.firstIndex { $0.id == found?.id } ?? 0
            palette.runSelection()
            await pause(0.2)
            check("palette jumps to a scene object", model.selection == target.id, target.name)
        }
        commands.perform("view.commandPalette")
        await pause(0.3)
        palette.model.query = "zzzzqqq"
        let emptyResults = palette.model.results.isEmpty
        palette.close()
        check("palette shows no result for nonsense and closes", emptyResults && !palette.isOpen)

        // Appearance.
        func isDark() -> Bool { window.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua }
        commands.perform("view.appearance.dark")
        await pause(0.3)
        let dark = isDark()
        savePicture(of: window, named: "studio-workspace-dark.png")
        commands.perform("view.appearance.light")
        await pause(0.3)
        let light = !isDark()
        savePicture(of: window, named: "studio-workspace-light.png")
        commands.perform("view.appearance.system")
        await pause(0.2)
        check("appearance switches between dark, light and system", dark && light && NSApp.appearance == nil)

        // Keyboard: Tab leaves the viewport and comes back to it.
        window.makeFirstResponder(view)
        var stops: [ObjectIdentifier] = []
        var chain: [String] = []
        var returned = false
        var current: NSView = view
        for _ in 0..<24 {
            // What the Tab key does: move on from the control that has the focus.
            window.selectKeyView(following: current)
            guard let responder = window.firstResponder as? NSView else { break }
            // A text field edits through a shared field editor: the field is its delegate.
            let owner = ((responder as? NSText)?.delegate as? NSView) ?? responder
            if owner === view {
                returned = true
                break
            }
            stops.append(ObjectIdentifier(owner))
            chain.append(String(describing: type(of: owner)))
            current = owner
        }
        check(
            "Tab moves the keyboard focus out of the viewport and back", returned && !stops.isEmpty,
            "\(Set(stops).count) other stop(s), chain: \(chain.prefix(6))")
        window.makeFirstResponder(view)

        // Layout is restored for the project.
        window.setContentSize(NSSize(width: 1300, height: 820))
        await pause(0.3)
        split.splitView.setPosition(260, ofDividerAt: 0)
        if split.isVisible(.inspector) { commands.perform("view.toggleInspector") }
        await pause(0.5)
        controller.closeProject()
        await pause(0.4)
        check(
            "closing the project shows Welcome with the project in the recents",
            controller.isWelcomeVisible && controller.workspace == nil && !controller.hasProject
                && controller.recents.first?.path == project.standardizedFileURL.path
                && !commands.isEnabled("file.closeProject"),
            controller.recents.first?.path ?? "no recent")
        let welcomeWindow = NSApp.windows.first { $0.title.hasPrefix("Welcome") }
        savePicture(of: welcomeWindow, named: "studio-welcome.png")
        commands.perform("file.newProject")
        await pause(0.8)
        savePicture(of: welcomeWindow?.attachedSheet, named: "studio-new-project.png")
        check("New Project opens its sheet on the Welcome window", welcomeWindow?.attachedSheet != nil)
        controller.welcomeModel.isCreatingProject = false
        await pause(0.6)
        commands.perform("app.settings")
        await pause(0.4)
        let settingsWindow = NSApp.windows.first { $0.title == "Settings" && $0.isVisible }
        savePicture(of: settingsWindow, named: "studio-settings.png")
        check("Settings opens its window", settingsWindow != nil)
        settingsWindow?.close()
        controller.openProject(at: project)
        _ = await waitUntil(5) { model.viewport?.isAttached == true }
        await pause(0.5)
        if let restored = controller.workspace?.split {
            check(
                "panel layout is restored when the project reopens",
                !restored.isVisible(.inspector) && abs(restored.thickness(.navigator) - 260) <= 1
                    && restored.isVisible(.drawer) && !controller.isWelcomeVisible,
                "navigator \(Int(restored.thickness(.navigator))) pt, inspector visible: \(restored.isVisible(.inspector))")
            commands.perform("view.toggleInspector")
            await pause(0.5)
        } else {
            check("panel layout is restored when the project reopens", false, "no workspace")
        }

        // A folder that is not a project: readable reason, nothing changes.
        let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("d2o-selftest-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: scratch) }
        let refused = !controller.openProject(at: scratch)
        check(
            "a folder without project.json is refused and the open project stays",
            refused && (controller.lastReportedError ?? "").contains("no project.json")
                && model.projectURL == project.standardizedFileURL && model.viewport?.isAttached == true,
            controller.lastReportedError ?? "")

        // A project whose scene the engine refuses, while another is open:
        // Studio must come back to Welcome, not end up with no window.
        let broken = scratch.appendingPathComponent("Broken")
        try? FileManager.default.createDirectory(at: broken.appendingPathComponent("scenes"), withIntermediateDirectories: true)
        try? #"{"schemaVersion":1,"name":"Broken","mainScene":"scenes/Main.scene.json"}"#
            .write(to: broken.appendingPathComponent("project.json"), atomically: true, encoding: .utf8)
        try? "{ not a scene".write(
            to: broken.appendingPathComponent("scenes/Main.scene.json"), atomically: true, encoding: .utf8)
        let brokenRefused = !controller.openProject(at: broken)
        await pause(0.5)
        check(
            "a project with a broken scene is refused and Welcome comes back",
            brokenRefused && !controller.hasProject && controller.isWelcomeVisible && controller.workspace == nil
                && !(controller.lastReportedError ?? "").isEmpty,
            controller.lastReportedError ?? "")
        controller.openProject(at: project)
        _ = await waitUntil(5) { model.viewport?.isAttached == true }
        await pause(0.3)

        // Closing the window the way the user does (red button, ⌘W).
        controller.workspace?.window?.performClose(nil)
        await pause(0.6)
        check(
            "closing the project window closes the project and shows Welcome",
            !controller.hasProject && controller.workspace == nil && controller.isWelcomeVisible
                && NSApp.windows.contains { $0.isVisible })
        controller.openProject(at: project)
        _ = await waitUntil(5) { model.viewport?.isAttached == true }
        await pause(0.3)

        // New project from the bundled template.
        guard let template = controller.templates.templates.first else {
            check("a project is created from a bundled template and opens", false, "no template in the application")
            return
        }
        do {
            // With the sheet open, as when the user presses Create.
            commands.perform("file.newProject")
            await pause(0.8)
            let sheetWasOpen = controller.welcomeHasSheet
            try controller.createProject(name: "Self Test Game", in: scratch, template: template)
            _ = await waitUntil(5) { model.viewport?.isAttached == true }
            await pause(0.8)
            check(
                "creating from the New Project sheet closes the sheet and Welcome",
                sheetWasOpen && !controller.isWelcomeVisible && !controller.welcomeHasSheet
                    && !controller.welcomeModel.isCreatingProject)
            let created = scratch.appendingPathComponent("Self Test Game")
            check(
                "a project is created from a bundled template and opens",
                model.projectURL == created.standardizedFileURL && model.projectName == "Self Test Game"
                    && (model.snapshot?.scene.objects.count ?? 0) > 0 && controller.workspace?.window?.title == "Self Test Game",
                "\(model.snapshot?.scene.objects.count ?? 0) objects from “\(template.title)”")
            var refusedTwice = false
            do {
                try controller.createProject(name: "Self Test Game", in: scratch, template: template)
            } catch {
                refusedTwice = (error as? ProjectError) == .alreadyExists(created)
            }
            check("creating over an existing folder is refused", refusedTwice)
        } catch {
            check("a project is created from a bundled template and opens", false, "\(error)")
        }
        controller.openProject(at: project)
        _ = await waitUntil(5) { model.viewport?.isAttached == true && model.projectURL == project.standardizedFileURL }
        try? FileManager.default.removeItem(at: scratch)
        let stale = controller.recents.first { $0.name == "Self Test Game" }
        check(
            "a recent project whose folder is gone stays listed as unavailable",
            stale != nil && stale?.isAvailable == false && controller.recents.first?.isAvailable == true)
        await pause(0.5)
    }

    private func finish() {
        let failed = report.checks.filter { !$0.passed }.count
        #if DEBUG
            report.notes.append("build: debug")
        #else
            report.notes.append("build: release")
        #endif
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(report) {
            try? data.write(to: reportURL, options: .atomic)
        }
        for (name, value) in report.measurements.sorted(by: { $0.key < $1.key }) {
            print(String(format: "SELFTEST measure %@ = %.2f", name, value))
        }
        print("SELFTEST \(report.checks.count - failed)/\(report.checks.count) checks passed")
        controller.prepareToTerminate()
        exit(failed == 0 ? 0 : 1)
    }
}
