import AppKit
import EngineBridge
import QuartzCore
import StudioKit

/// The 3D viewport: an AppKit view whose backing layer is the `CAMetalLayer`
/// the engine renders into. It owns the display link that ticks the engine
/// and forwards pointer input.
@MainActor
final class MetalViewportView: NSView {
    private let session: EngineSession
    private weak var model: StudioModel?
    private let commands: CommandRegistry?
    private var displayLink: CADisplayLink?
    private var attachedSize: ViewportSize?

    /// Called once when the engine reports an error it cannot recover from.
    var onFatalError: ((String) -> Void)?
    private(set) var lastError: String?

    /// `model` and `commands` are nil in tests that only draw.
    init(session: EngineSession, model: StudioModel? = nil, commands: CommandRegistry? = nil) {
        self.session = session
        self.model = model
        self.commands = commands
        super.init(frame: .zero)
        wantsLayer = true
        layerContentsRedrawPolicy = .duringViewResize
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("MetalViewportView is created in code")
    }

    // MARK: Layer

    override func makeBackingLayer() -> CALayer {
        let layer = CAMetalLayer()
        layer.isOpaque = true
        // The engine sets the drawable size; the layer must not stretch an old frame.
        layer.contentsGravity = .topLeft
        return layer
    }

    var metalLayer: CAMetalLayer? { layer as? CAMetalLayer }

    override var isFlipped: Bool { true }  // pointer positions from the top left
    override var isOpaque: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// Drawable size the engine should render at, from the view's backing store.
    var backingSize: ViewportSize? {
        guard let window else { return nil }
        let pixels = convertToBacking(bounds).size
        let width = UInt32(max(0, pixels.width.rounded()))
        let height = UInt32(max(0, pixels.height.rounded()))
        guard width > 0, height > 0 else { return nil }
        return ViewportSize(widthPx: width, heightPx: height, scale: Float(window.backingScaleFactor))
    }

    var isAttached: Bool { attachedSize != nil }

    /// An orange frame around the viewport while the game runs.
    var showsPlayFrame = false {
        didSet {
            guard showsPlayFrame != oldValue else { return }
            layer?.borderWidth = showsPlayFrame ? 2 : 0
            layer?.borderColor = showsPlayFrame ? DS.Color.brandAccent.nsColor.cgColor : nil
        }
    }
    /// How many times a surface was created for this view. Hiding a panel
    /// must not change it.
    private(set) var attachCount = 0

    // MARK: Lifecycle

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil {
            detach()
        } else {
            syncWithWindow()
        }
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        syncWithWindow()
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        syncWithWindow()
    }

    /// Attaches on first use, then keeps the engine's drawable in step with the view.
    private func syncWithWindow() {
        guard let window, session.isOpen, lastError == nil else { return }
        metalLayer?.contentsScale = window.backingScaleFactor
        guard let size = backingSize else { return }  // zero-sized while laying out
        do {
            if attachedSize == nil {
                try session.attachViewport(view: Unmanaged.passUnretained(self).toOpaque(), size: size)
                attachedSize = size
                attachCount += 1
                startDisplayLink()
            } else if attachedSize != size {
                try session.resizeViewport(size)
                attachedSize = size
            }
        } catch {
            report(error)
        }
    }

    /// Stops drawing. When this returns the engine no longer references the view.
    func detach() {
        displayLink?.invalidate()
        displayLink = nil
        guard attachedSize != nil else { return }
        attachedSize = nil
        do {
            try session.detachViewport()
        } catch {
            report(error)
        }
    }

    /// Attaches again after `detach()`, if the view is in a window.
    func reattach() {
        syncWithWindow()
    }

    // MARK: Frame loop

    private func startDisplayLink() {
        guard displayLink == nil else { return }
        // Follows the display the view is on, including its refresh rate.
        let link = displayLink(target: self, selector: #selector(step(_:)))
        link.add(to: .main, forMode: .common)  // keeps ticking during live resize and menus
        displayLink = link
    }

    @objc private func step(_ link: CADisplayLink) {
        guard attachedSize != nil else { return }
        do {
            try session.tick()
        } catch {
            report(error)
            return
        }
        // A click or a finished drag may have changed the selection or the scene.
        model?.poll()
    }

    private func report(_ error: Error) {
        let message = String(describing: error)
        lastError = message
        displayLink?.invalidate()
        displayLink = nil
        onFatalError?(message)
    }

    // MARK: Input

    private func send(_ body: () throws -> Void) {
        guard attachedSize != nil else { return }
        do { try body() } catch { report(error) }
    }

    private func forwardPosition(_ event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        send { try session.pointerMoved(x: Float(point.x), y: Float(point.y)) }
    }

    private func forwardButton(_ button: PointerButton, pressed: Bool, _ event: NSEvent) {
        forwardPosition(event)
        send { try session.pointerButton(button, pressed: pressed) }
    }

    // The engine needs the pointer position without a button down, to light
    // up the gizmo handle under it.
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(
            NSTrackingArea(
                rect: .zero, options: [.mouseMoved, .activeInKeyWindow, .inVisibleRect], owner: self, userInfo: nil))
    }

    override func mouseMoved(with event: NSEvent) { forwardPosition(event) }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        forwardButton(.primary, pressed: true, event)
    }
    override func mouseUp(with event: NSEvent) { forwardButton(.primary, pressed: false, event) }
    override func mouseDragged(with event: NSEvent) { forwardPosition(event) }

    override func rightMouseDown(with event: NSEvent) { forwardButton(.secondary, pressed: true, event) }
    override func rightMouseUp(with event: NSEvent) { forwardButton(.secondary, pressed: false, event) }
    override func rightMouseDragged(with event: NSEvent) { forwardPosition(event) }

    override func otherMouseDown(with event: NSEvent) { forwardButton(.middle, pressed: true, event) }
    override func otherMouseUp(with event: NSEvent) { forwardButton(.middle, pressed: false, event) }
    override func otherMouseDragged(with event: NSEvent) { forwardPosition(event) }

    override func scrollWheel(with event: NSEvent) {
        // Trackpads report precise deltas in points; wheels report lines.
        let scale: CGFloat = event.hasPreciseScrollingDeltas ? 1 : 10
        send {
            try session.scroll(
                dx: Float(event.scrollingDeltaX * scale), dy: Float(event.scrollingDeltaY * scale))
        }
    }

    // MARK: Keyboard

    /// Single keys act only while the viewport has the keyboard: typing "w"
    /// in a text field never changes the tool.
    static let keyCommands: [String: String] = [
        "q": "tool.select", "w": "tool.move", "e": "tool.rotate", "r": "tool.scale", "f": "object.focus",
    ]

    override func keyDown(with event: NSEvent) {
        let modifiers = event.modifierFlags.intersection([.command, .option, .control])
        guard modifiers.isEmpty, let commands else {
            super.keyDown(with: event)
            return
        }
        switch event.keyCode {
        case 53:  // Escape: abandon the drag in progress
            model?.cancelInteraction()
            return
        case 51, 117:  // Delete, Forward Delete
            commands.perform("edit.delete")
            return
        default:
            break
        }
        if let key = event.charactersIgnoringModifiers?.lowercased(), let id = Self.keyCommands[key] {
            commands.perform(id)
            return
        }
        super.keyDown(with: event)
    }

    override func magnify(with event: NSEvent) {
        // Pinch: magnification is a fraction; map it to the same zoom as scrolling.
        send { try session.scroll(dx: 0, dy: Float(event.magnification * 400)) }
    }
}
