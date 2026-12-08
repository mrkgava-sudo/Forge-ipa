import Foundation
import Combine

struct ForgeProject: Identifiable, Hashable {
    let id: UUID
    var name: String
    var modifiedAt: Date
}

struct ForgeNode: Identifiable, Hashable {
    var id: String { path }
    let name: String
    let path: String
    let isDirectory: Bool
}

@MainActor
final class ForgeWorkspace: ObservableObject {
    @Published private(set) var projects: [ForgeProject] = []
    @Published var lastError: String?

    private let fileManager = FileManager.default
    private let root: URL

    init() {
        let documents = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        root = documents.appendingPathComponent("IPA-forge", isDirectory: true)
            .appendingPathComponent("Projects", isDirectory: true)
        do {
            try fileManager.createDirectory(at: root, withIntermediateDirectories: true)
            reload()
        } catch {
            lastError = error.localizedDescription
        }
    }

    func reload() {
        do {
            let folders = try fileManager.contentsOfDirectory(
                at: root, includingPropertiesForKeys: [.contentModificationDateKey, .isDirectoryKey],
                options: [.skipsHiddenFiles]
            )
            projects = folders.compactMap { folder in
                guard (try? folder.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else { return nil }
                let metadataURL = folder.appendingPathComponent(".forge-project.json")
                let metadata = (try? Data(contentsOf: metadataURL)).flatMap {
                    try? JSONDecoder().decode(ProjectMetadata.self, from: $0)
                }
                let id = metadata?.id ?? UUID(uuidString: folder.lastPathComponent) ?? UUID()
                let name = metadata?.name ?? folder.lastPathComponent
                let modified = (try? folder.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? Date()
                return ForgeProject(id: id, name: name, modifiedAt: modified)
            }.sorted { $0.modifiedAt > $1.modifiedAt }
        } catch {
            lastError = error.localizedDescription
        }
    }

    func createProject(named rawName: String) throws -> ForgeProject {
        let name = cleanName(rawName)
        guard !name.isEmpty else { throw workspaceError("Введите название проекта.") }
        let id = UUID()
        let folder = projectURL(id)
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: folder.appendingPathComponent("Sources", isDirectory: true), withIntermediateDirectories: true)
        let starter = """
        import SwiftUI

        struct ContentView: View {
            var body: some View {
                VStack {
                    Text("Hello, IPA-forge!")
                }
            }
        }
        """
        try Data(starter.utf8).write(to: folder.appendingPathComponent("Sources/ContentView.swift"), options: .atomic)
        let appSource = """
        import SwiftUI

        @main
        struct \(safeTypeName(name)): App {
            var body: some Scene {
                WindowGroup { ContentView() }
            }
        }
        """
        try Data(appSource.utf8).write(to: folder.appendingPathComponent("Sources/App.swift"), options: .atomic)
        let info = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0"><dict>
          <key>CFBundleIdentifier</key><string>com.example.\(bundlePart(name))</string>
          <key>CFBundleName</key><string>\(name)</string>
          <key>CFBundlePackageType</key><string>APPL</string>
        </dict></plist>
        """
        try Data(info.utf8).write(to: folder.appendingPathComponent("Info.plist"), options: .atomic)
        try saveMetadata(ProjectMetadata(id: id, name: name, createdAt: Date()), in: folder)
        reload()
        return ForgeProject(id: id, name: name, modifiedAt: Date())
    }

    func nodes(in project: ForgeProject) -> [ForgeNode] {
        let folder = projectURL(project.id)
        guard let enumerator = fileManager.enumerator(
            at: folder, includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }
        var result: [ForgeNode] = []
        for case let url as URL in enumerator {
            let relative = String(url.path.dropFirst(folder.path.count + 1))
            if relative == ".forge-project.json" { continue }
            let isDirectory = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            result.append(ForgeNode(name: url.lastPathComponent, path: relative, isDirectory: isDirectory))
        }
        return result.sorted {
            if $0.isDirectory != $1.isDirectory { return $0.isDirectory }
            return $0.path.localizedStandardCompare($1.path) == .orderedAscending
        }
    }

    func createItem(in project: ForgeProject, named rawName: String, parent: String = "", directory: Bool) throws -> ForgeNode {
        let name = cleanName(rawName)
        guard !name.isEmpty, !name.contains("/"), name != ".", name != ".." else {
            throw workspaceError("Недопустимое имя файла или папки.")
        }
        let relative = parent.isEmpty ? name : parent + "/" + name
        let destination = safeURL(relative, in: project)
        guard !fileManager.fileExists(atPath: destination.path) else { throw workspaceError("Файл или папка уже существует.") }
        if directory {
            try fileManager.createDirectory(at: destination, withIntermediateDirectories: true)
        } else {
            try fileManager.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data().write(to: destination, options: .atomic)
        }
        touch(project)
        return ForgeNode(name: name, path: relative, isDirectory: directory)
    }

    func read(_ node: ForgeNode, in project: ForgeProject) -> String {
        guard !node.isDirectory, let data = try? Data(contentsOf: safeURL(node.path, in: project)) else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    func write(_ text: String, to node: ForgeNode, in project: ForgeProject) {
        do {
            try Data(text.utf8).write(to: safeURL(node.path, in: project), options: .atomic)
            touch(project)
        } catch {
            lastError = error.localizedDescription
        }
    }

    func delete(_ node: ForgeNode, in project: ForgeProject) throws {
        try fileManager.removeItem(at: safeURL(node.path, in: project))
        touch(project)
    }

    func rename(_ node: ForgeNode, to rawName: String, in project: ForgeProject) throws {
        let name = cleanName(rawName)
        guard !name.isEmpty, !name.contains("/"), name != ".", name != ".." else { throw workspaceError("Недопустимое имя.") }
        let oldURL = safeURL(node.path, in: project)
        let newURL = oldURL.deletingLastPathComponent().appendingPathComponent(name)
        guard !fileManager.fileExists(atPath: newURL.path) else { throw workspaceError("Такое имя уже занято.") }
        try fileManager.moveItem(at: oldURL, to: newURL)
        touch(project)
    }

    func importFile(_ source: URL, into project: ForgeProject) throws {
        let access = source.startAccessingSecurityScopedResource()
        defer { if access { source.stopAccessingSecurityScopedResource() } }
        let destination = projectURL(project.id).appendingPathComponent(source.lastPathComponent)
        guard !fileManager.fileExists(atPath: destination.path) else { throw workspaceError("Файл с таким именем уже есть.") }
        try fileManager.copyItem(at: source, to: destination)
        touch(project)
    }

    func importedAppsDirectory() throws -> URL {
        let documents = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let folder = documents.appendingPathComponent("IPA-forge/ImportedApps", isDirectory: true)
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    func stageApp(_ source: URL) throws -> URL {
        let access = source.startAccessingSecurityScopedResource()
        defer { if access { source.stopAccessingSecurityScopedResource() } }
        guard source.pathExtension.lowercased() == "app" else { throw workspaceError("Нужно выбрать готовую папку .app.") }
        let infoURL = source.appendingPathComponent("Info.plist")
        guard let info = NSDictionary(contentsOf: infoURL),
              let executable = info["CFBundleExecutable"] as? String,
              !executable.isEmpty else {
            throw workspaceError("В выбранной .app не найден корректный Info.plist или CFBundleExecutable.")
        }
        let destination = try importedAppsDirectory().appendingPathComponent(source.lastPathComponent)
        if fileManager.fileExists(atPath: destination.path) { try fileManager.removeItem(at: destination) }
        try fileManager.copyItem(at: source, to: destination)
        guard fileManager.fileExists(atPath: destination.appendingPathComponent(executable).path) else {
            try? fileManager.removeItem(at: destination)
            throw workspaceError("Основной исполняемый файл приложения отсутствует.")
        }
        return destination
    }

    func packageIPA(from appURL: URL) throws -> URL {
        let infoURL = appURL.appendingPathComponent("Info.plist")
        guard let info = NSDictionary(contentsOf: infoURL),
              let executable = info["CFBundleExecutable"] as? String,
              fileManager.fileExists(atPath: appURL.appendingPathComponent(executable).path) else {
            throw workspaceError("Приложение .app повреждено или не содержит исполняемый файл.")
        }
        let documents = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let buildRoot = documents.appendingPathComponent("IPA-forge/Builds", isDirectory: true)
        try fileManager.createDirectory(at: buildRoot, withIntermediateDirectories: true)
        let payload = buildRoot.appendingPathComponent("Payload-\(UUID().uuidString)", isDirectory: true)
        try fileManager.createDirectory(at: payload, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: payload) }
        try fileManager.copyItem(at: appURL, to: payload.appendingPathComponent(appURL.lastPathComponent))
        let baseName = appURL.deletingPathExtension().lastPathComponent
        let output = buildRoot.appendingPathComponent("\(baseName)-\(Int(Date().timeIntervalSince1970)).ipa")
        try fileManager.zipItem(at: payload, to: output, shouldKeepParent: true, compressionMethod: .deflate)
        return output
    }

    private func projectURL(_ id: UUID) -> URL { root.appendingPathComponent(id.uuidString, isDirectory: true) }

    private func safeURL(_ relative: String, in project: ForgeProject) -> URL {
        let base = projectURL(project.id).standardizedFileURL
        let target = base.appendingPathComponent(relative).standardizedFileURL
        precondition(target.path.hasPrefix(base.path + "/"), "Invalid workspace path")
        return target
    }

    private func touch(_ project: ForgeProject) {
        let metadataURL = projectURL(project.id).appendingPathComponent(".forge-project.json")
        if let data = try? Data(contentsOf: metadataURL),
           let metadata = try? JSONDecoder().decode(ProjectMetadata.self, from: data) {
            try? saveMetadata(metadata, in: projectURL(project.id))
        }
        reload()
    }

    private func saveMetadata(_ metadata: ProjectMetadata, in folder: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(metadata).write(to: folder.appendingPathComponent(".forge-project.json"), options: .atomic)
    }

    private func cleanName(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func safeTypeName(_ value: String) -> String {
        let parts = value.split(whereSeparator: { !$0.isLetter && !$0.isNumber })
        let joined = parts.map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined()
        return joined.isEmpty ? "GeneratedApp" : joined
    }

    private func bundlePart(_ value: String) -> String {
        let allowed = value.lowercased().map { $0.isLetter || $0.isNumber ? $0 : "-" }
        return String(allowed).trimmingCharacters(in: CharacterSet(charactersIn: "-"))
    }

    private func workspaceError(_ message: String) -> NSError {
        NSError(domain: "IPAForgeWorkspace", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
    }
}

private struct ProjectMetadata: Codable {
    let id: UUID
    let name: String
    let createdAt: Date
}
