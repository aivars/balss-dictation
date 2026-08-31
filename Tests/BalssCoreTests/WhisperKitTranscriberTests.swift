import Testing
@testable import BalssCore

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
