import Testing
@testable import BalssCore

@Test
func previousLanguageIsComparedWhenDetectionSwitches() {
    #expect(
        LanguagePolicy.comparisonLanguage(
            detected: "lv",
            lastUsed: "en",
            monitored: ["en", "lv"]
        ) == "en"
    )
}

@Test
func otherLanguageIsComparedWhenDetectionMatchesPreviousLanguage() {
    #expect(
        LanguagePolicy.comparisonLanguage(
            detected: "en",
            lastUsed: "en",
            monitored: ["en", "lv"]
        ) == "lv"
    )
}

@Test
func bothLanguagesAreComparedBeforeSessionHistoryExists() {
    #expect(
        LanguagePolicy.comparisonLanguage(
            detected: "lv",
            lastUsed: nil,
            monitored: ["en", "lv"]
        ) == "en"
    )
}

@Test
func matchingPreviousLanguageDoesNotPickAnArbitraryThirdLanguage() {
    #expect(
        LanguagePolicy.comparisonLanguage(
            detected: "en",
            lastUsed: "en",
            monitored: ["en", "lv", "de"]
        ) == nil
    )
}

@Test
func noComparisonIsNeededForDetectionOutsideMonitoredSet() {
    #expect(
        LanguagePolicy.comparisonLanguage(
            detected: "lt",
            lastUsed: "en",
            monitored: ["en", "lv"]
        ) == nil
    )
}

@Test
func highestProbabilityMonitoredLanguageIsSelected() {
    #expect(
        LanguagePolicy.selectMonitoredLanguage(
            probabilities: ["en": -1.1, "lv": -0.2, "lt": -0.1],
            detected: "lt",
            lastUsed: nil,
            monitored: ["en", "lv"]
        ) == "lv"
    )
}

@Test
func previousLanguageBiasAppliesToMonitoredFallback() {
    #expect(
        LanguagePolicy.selectMonitoredLanguage(
            probabilities: ["en": -0.30, "lv": -0.22],
            detected: "lt",
            lastUsed: "en",
            monitored: ["en", "lv"]
        ) == "en"
    )
}

@Test
func previousLanguageWinsCloseConfidenceComparison() {
    #expect(
        LanguagePolicy.chooseLanguage(
            detected: "lv",
            detectedScore: -0.42,
            alternative: "en",
            alternativeScore: -0.50,
            lastUsed: "en",
            monitored: ["en", "lv"]
        ) == "en"
    )
}

@Test
func clearNewLanguageDetectionOverridesPreviousLanguage() {
    #expect(
        LanguagePolicy.chooseLanguage(
            detected: "lv",
            detectedScore: -0.30,
            alternative: "en",
            alternativeScore: -0.65,
            lastUsed: "en",
            monitored: ["en", "lv"]
        ) == "lv"
    )
}

@Test
func clearlyBetterAlternativeOverridesPreviousDetectedLanguage() {
    #expect(
        LanguagePolicy.chooseLanguage(
            detected: "en",
            detectedScore: -0.80,
            alternative: "lv",
            alternativeScore: -0.30,
            lastUsed: "en",
            monitored: ["en", "lv"]
        ) == "lv"
    )
}

@Test
func previousDetectedLanguageWinsACloseComparison() {
    #expect(
        LanguagePolicy.chooseLanguage(
            detected: "en",
            detectedScore: -0.42,
            alternative: "lv",
            alternativeScore: -0.50,
            lastUsed: "en",
            monitored: ["en", "lv"]
        ) == "en"
    )
}

@Test
func detectionOutsideMonitoredSetCannotWin() {
    #expect(
        LanguagePolicy.chooseLanguage(
            detected: "lt",
            detectedScore: -0.10,
            alternative: "lv",
            alternativeScore: -0.80,
            lastUsed: "lv",
            monitored: ["en", "lv"]
        ) == "lv"
    )
}
