import EngineBridge
import SwiftUI

/// SwiftUI wrapper of the AppKit viewport.
struct ViewportView: NSViewRepresentable {
    let session: EngineSession
    let onCreate: (MetalViewportView) -> Void
    let onFatalError: (String) -> Void

    func makeNSView(context: Context) -> MetalViewportView {
        let view = MetalViewportView(session: session)
        view.onFatalError = onFatalError
        onCreate(view)
        return view
    }

    func updateNSView(_ view: MetalViewportView, context: Context) {}

    static func dismantleNSView(_ view: MetalViewportView, coordinator: ()) {
        view.detach()
    }
}
