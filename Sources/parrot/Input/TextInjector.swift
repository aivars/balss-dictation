import CoreGraphics
import Foundation

/// Posts a string of text at the current cursor location by synthesizing
/// keyboard events with `CGEventKeyboardSetUnicodeString`. Works in nearly
/// every text field on macOS; some Electron apps and secure password fields
/// can drop characters (platform constraint).
enum TextInjector {
    /// Approximate Unicode payload limit of a synthesized keyboard event.
    static let chunkLimit = 20

    /// Give the receiving app one run-loop turn between events. Without a
    /// pause, long text can arrive with chunks reordered in busy applications.
    static let pacing: TimeInterval = 0.003

    /// Inject the given text at the current cursor location.
    static func inject(_ text: String) {
        guard !text.isEmpty else { return }

        deliver(
            text,
            post: { chunk in
                var chunk = chunk
                postChunk(&chunk)
            },
            pause: { Thread.sleep(forTimeInterval: pacing) }
        )
    }

    /// Splits at extended-grapheme boundaries so emoji and accented letters
    /// never become two invalid partial keyboard events.
    static func chunks(_ text: String) -> [[UniChar]] {
        var result: [[UniChar]] = []
        var current: [UniChar] = []

        for character in text {
            let units = Array(String(character).utf16)
            if !current.isEmpty, current.count + units.count > chunkLimit {
                result.append(current)
                current = []
            }
            current.append(contentsOf: units)
        }
        if !current.isEmpty {
            result.append(current)
        }
        return result
    }

    /// Separates sequencing from CGEvent posting so ordering and pacing remain
    /// deterministic and testable without typing into the active application.
    static func deliver(
        _ text: String,
        post: ([UniChar]) -> Void,
        pause: () -> Void
    ) {
        let chunks = chunks(text)
        for (index, chunk) in chunks.enumerated() {
            post(chunk)
            if index < chunks.count - 1 {
                pause()
            }
        }
    }

    private static func postChunk(_ chunk: inout [UniChar]) {
        let length = chunk.count
        guard length > 0 else { return }

        let down = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: true)
        down?.keyboardSetUnicodeString(stringLength: length, unicodeString: &chunk)
        down?.post(tap: .cgSessionEventTap)

        let up = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: false)
        up?.keyboardSetUnicodeString(stringLength: length, unicodeString: &chunk)
        up?.post(tap: .cgSessionEventTap)
    }
}
