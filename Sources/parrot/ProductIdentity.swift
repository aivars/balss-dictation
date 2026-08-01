import Foundation

/// User-facing and on-disk identity for the Balss fork.
///
/// The Swift module remains `parrot` for source compatibility with the
/// upstream project. Everything a person sees or installs uses Balss.
enum ProductIdentity {
    static let name = "Balss"
    static let command = "balss"
    static let bundleIdentifier = "com.aivars.balss"
    static let launchAgentLabel = bundleIdentifier

    static var configurationDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/balss", isDirectory: true)
    }

    static var legacyConfigurationDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/parrot", isDirectory: true)
    }

    static var applicationSupportDirectory: URL {
        let base = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Application Support", isDirectory: true)
        return base.appendingPathComponent("Balss", isDirectory: true)
    }

    static var legacyApplicationSupportDirectory: URL {
        let base = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Application Support", isDirectory: true)
        return base.appendingPathComponent("parrot", isDirectory: true)
    }
}
