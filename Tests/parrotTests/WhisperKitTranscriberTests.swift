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
