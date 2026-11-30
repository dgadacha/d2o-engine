import AppKit
import StudioKit
import SwiftUI

@MainActor
final class WelcomeModel: ObservableObject {
    @Published var recents: [RecentProject]
    @Published var isCreatingProject = false

    init(recents: [RecentProject]) {
        self.recents = recents
    }
}

@MainActor
final class WelcomeWindowController: NSWindowController {
    init(controller: StudioController) {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 760, height: 460),
            styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.title = "Welcome to D2O Studio"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.tabbingMode = .disallowed
        let host = NSHostingController(rootView: WelcomeView(controller: controller, model: controller.welcomeModel))
        host.sizingOptions = []
        window.contentViewController = host
        window.setContentSize(NSSize(width: 760, height: 460))
        window.center()
        super.init(window: window)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("WelcomeWindowController is created in code")
    }

    func show() {
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
    }
}

struct WelcomeView: View {
    let controller: StudioController
    @ObservedObject var model: WelcomeModel
    @State private var selection: RecentProject.ID?

    var body: some View {
        HStack(spacing: 0) {
            actions
                .frame(width: 320)
                .frame(maxHeight: .infinity)
                .background(DS.Color.window.color)
            Divider()
            recents
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(DS.Color.panel.color)
        }
        .sheet(isPresented: $model.isCreatingProject) {
            NewProjectSheet(controller: controller, isPresented: $model.isCreatingProject)
        }
    }

    private var actions: some View {
        VStack(spacing: DS.Space.l) {
            Spacer()
            BrandMark()
            VStack(spacing: DS.Space.xs) {
                Text("D2O Studio").font(DS.Font.welcomeTitle)
                Text("Version \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "development")")
                    .font(DS.Font.secondary)
                    .foregroundStyle(DS.Color.textSecondary.color)
            }
            VStack(spacing: DS.Space.s) {
                Button {
                    controller.commands.perform("file.newProject")
                } label: {
                    Label("New Project…", systemImage: "plus.square").frame(maxWidth: .infinity)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!controller.commands.isEnabled("file.newProject"))
                Button {
                    controller.commands.perform("file.openProject")
                } label: {
                    Label("Open Project…", systemImage: "folder").frame(maxWidth: .infinity)
                }
            }
            .controlSize(.large)
            .frame(width: 220)
            Spacer()
        }
        .padding(DS.Space.xl)
    }

    @ViewBuilder private var recents: some View {
        if model.recents.isEmpty {
            EmptyState(
                "No Recent Projects", message: "Projects you open appear here.", systemImage: "clock")
        } else {
            VStack(spacing: 0) {
                PanelHeader("Recent Projects")
                    .padding(.top, DS.Space.xl)
                List(model.recents, selection: $selection) { project in
                    RecentRow(project: project)
                        .tag(project.id)
                        .contextMenu {
                            Button("Open") { controller.openProject(at: project.url) }
                                .disabled(!project.isAvailable)
                            Button("Show in Finder") {
                                NSWorkspace.shared.activateFileViewerSelecting([project.url])
                            }
                            .disabled(!project.isAvailable)
                            Divider()
                            Button("Remove from Recent Projects") { controller.removeRecent(project) }
                        }
                }
                .listStyle(.inset)
                .scrollContentBackground(.hidden)
                .contextMenu(forSelectionType: RecentProject.ID.self) { _ in
                } primaryAction: { ids in
                    // Double-click or Return.
                    if let project = model.recents.first(where: { ids.contains($0.id) }), project.isAvailable {
                        controller.openProject(at: project.url)
                    }
                }
                .accessibilityLabel("Recent projects")
            }
        }
    }
}

private struct RecentRow: View {
    let project: RecentProject

    var body: some View {
        let available = project.isAvailable
        HStack(spacing: DS.Space.m) {
            Image(systemName: available ? "cube" : "questionmark.folder")
                .font(.system(size: 18))
                .frame(width: 24)
                .foregroundStyle(DS.Color.textSecondary.color)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(project.name).font(DS.Font.body).lineLimit(1)
                Text(available ? shortPath : "Not found — \(shortPath)")
                    .font(DS.Font.secondary)
                    .foregroundStyle(DS.Color.textSecondary.color)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: DS.Space.s)
            Text(project.lastOpened.formatted(.relative(presentation: .named)))
                .font(DS.Font.secondary)
                .foregroundStyle(DS.Color.textSecondary.color)
        }
        .padding(.vertical, DS.Space.xs)
        .opacity(available ? 1 : 0.6)
        .accessibilityElement(children: .combine)
    }

    private var shortPath: String {
        (project.path as NSString).abbreviatingWithTildeInPath
    }
}

/// The application icon, taken from the bundle: one source for the Dock,
/// the About panel and this window.
struct BrandMark: View {
    var body: some View {
        Image(nsImage: NSApp.applicationIconImage)
            .resizable()
            .interpolation(.high)
            .frame(width: 112, height: 112)
            .accessibilityHidden(true)
    }
}

/// Name, location and template of a new project. Create stays disabled
/// until the project can really be created.
struct NewProjectSheet: View {
    let controller: StudioController
    @Binding var isPresented: Bool
    @State private var name = "My Game"
    @State private var location: URL
    @State private var templateID: String
    @State private var failure: String?

    init(controller: StudioController, isPresented: Binding<Bool>) {
        self.controller = controller
        self._isPresented = isPresented
        _location = State(initialValue: controller.defaultProjectLocation)
        _templateID = State(initialValue: controller.templates.available.first?.id ?? "")
    }

    private var template: ProjectTemplate? {
        controller.templates.available.first { $0.id == templateID }
    }

    /// Why the project cannot be created, or nil when it can.
    private var problem: String? {
        do {
            let valid = try ProjectCreator.validate(name: name)
            if FileManager.default.fileExists(atPath: location.appendingPathComponent(valid).path) {
                return ProjectError.alreadyExists(location.appendingPathComponent(valid)).errorDescription
            }
            return template == nil ? "Choose a template." : nil
        } catch {
            return (error as? LocalizedError)?.errorDescription
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.l) {
            Text("New Project").font(.title3.weight(.semibold))
            Form {
                TextField("Name:", text: $name)
                LabeledContent("Location:") {
                    HStack {
                        Text((location.path as NSString).abbreviatingWithTildeInPath)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Button("Choose…") { chooseLocation() }
                    }
                }
                Picker("Template:", selection: $templateID) {
                    ForEach(controller.templates.available) { template in
                        Text(template.title).tag(template.id)
                    }
                }
                if let summary = template?.summary, !summary.isEmpty {
                    LabeledContent("") {
                        Text(summary).font(DS.Font.secondary).foregroundStyle(DS.Color.textSecondary.color)
                    }
                }
            }
            if let message = failure ?? problem {
                StatusIndicator(.warning, message).fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Spacer()
                Button("Cancel") { isPresented = false }.keyboardShortcut(.cancelAction)
                Button("Create") { create() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(problem != nil)
            }
        }
        .padding(DS.Space.xl)
        .frame(width: 480)
        .onChange(of: name) { failure = nil }
    }

    private func chooseLocation() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.directoryURL = location
        panel.prompt = "Choose"
        panel.message = "Choose where to create the project folder"
        if panel.runModal() == .OK, let url = panel.url {
            location = url
            failure = nil
        }
    }

    private func create() {
        guard let template else { return }
        do {
            try controller.createProject(name: name, in: location, template: template)
            isPresented = false
        } catch {
            failure = (error as? LocalizedError)?.errorDescription ?? String(describing: error)
        }
    }
}
