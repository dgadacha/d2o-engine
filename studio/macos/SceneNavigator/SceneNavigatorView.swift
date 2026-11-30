import StudioKit
import SwiftUI

/// Left panel: the objects of the scene as a hierarchy. Selection is shared
/// with the inspector. Editing the hierarchy arrives with the command protocol.
struct SceneNavigatorView: View {
    @ObservedObject var model: StudioModel
    @State private var search = ""
    @State private var collapsed: Set<UUID> = []

    var body: some View {
        VStack(spacing: 0) {
            PanelHeader(model.snapshot?.scene.name ?? "Scene")
            SearchField("Filter objects", text: $search)
                .padding(.horizontal, DS.Space.s)
                .padding(.bottom, DS.Space.s)
            Divider()
            content
        }
        .background(DS.Color.panel.color)
    }

    @ViewBuilder private var content: some View {
        if let snapshot = model.snapshot {
            let roots = snapshot.roots(matching: search)
            if snapshot.scene.objects.isEmpty {
                EmptyState("Empty Scene", message: "This scene has no objects.", systemImage: "square.dashed")
            } else if roots.isEmpty {
                EmptyState("No Results", message: "No object name contains “\(search)”.", systemImage: "magnifyingglass")
            } else {
                List(selection: $model.selection) {
                    NodeRows(nodes: roots, collapsed: $collapsed, forceExpanded: !search.isEmpty)
                }
                .listStyle(.sidebar)
                .scrollContentBackground(.hidden)
                .environment(\.defaultMinListRowHeight, DS.Size.row)
                .accessibilityLabel("Scene objects")
            }
        } else {
            EmptyState("No Scene", message: "Open a project to see its scene.", systemImage: "square.dashed")
        }
    }
}

/// Rows of one level of the hierarchy. Groups are open unless the user closed them.
private struct NodeRows: View {
    let nodes: [SceneNode]
    @Binding var collapsed: Set<UUID>
    let forceExpanded: Bool

    var body: some View {
        ForEach(nodes) { node in
            if let children = node.children {
                DisclosureGroup(isExpanded: expansion(of: node.id)) {
                    NodeRows(nodes: children, collapsed: $collapsed, forceExpanded: forceExpanded)
                } label: {
                    ObjectRow(object: node.object)
                }
                .tag(node.id)
            } else {
                ObjectRow(object: node.object).tag(node.id)
            }
        }
    }

    private func expansion(of id: UUID) -> Binding<Bool> {
        Binding(
            get: { forceExpanded || !collapsed.contains(id) },
            set: { isExpanded in
                if isExpanded { collapsed.remove(id) } else { collapsed.insert(id) }
            })
    }
}

private struct ObjectRow: View {
    let object: SceneObject

    var body: some View {
        HStack(spacing: DS.Space.s) {
            Image(systemName: object.systemImage)
                .frame(width: DS.Size.icon)
                .foregroundStyle(DS.Color.textSecondary.color)
                .accessibilityHidden(true)
            Text(object.name)
                .font(DS.Font.body)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 0)
            if !object.active {
                Image(systemName: "eye.slash")
                    .foregroundStyle(DS.Color.textSecondary.color)
                    .help("Inactive")
                    .accessibilityHidden(true)
            }
        }
        .opacity(object.active ? 1 : 0.6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(object.name), \(object.kind)\(object.active ? "" : ", inactive")")
    }
}
