import Foundation
import Testing
@testable import BalssCore

@Test
func roundTripPersistsMonitoredAndLastUsedLanguages() throws {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("parrot-language-tests-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: directory) }

    let store = LanguagePreferencesStore(
        fileURL: directory.appendingPathComponent("languages.json")
    )
    let expected = LanguagePreferences(
        monitoredCodes: ["lv", "en", "de"],
        lastUsedCode: "lv"
    )

    try store.save(expected)

    #expect(try store.load() == expected)
}

@Test
func removedLastLanguageIsClearedDuringValidation() throws {
    let preferences = LanguagePreferences(
        monitoredCodes: ["en"],
        lastUsedCode: "lv"
    )

    #expect(
        try preferences.validated()
            == LanguagePreferences(monitoredCodes: ["en"], lastUsedCode: nil)
    )
}
