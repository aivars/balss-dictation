import Foundation

struct LanguagePreferences: Codable, Equatable, Sendable {
    var monitoredCodes: [String]
    var lastUsedCode: String?

    static let `default` = LanguagePreferences(
        monitoredCodes: LanguageCatalog.defaultCodes,
        lastUsedCode: nil
    )

    func validated() throws -> LanguagePreferences {
        let monitored = try LanguageCatalog.validate(monitoredCodes)
        let lastUsed = lastUsedCode
            .map { $0.lowercased() }
            .flatMap { monitored.contains($0) ? $0 : nil }
        return LanguagePreferences(monitoredCodes: monitored, lastUsedCode: lastUsed)
    }
}

final class LanguagePreferencesStore {
    let fileURL: URL

    init(fileURL: URL = LanguagePreferencesStore.defaultURL) {
        self.fileURL = fileURL
    }

    func load() throws -> LanguagePreferences {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return .default
        }

        let data = try Data(contentsOf: fileURL)
        return try JSONDecoder().decode(LanguagePreferences.self, from: data).validated()
    }

    func save(_ preferences: LanguagePreferences) throws {
        let preferences = try preferences.validated()
        try PrivateStorage.preparePrivateDirectory(fileURL.deletingLastPathComponent())
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(preferences).write(to: fileURL, options: .atomic)
        try PrivateStorage.secureExistingFile(fileURL)
    }

    static var defaultURL: URL {
        ProductIdentity.configurationDirectory
            .appendingPathComponent("languages.json")
    }
}
