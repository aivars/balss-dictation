import Testing
@testable import parrot

@Test func silentAudioIsRejectedBeforeTranscription() {
    let signal = measureAudioSignal(Array(repeating: 0, count: 16_000))

    #expect(signal.rms == 0)
    #expect(signal.peak == 0)
    #expect(!signal.hasUsableInput)
}

@Test func extremelyFaintAudioIsRejectedBeforeTranscription() {
    let signal = measureAudioSignal([0.0001, -0.0001, 0.0002, -0.0002])

    #expect(!signal.hasUsableInput)
}

@Test func normalVoiceLevelIsAcceptedForTranscription() {
    let signal = measureAudioSignal([0.01, -0.02, 0.015, -0.01])

    #expect(signal.hasUsableInput)
}

@Test func recordingLevelMakesQuietSpeechVisible() {
    #expect(normalizedRecordingLevel(0) == 0)
    #expect(normalizedRecordingLevel(0.003) > 0.15)
    #expect(normalizedRecordingLevel(0.01) > 0.4)
    #expect(normalizedRecordingLevel(1) == 1)
}
