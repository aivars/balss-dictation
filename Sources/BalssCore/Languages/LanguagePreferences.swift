import Foundation

public struct LanguagePreferences: Codable, Equatable, Sendable {
    public var monitoredCodes: [String]
    public var lastUsedCode: String?

    public init(monitoredCodes: [String], lastUsedCode: String?) {
        self.monitoredCodes = monitoredCodes
        self.lastUsedCode = lastUsedCode
    }

    public static let `default` = LanguagePreferences(
        monitoredCodes: LanguageCatalog.defaultCodes,
        lastUsedCode: nil
    )

    public func validated() throws -> LanguagePreferences {
        let monitored = try LanguageCatalog.validate(monitoredCodes)
        let lastUsed = lastUsedCode
            .map { $0.lowercased() }
            .flatMap { monitored.contains($0) ? $0 : nil }
        return LanguagePreferences(monitoredCodes: monitored, lastUsedCode: lastUsed)
    }
}

public final class LanguagePreferencesStore {
    public let fileURL: URL

    public init(fileURL: URL = LanguagePreferencesStore.defaultURL) {
        self.fileURL = fileURL
    }

    public func load() throws -> LanguagePreferences {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return .default
        }

        let data = try Data(contentsOf: fileURL)
        return try JSONDecoder().decode(LanguagePreferences.self, from: data).validated()
    }

    public func save(_ preferences: LanguagePreferences) throws {
        let preferences = try preferences.validated()
        try PrivateStorage.preparePrivateDirectory(fileURL.deletingLastPathComponent())
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(preferences).write(to: fileURL, options: .atomic)
        try PrivateStorage.secureExistingFile(fileURL)
    }

    public static var defaultURL: URL {
        ProductIdentity.configurationDirectory
            .appendingPathComponent("languages.json")
    }
}
