import Foundation

/// `project.json`, as far as Studio needs it. The engine validates the rest.
public struct ProjectManifest: Codable, Equatable, Sendable {
    public var schemaVersion: Int
    public var name: String
    public var mainScene: String

    public static let fileName = "project.json"

    public static func read(from folder: URL) throws -> ProjectManifest {
        let url = folder.appendingPathComponent(fileName)
        guard let data = try? Data(contentsOf: url) else {
            throw ProjectError.notAProject(folder)
        }
        do {
            return try JSONDecoder().decode(ProjectManifest.self, from: data)
        } catch {
            throw ProjectError.unreadableManifest(folder, String(describing: error))
        }
    }
}

public enum ProjectError: LocalizedError, Equatable {
    case notAProject(URL)
    case unreadableManifest(URL, String)
    case invalidName(String)
    case alreadyExists(URL)
    case parentMissing(URL)
    case templateMissing(String)

    public var errorDescription: String? {
        switch self {
        case .notAProject(let folder):
            "“\(folder.lastPathComponent)” is not a D2O project: it has no project.json. Choose the folder that contains project.json."
        case .unreadableManifest(let folder, let detail):
            "The project.json of “\(folder.lastPathComponent)” cannot be read. \(detail)"
        case .invalidName(let reason):
            reason
        case .alreadyExists(let folder):
            "“\(folder.lastPathComponent)” already exists in that folder. Choose another name or another location; nothing was overwritten."
        case .parentMissing(let folder):
            "The folder “\(folder.path)” does not exist."
        case .templateMissing(let id):
            "The template “\(id)” is missing from this copy of D2O Studio."
        }
    }
}

/// A project template shipped inside the application.
public struct ProjectTemplate: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let summary: String
    public let url: URL
}

public struct TemplateLibrary: Sendable {
    public let templates: [ProjectTemplate]

    /// Titles of the templates Studio knows how to describe. A folder that is
    /// not listed here is still offered, under its own name.
    private static let known: [String: (String, String)] = [
        "empty-3d": ("Empty 3D", "A camera, a sun and a ground.")
    ]

    /// Lists the folders of `directory` that contain a project.json.
    public init(directory: URL?) {
        guard let directory,
            let entries = try? FileManager.default.contentsOfDirectory(
                at: directory, includingPropertiesForKeys: nil)
        else {
            templates = []
            return
        }
        templates =
            entries
            .filter { FileManager.default.fileExists(atPath: $0.appendingPathComponent(ProjectManifest.fileName).path) }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            .map { url in
                let id = url.lastPathComponent
                let (title, summary) = Self.known[id] ?? (id, "")
                return ProjectTemplate(id: id, title: title, summary: summary, url: url)
            }
    }
}

public enum ProjectCreator {
    /// Checks a project name: it becomes a folder name.
    public static func validate(name: String) throws -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { throw ProjectError.invalidName("Give the project a name.") }
        if trimmed.contains("/") || trimmed.contains(":") {
            throw ProjectError.invalidName("A project name cannot contain “/” or “:”.")
        }
        if trimmed.hasPrefix(".") { throw ProjectError.invalidName("A project name cannot start with a dot.") }
        if trimmed.utf8.count > 200 { throw ProjectError.invalidName("This name is too long.") }
        return trimmed
    }

    /// Copies a template to `parent/name` and names the project. Never
    /// overwrites: fails if the destination exists. The copy is made next to
    /// the destination and renamed at the end, so that an interrupted
    /// creation leaves no half-written project under the final name.
    public static func create(name: String, in parent: URL, from template: ProjectTemplate) throws -> URL {
        let name = try validate(name: name)
        let files = FileManager.default
        var isDirectory: ObjCBool = false
        guard files.fileExists(atPath: parent.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            throw ProjectError.parentMissing(parent)
        }
        let destination = parent.appendingPathComponent(name, isDirectory: true)
        if files.fileExists(atPath: destination.path) { throw ProjectError.alreadyExists(destination) }
        guard files.fileExists(atPath: template.url.path) else { throw ProjectError.templateMissing(template.id) }

        let staging = parent.appendingPathComponent(".\(name).creating-\(UUID().uuidString)", isDirectory: true)
        do {
            try files.copyItem(at: template.url, to: staging)
            var manifest = try ProjectManifest.read(from: staging)
            manifest.name = name
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            try encoder.encode(manifest).write(
                to: staging.appendingPathComponent(ProjectManifest.fileName), options: .atomic)
            try files.moveItem(at: staging, to: destination)
        } catch {
            try? files.removeItem(at: staging)
            if files.fileExists(atPath: destination.path), (error as NSError).code == NSFileWriteFileExistsError {
                throw ProjectError.alreadyExists(destination)
            }
            throw error
        }
        return destination
    }
}

/// One line of the recent projects list.
public struct RecentProject: Codable, Equatable, Identifiable, Sendable {
    public var path: String
    public var name: String
    public var lastOpened: Date

    public var id: String { path }
    public var url: URL { URL(fileURLWithPath: path, isDirectory: true) }

    /// False when the folder is gone or its disk is not mounted. The entry is
    /// kept: the disk may come back.
    public var isAvailable: Bool {
        FileManager.default.fileExists(atPath: url.appendingPathComponent(ProjectManifest.fileName).path)
    }
}

/// Recent projects, stored in the user defaults of the application.
public struct RecentProjectsStore {
    public static let limit = 12
    private static let key = "recentProjects"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    /// Most recent first. Unreadable data gives an empty list, never an error.
    public func load() -> [RecentProject] {
        guard let data = defaults.data(forKey: Self.key),
            let list = try? JSONDecoder().decode([RecentProject].self, from: data)
        else { return [] }
        return list
    }

    @discardableResult
    public func noteOpened(_ folder: URL, name: String, at date: Date = Date()) -> [RecentProject] {
        let path = folder.standardizedFileURL.path
        var list = load().filter { $0.path != path }
        list.insert(RecentProject(path: path, name: name, lastOpened: date), at: 0)
        return save(Array(list.prefix(Self.limit)))
    }

    @discardableResult
    public func remove(path: String) -> [RecentProject] {
        save(load().filter { $0.path != path })
    }

    @discardableResult
    public func clear() -> [RecentProject] {
        save([])
    }

    private func save(_ list: [RecentProject]) -> [RecentProject] {
        if let data = try? JSONEncoder().encode(list) { defaults.set(data, forKey: Self.key) }
        return list
    }
}
