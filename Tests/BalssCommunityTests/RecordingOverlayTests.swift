import Testing
@testable import BalssCommunity

@Test
func recordingLevelMakesQuietSpeechVisible() {
    #expect(normalizedRecordingLevel(0) == 0)
    #expect(normalizedRecordingLevel(0.003) > 0.15)
    #expect(normalizedRecordingLevel(0.01) > 0.4)
    #expect(normalizedRecordingLevel(1) == 1)
}
