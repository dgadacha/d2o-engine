import Foundation

/// The engine's description of the built-in components
/// (crates/engine-core/src/catalog.rs). The inspector is built from it.
public struct ComponentCatalog: Decodable, Equatable, Sendable {
    public static let supportedVersion = 4

    public let version: Int
    public let components: [ComponentInfo]

    public static let empty = ComponentCatalog(version: supportedVersion, components: [])

    public static func decode(_ json: String) throws -> ComponentCatalog {
        try JSONDecoder().decode(ComponentCatalog.self, from: Data(json.utf8))
    }

    public func component(_ name: String) -> ComponentInfo? {
        components.first { $0.name == name }
    }

    /// Components an object does not have yet, grouped by category in
    /// catalog order, filtered by a search text.
    public func addable(to present: Set<String>, matching query: String = "") -> [(category: String, items: [ComponentInfo])] {
        let needle = query.trimmingCharacters(in: .whitespaces).lowercased()
        let candidates = components.filter { info in
            info.removable && !present.contains(info.name)
                && (needle.isEmpty || info.title.lowercased().contains(needle)
                    || info.description.lowercased().contains(needle)
                    || info.synonyms.contains { $0.lowercased().contains(needle) })
        }
        var order: [String] = []
        var groups: [String: [ComponentInfo]] = [:]
        for info in candidates {
            if groups[info.category] == nil { order.append(info.category) }
            groups[info.category, default: []].append(info)
        }
        return order.map { ($0, groups[$0] ?? []) }
    }
}

public struct ComponentInfo: Decodable, Equatable, Identifiable, Sendable {
    /// Stable identifier of the component, such as `d2o.health`.
    public let stableID: String
    public let version: Int
    /// Key of the component in the `components` table of an object.
    public let name: String
    public let title: String
    public let category: String
    public let description: String
    public let `default`: JSONValue
    public let requires: [String]
    public let removable: Bool
    /// A behavior can be switched off without being removed.
    public let behavior: Bool
    public let synonyms: [String]
    public let fields: [FieldInfo]
    /// Values that only exist while the game runs.
    public let live: [LiveInfo]
    public let events: [SignalInfo]
    public let actions: [SignalInfo]

    public var id: String { name }

    private enum Key: String, CodingKey {
        case id, version, name, title, category, description, `default`, requires, removable, behavior, synonyms
        case fields, live, events, actions
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: Key.self)
        name = try container.decode(String.self, forKey: .name)
        stableID = try container.decodeIfPresent(String.self, forKey: .id) ?? name
        version = try container.decodeIfPresent(Int.self, forKey: .version) ?? 1
        title = try container.decode(String.self, forKey: .title)
        category = try container.decode(String.self, forKey: .category)
        description = try container.decode(String.self, forKey: .description)
        `default` = try container.decode(JSONValue.self, forKey: .default)
        requires = try container.decodeIfPresent([String].self, forKey: .requires) ?? []
        removable = try container.decodeIfPresent(Bool.self, forKey: .removable) ?? true
        behavior = try container.decodeIfPresent(Bool.self, forKey: .behavior) ?? false
        synonyms = try container.decodeIfPresent([String].self, forKey: .synonyms) ?? []
        fields = try container.decodeIfPresent([FieldInfo].self, forKey: .fields) ?? []
        live = try container.decodeIfPresent([LiveInfo].self, forKey: .live) ?? []
        events = try container.decodeIfPresent([SignalInfo].self, forKey: .events) ?? []
        actions = try container.decodeIfPresent([SignalInfo].self, forKey: .actions) ?? []
    }
}

/// A value of the running game, shown read-only during Play.
public struct LiveInfo: Decodable, Equatable, Identifiable, Sendable {
    public let key: String
    public let label: String
    public let unit: String
    public var id: String { key }
}

/// An event a behavior announces, or an action it accepts.
public struct SignalInfo: Decodable, Equatable, Identifiable, Sendable {
    public struct Parameter: Decodable, Equatable, Sendable {
        public let name: String
        public let label: String
        public let kind: String
    }

    public let id: String
    public let label: String
    public let description: String
    public let parameters: [Parameter]
}

public struct ChoiceOption: Decodable, Equatable, Hashable, Sendable {
    public let value: String
    public let label: String
}

public struct VariantOption: Decodable, Equatable, Sendable {
    public let key: String
    public let label: String
    public let `default`: JSONValue
    public let fields: [FieldInfo]
}

public struct FieldInfo: Decodable, Equatable, Identifiable, Sendable {
    public enum Kind: Equatable, Sendable {
        case number(unit: String, min: Double?)
        /// Stored in radians, edited in degrees.
        case angle
        case vector3(unit: String)
        /// Euler angles in degrees, backed by the quaternion of the transform.
        case rotationDegrees
        case color(alpha: Bool)
        case bool
        case choice([ChoiceOption])
        case mesh(primitives: [ChoiceOption])
        case variant([VariantOption])
        /// Another object of the scene, stored as its id or null.
        case object(required: Bool)
        /// A kind this version of Studio does not know: shown read-only.
        case unknown(String)
    }

    public let path: [String]
    public let label: String
    public let kind: Kind

    public var id: String { path.joined(separator: ".") }

    private enum Key: String, CodingKey {
        case path, label, kind, unit, min, alpha, options, primitives, required
    }

    public init(path: [String], label: String, kind: Kind) {
        self.path = path
        self.label = label
        self.kind = kind
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: Key.self)
        path = try container.decode([String].self, forKey: .path)
        label = try container.decode(String.self, forKey: .label)
        let name = try container.decode(String.self, forKey: .kind)
        switch name {
        case "number":
            kind = .number(
                unit: try container.decodeIfPresent(String.self, forKey: .unit) ?? "",
                min: try container.decodeIfPresent(Double.self, forKey: .min))
        case "angle": kind = .angle
        case "vector3": kind = .vector3(unit: try container.decodeIfPresent(String.self, forKey: .unit) ?? "")
        case "rotationDegrees": kind = .rotationDegrees
        case "color": kind = .color(alpha: try container.decodeIfPresent(Bool.self, forKey: .alpha) ?? false)
        case "bool": kind = .bool
        case "choice": kind = .choice(try container.decode([ChoiceOption].self, forKey: .options))
        case "mesh": kind = .mesh(primitives: try container.decode([ChoiceOption].self, forKey: .primitives))
        case "variant": kind = .variant(try container.decode([VariantOption].self, forKey: .options))
        case "object": kind = .object(required: try container.decodeIfPresent(Bool.self, forKey: .required) ?? false)
        default: kind = .unknown(name)
        }
    }
}

/// The value several objects share for a property, or the fact that they differ.
public enum SharedValue<Value: Equatable>: Equatable {
    case same(Value)
    case mixed
    /// No object has the property.
    case missing

    public init(_ values: [Value?]) {
        let present = values.compactMap { $0 }
        guard let first = present.first, present.count == values.count else {
            self = .missing
            return
        }
        self = present.allSatisfy { $0 == first } ? .same(first) : .mixed
    }

    public var value: Value? {
        if case .same(let value) = self { return value }
        return nil
    }

    public var isMixed: Bool { self == .mixed }
}
