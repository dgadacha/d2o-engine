import EngineBridge
import SwiftUI

struct WorkspaceView: View {
    @EnvironmentObject private var model: StudioModel

    var body: some View {
        Group {
            if let session = model.session {
                HSplitView {
                    ViewportView(
                        session: session,
                        onCreate: { model.register(viewport: $0) },
                        onFatalError: { model.engineFailed($0) }
                    )
                    .frame(minWidth: 320, minHeight: 240)
                    .layoutPriority(1)
                    .accessibilityLabel("3D viewport")

                    if model.showsDiagnostics {
                        DiagnosticsPanel(stats: model.stats, errorMessage: model.errorMessage)
                            .frame(minWidth: 220, idealWidth: 280, maxWidth: 420)
                    }
                }
            } else {
                NoProjectView(errorMessage: model.errorMessage) { model.chooseProject() }
            }
        }
        .navigationTitle(model.projectName ?? "D2O Studio")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Toggle(isOn: $model.showsDiagnostics) {
                    Label("Diagnostics", systemImage: "sidebar.trailing")
                }
                .toggleStyle(.button)
                .help("Show or hide the diagnostics panel")
                .disabled(model.session == nil)
            }
        }
    }
}

private struct NoProjectView: View {
    let errorMessage: String?
    let open: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "cube.transparent")
                .font(.system(size: 40, weight: .light))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text("No project open")
                .font(.title2)
            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .textSelection(.enabled)
            }
            Button("Open Project…", action: open)
                .keyboardShortcut("o")
                .controlSize(.large)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Live numbers measured by the engine. Nothing here is estimated.
private struct DiagnosticsPanel: View {
    let stats: EngineStats?
    let errorMessage: String?

    var body: some View {
        Form {
            if let errorMessage {
                Section("Engine error") {
                    Label(errorMessage, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red)
                        .textSelection(.enabled)
                }
            }
            Section("Scene") {
                row("Objects", stats.map { "\($0.objects)" })
                row("Simulation ticks", stats.map { "\($0.fixedTicks)" })
            }
            Section("Viewport") {
                row("Drawable", stats.map { "\($0.viewportWidthPx) × \($0.viewportHeightPx) px" })
                row("Frames", stats.map { "\($0.ticks)" })
            }
            Section("Frame cost on the main thread") {
                row("Median", stats.map { String(format: "%.2f ms", $0.tickMsP50) })
                row("95th percentile", stats.map { String(format: "%.2f ms", $0.tickMsP95) })
                row("Worst of last 240", stats.map { String(format: "%.2f ms", $0.tickMsMax) })
            }
        }
        .formStyle(.grouped)
    }

    private func row(_ title: String, _ value: String?) -> some View {
        LabeledContent(title) {
            Text(value ?? "—").monospacedDigit()
        }
    }
}
