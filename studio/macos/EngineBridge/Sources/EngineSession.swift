import CD2OEngine
import Foundation

/// A failure reported by the engine, with the message it gave.
public struct EngineError: Error, CustomStringConvertible, Equatable {
    public let status: Int32
    public let message: String

    public var description: String { message }

    /// True when the session is unusable and must be recreated.
    public var isFatal: Bool {
        status == Int32(D2O_PANICKED.rawValue) || status == Int32(D2O_SESSION_DEAD.rawValue)
    }
}

public enum PointerButton: UInt32 {
    case primary = 0
    case secondary = 1
    case middle = 2
}

public struct ViewportSize: Equatable {
    public var widthPx: UInt32
    public var heightPx: UInt32
    public var scale: Float

    public init(widthPx: UInt32, heightPx: UInt32, scale: Float) {
        self.widthPx = widthPx
        self.heightPx = heightPx
        self.scale = scale
    }
}

public struct EngineStats: Equatable {
    public var ticks: UInt64
    public var fixedTicks: UInt64
    public var objects: Int
    public var tickMsP50: Float
    public var tickMsP95: Float
    public var tickMsMax: Float
    public var viewportAttached: Bool
    public var viewportWidthPx: UInt32
    public var viewportHeightPx: UInt32
    /// Changes when the scene document does.
    public var sceneRevision: UInt64
}

public struct CameraState: Equatable {
    public var pivot: SIMD3<Float>
    public var yaw: Float
    public var pitch: Float
    public var distance: Float
}

/// One engine session. The engine is main-thread only, and so is this class.
@MainActor
public final class EngineSession {
    /// ABI version this build of Studio was written against.
    public static let expectedABIVersion: UInt32 = UInt32(D2O_ABI_VERSION)

    public static var abiVersion: UInt32 { d2o_abi_version() }

    public let projectRoot: URL
    // Only touched on the main actor, and in deinit when nothing else can.
    nonisolated(unsafe) private var handle: OpaquePointer?

    /// Opens a project folder and loads its main scene.
    public init(projectRoot: URL) throws {
        guard Self.abiVersion == Self.expectedABIVersion else {
            throw EngineError(
                status: Int32(D2O_ENGINE_ERROR.rawValue),
                message: "Engine ABI \(Self.abiVersion) does not match Studio (\(Self.expectedABIVersion)).")
        }
        self.projectRoot = projectRoot
        var created: OpaquePointer?
        let status = projectRoot.path.withCString { d2o_session_create($0, &created) }
        try Self.check(status)
        handle = created
    }

    deinit {
        // `close()` is the supported path. If it was not called, the engine
        // refuses the call off the main thread and the session leaks instead
        // of crashing.
        if let handle { d2o_session_destroy(handle) }
    }

    /// Detaches the viewport and frees the engine session. Safe to call twice.
    public func close() {
        if let handle { d2o_session_destroy(handle) }
        handle = nil
    }

    public var isOpen: Bool { handle != nil }

    /// Starts drawing into an `NSView`. The view must stay alive until `detachViewport()` returns.
    public func attachViewport(view: UnsafeMutableRawPointer, size: ViewportSize) throws {
        try Self.check(d2o_viewport_attach(handle, view, size.widthPx, size.heightPx, size.scale))
    }

    public func resizeViewport(_ size: ViewportSize) throws {
        try Self.check(d2o_viewport_resize(handle, size.widthPx, size.heightPx, size.scale))
    }

    public func detachViewport() throws {
        try Self.check(d2o_viewport_detach(handle))
    }

    /// Advances one frame.
    public func tick() throws {
        try Self.check(d2o_session_tick(handle))
    }

    public func pointerMoved(x: Float, y: Float) throws {
        try Self.check(d2o_input_pointer_moved(handle, x, y))
    }

    public func pointerButton(_ button: PointerButton, pressed: Bool) throws {
        try Self.check(d2o_input_pointer_button(handle, button.rawValue, pressed ? 1 : 0))
    }

    public func scroll(dx: Float, dy: Float) throws {
        try Self.check(d2o_input_scroll(handle, dx, dy))
    }

    public func stats() throws -> EngineStats {
        var raw = D2OStats()
        try Self.check(d2o_session_stats(handle, &raw))
        return EngineStats(
            ticks: raw.ticks,
            fixedTicks: raw.fixed_ticks,
            objects: Int(raw.objects),
            tickMsP50: raw.tick_ms_p50,
            tickMsP95: raw.tick_ms_p95,
            tickMsMax: raw.tick_ms_max,
            viewportAttached: raw.viewport_attached != 0,
            viewportWidthPx: raw.viewport_width_px,
            viewportHeightPx: raw.viewport_height_px,
            sceneRevision: raw.scene_revision)
    }

    public func cameraState() throws -> CameraState {
        var raw = D2OCameraState()
        try Self.check(d2o_camera_state(handle, &raw))
        return CameraState(
            pivot: SIMD3(raw.pivot_x, raw.pivot_y, raw.pivot_z),
            yaw: raw.yaw,
            pitch: raw.pitch,
            distance: raw.distance)
    }

    /// The scene document as JSON (see `d2o_scene_snapshot_json`). Read it
    /// again only when `stats().sceneRevision` changes.
    public func sceneSnapshotJSON() throws -> String {
        var text: UnsafeMutablePointer<CChar>?
        try Self.check(d2o_scene_snapshot_json(handle, &text))
        defer { d2o_string_free(text) }
        return text.map { String(cString: $0) } ?? ""
    }

    /// Asks for a PNG of the viewport; the file is written after a later tick.
    public func requestScreenshot(to url: URL) throws {
        try Self.check(url.path.withCString { d2o_viewport_screenshot(handle, $0) })
    }

    private static func check(_ status: Int32) throws {
        guard status != Int32(D2O_OK.rawValue) else { return }
        throw EngineError(status: status, message: String(cString: d2o_last_error_message()))
    }
}
