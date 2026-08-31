import Foundation

/// Formats dictation completion without retaining spoken text by default.
public enum TranscriptLog {
    public static func completed(
        seconds: TimeInterval,
        text: String,
        echoTranscript: Bool
    ) -> String {
        if echoTranscript {
            return String(format: "→ %.2fs · %@", seconds, text)
        }
        return String(format: "→ %.2fs · %d chars", seconds, text.count)
    }
}
