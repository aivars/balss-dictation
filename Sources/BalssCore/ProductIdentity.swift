import Foundation

/// Shared user-facing and on-disk identity for every Balss distribution.
public enum ProductIdentity {
    public static let name = "Balss"
    public static let command = "balss"
    public static let bundleIdentifier = "com.aivars.balss"
    public static let launchAgentLabel = bundleIdentifier

    public static var configurationDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/balss", isDirectory: true)
    }

    public static var legacyConfigurationDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/parrot", isDirectory: true)
    }

    public static var applicationSupportDirectory: URL {
        let base = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Application Support", isDirectory: true)
        return base.appendingPathComponent("Balss", isDirectory: true)
    }

    public static var legacyApplicationSupportDirectory: URL {
        let base = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Application Support", isDirectory: true)
        return base.appendingPathComponent("parrot", isDirectory: true)
    }
}
