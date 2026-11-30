import StudioKit
import SwiftUI

/// Right panel: what the selected object is made of. Values are read from
/// the engine's scene document; editing arrives with the command protocol.
struct InspectorView: View {
    @ObservedObject var model: StudioModel

    var body: some View {
        VStack(spacing: 0) {
            PanelHeader("Inspector")
            Divider()
            if let object = model.selectedObject {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        InspectorHeader(object: object)
                        Divider()
                        ForEach(object.componentNames, id: \.self) { name in
                            section(name, of: object)
                            Divider()
                        }
                        AdvancedSection(object: object)
                    }
                }
                .id(object.id)  // a new object starts with its own section states
            } else {
                EmptyState(
                    "No Selection", message: "Select an object in the scene navigator to see its properties.",
                    systemImage: "cursorarrow.rays")
            }
        }
        .background(DS.Color.panel.color)
    }

    @ViewBuilder private func section(_ name: String, of object: SceneObject) -> some View {
        ComponentSection(ComponentPresentation.title(name), systemImage: ComponentPresentation.systemImage(name)) {
            if name == "Transform" {
                let transform = object.transform
                PropertyRow("Position") { Vector3Value(transform.position) }
                PropertyRow("Rotation") { Vector3Value(transform.rotationDegrees, unit: "°") }
                PropertyRow("Scale") { Vector3Value(transform.scale) }
            } else if let value = object.components[name] {
                ForEach(ComponentPresentation.lines(component: name, value: value)) { line in
                    PropertyRow(line.label) { PropertyValueView(value: line.value) }
                }
            }
        }
    }
}

private struct InspectorHeader: View {
    let object: SceneObject

    var body: some View {
        HStack(spacing: DS.Space.s) {
            Image(systemName: object.systemImage)
                .font(.system(size: 18))
                .frame(width: 28, height: 28)
                .foregroundStyle(DS.Color.textSecondary.color)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(object.name).font(DS.Font.sectionTitle).lineLimit(1).textSelection(.enabled)
                Text(object.active ? object.kind : "\(object.kind) · Inactive")
                    .font(DS.Font.secondary)
                    .foregroundStyle(DS.Color.textSecondary.color)
            }
            Spacer(minLength: 0)
        }
        .padding(DS.Space.m)
        .accessibilityElement(children: .combine)
    }
}

private struct PropertyValueView: View {
    let value: PropertyValue

    var body: some View {
        switch value {
        case .text(let text):
            Text(text).textSelection(.enabled)
        case .vector(let numbers):
            Vector3Value(numbers)
        case .color(let components):
            HStack(spacing: DS.Space.s) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color(.sRGB, red: components[0], green: components[1], blue: components[2]))
                    .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(DS.Color.separator.color))
                    .frame(width: 28, height: 16)
                    .accessibilityHidden(true)
                Text(hex(components)).monospacedDigit().textSelection(.enabled)
            }
        }
    }

    private func hex(_ components: [Double]) -> String {
        let bytes = components.prefix(3).map { Int((min(max($0, 0), 1) * 255).rounded()) }
        return "#" + bytes.map { String(format: "%02X", $0) }.joined()
    }
}

/// Identifiers most users never need, folded by default.
private struct AdvancedSection: View {
    let object: SceneObject
    @State private var isExpanded = false

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            PropertyRow("UUID") {
                Text(object.id.uuidString.lowercased()).font(DS.Font.mono).textSelection(.enabled)
            }
            .padding(.top, DS.Space.xs)
        } label: {
            Text("Advanced").font(DS.Font.sectionTitle)
        }
        .padding(.horizontal, DS.Space.m)
        .padding(.vertical, DS.Space.s)
    }
}
