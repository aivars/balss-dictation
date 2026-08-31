import Testing
@testable import BalssCore

@Test
func parsesAndDeduplicatesLanguageCodes() throws {
    #expect(
        try LanguageCatalog.parse("EN, lv, en, DE") == ["en", "lv", "de"]
    )
}

@Test
func rejectsUnknownLanguageCodes() {
    #expect(throws: LanguageSelectionError.unsupportedCodes(["not-a-language"])) {
        try LanguageCatalog.parse("en,not-a-language")
    }
}

@Test
func catalogIncludesEnglishLatvianAndWhisperLanguageSet() {
    #expect(LanguageCatalog.supportedCodes.contains("en"))
    #expect(LanguageCatalog.supportedCodes.contains("lv"))
    #expect(LanguageCatalog.supportedCodes.count == 99)
}

@Test
func freshInstallFallsBackToEnglishOnly() {
    #expect(LanguageCatalog.defaultCodes == ["en"])
    #expect(LanguagePreferences.default.monitoredCodes == ["en"])
}
