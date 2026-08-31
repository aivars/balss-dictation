import BalssCore
import Foundation

/// Copies small user-owned settings from the former Parrot paths on first
/// launch. The originals are deliberately retained as a reversible backup.
enum LegacyMigration {
    static let configurationFiles = ["languages.json", "corrections.json"]

    @discardableResult
    static func copyUserConfigurationIfNeeded() throws -> [URL] {
        try copyConfigurationIfNeeded(
            from: ProductIdentity.legacyConfigurationDirectory,
            to: ProductIdentity.configurationDirectory
        )
    }

    @discardableResult
    static func copyConfigurationIfNeeded(
        from legacyDirectory: URL,
        to destinationDirectory: URL,
        fileManager: FileManager = .default
    ) throws -> [URL] {
        var copied: [URL] = []

        for filename in configurationFiles {
            let source = legacyDirectory.appendingPathComponent(filename)
            let destination = destinationDirectory.appendingPathComponent(filename)
            guard fileManager.fileExists(atPath: source.path),
                  !fileManager.fileExists(atPath: destination.path)
            else { continue }

            let attributes = try fileManager.attributesOfItem(atPath: source.path)
            guard attributes[.type] as? FileAttributeType == .typeRegular else {
                continue
            }

            try PrivateStorage.preparePrivateDirectory(destinationDirectory)
            try fileManager.copyItem(at: source, to: destination)
            try PrivateStorage.secureExistingFile(destination)
            copied.append(destination)
        }

        return copied
    }
}
