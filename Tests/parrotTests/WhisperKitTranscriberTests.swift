import Testing
@testable import parrot

@Test
func sanitizeRemovesNonSpeechMarkers() {
    #expect(
        WhisperKitTranscriber.sanitize(
            "Hello [MUSIC] (silence) <|nospeech|> *background noise* world"
        ) == "Hello world"
    )
}

@Test
func refinementCannotReplaceWordsWithAnEmptyTranscript() {
    #expect(
        !WhisperKitTranscriber.shouldUseRefinedText(
            "[BLANK_AUDIO] (silence)",
            over: "Hello world"
        )
    )
    #expect(
        WhisperKitTranscriber.shouldUseRefinedText(
            "Sveika, pasaule",
            over: "Hello world"
        )
    )
    #expect(
        WhisperKitTranscriber.shouldUseRefinedText(
            "[BLANK_AUDIO]",
            over: "(silence)"
        )
    )
}

@Test
func dominantLanguageTieUsesTheEarliestWindow() {
    #expect(
        WhisperKitTranscriber.dominantLanguage(
            in: ["en", "lv", "lv", "en"]
        ) == "en"
    )
    #expect(
        WhisperKitTranscriber.dominantLanguage(
            in: ["LV", "en", "en", "lv"]
        ) == "lv"
    )
}

@Test
func pinnedPassUsesOnlyGlobalAndItsOwnLanguageHints() {
    let hints = [
        CorrectionStore.globalLanguageKey: ["Global", "Shared", "  "],
        "en": [" English ", "shared"],
        "lv": ["Latvian"],
    ]

    #expect(
        WhisperKitTranscriber.activeVocabularyHints(
            hints,
            monitored: ["en", "lv"],
            passLanguage: "en"
        ) == ["Global", "Shared", "English"]
    )
}

@Test
func automaticPassUsesHintsForEveryMonitoredLanguage() {
    let hints = [
        CorrectionStore.globalLanguageKey: ["Global", "Shared"],
        "en": ["English", "shared"],
        "lv": ["Latvian"],
        "de": ["German"],
    ]

    #expect(
        WhisperKitTranscriber.activeVocabularyHints(
            hints,
            monitored: ["en", "lv"],
            passLanguage: nil
        ) == ["Global", "Shared", "English", "Latvian"]
    )
}

@Test
func vocabularyHintCountIsBounded() {
    let hints = (0..<70).map { "hint-\($0)" }
    let active = WhisperKitTranscriber.activeVocabularyHints(
        [CorrectionStore.globalLanguageKey: hints],
        monitored: ["en"],
        passLanguage: "en"
    )

    #expect(active.count == WhisperKitTranscriber.maximumVocabularyHintCount)
    #expect(active.first == "hint-0")
    #expect(active.last == "hint-63")
}

@Test
func oversizedPromptDropsLowestPriorityHints() {
    let encode: (String) -> [Int] = { $0.utf8.map(Int.init) }
    let tokens = WhisperKitTranscriber.boundedPromptTokens(
        for: ["priority", "old"],
        maximumTokenCount: 9,
        encode: encode
    )

    #expect(tokens == encode("priority."))
}

@Test
func singleOversizedPriorityHintKeepsItsPrefix() {
    let encode: (String) -> [Int] = { $0.utf8.map(Int.init) }
    let tokens = WhisperKitTranscriber.boundedPromptTokens(
        for: ["priority"],
        maximumTokenCount: 4,
        encode: encode
    )

    #expect(tokens == Array(encode("priority.").prefix(4)))
    #expect(WhisperKitTranscriber.maximumPromptTokenCount == 111)
}
