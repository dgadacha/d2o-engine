import AppKit
import EngineBridge
import QuartzCore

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

    private let model: StudioModel
    private let reportURL: URL
    private var report = Report()

    init(model: StudioModel, reportURL: URL) {
        self.model = model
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
        (try? model.session?.stats().ticks) ?? 0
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
            check("project opened", false, model.errorMessage ?? "pass --project <folder>")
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
            model.close()
            await pause(0.3)
            if oldView?.isAttached == true { reopenFailures.append("round \(round): old view still attached") }
            model.open(projectRoot: project)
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
        model.close()
        exit(failed == 0 ? 0 : 1)
    }
}
