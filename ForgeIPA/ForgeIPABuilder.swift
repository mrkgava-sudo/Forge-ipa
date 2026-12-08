import Foundation
import ZIPFoundation

extension ForgeWorkspace {
    nonisolated static func packageIPAFile(from appURL: URL) throws -> URL {
        let manager = FileManager.default
        let infoURL = appURL.appendingPathComponent("Info.plist")
        guard let info = NSDictionary(contentsOf: infoURL),
              let executable = info["CFBundleExecutable"] as? String,
              manager.fileExists(atPath: appURL.appendingPathComponent(executable).path) else {
            throw NSError(domain: "IPAForgeBuilder", code: 2, userInfo: [
                NSLocalizedDescriptionKey: "В .app отсутствует корректный Info.plist или исполняемый файл."
            ])
        }

        let documents = manager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let buildRoot = documents.appendingPathComponent("IPA-forge/Builds", isDirectory: true)
        try manager.createDirectory(at: buildRoot, withIntermediateDirectories: true)

        let workDirectory = buildRoot.appendingPathComponent("Work-\(UUID().uuidString)", isDirectory: true)
        let payload = workDirectory.appendingPathComponent("Payload", isDirectory: true)
        try manager.createDirectory(at: payload, withIntermediateDirectories: true)
        defer { try? manager.removeItem(at: workDirectory) }

        let stagedApp = payload.appendingPathComponent(appURL.lastPathComponent)
        try manager.copyItem(at: appURL, to: stagedApp)

        let baseName = appURL.deletingPathExtension().lastPathComponent
        let output = buildRoot.appendingPathComponent("\(baseName)-\(Int(Date().timeIntervalSince1970)).ipa")
        try manager.zipItem(at: payload, to: output, shouldKeepParent: true, compressionMethod: .deflate)
        return output
    }
}
