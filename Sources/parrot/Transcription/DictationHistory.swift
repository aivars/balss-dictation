import Foundation

struct DictationHistoryEntry: Equatable, Identifiable {
    let id: UUID
    let text: String
    let languageCode: String?
    let createdAt: Date

    var characterCount: Int { text.count }

    func menuPreview(maxCharacters: Int = 72) -> String {
        guard maxCharacters > 0 else { return "" }

        let singleLine = text
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
        guard singleLine.count > maxCharacters else { return singleLine }
        guard maxCharacters > 1 else { return "…" }

        let prefix = singleLine.prefix(maxCharacters - 1)
        return prefix.trimmingCharacters(in: .whitespacesAndNewlines) + "…"
    }
}

/// A deliberately in-memory, bounded recovery buffer. Entries are never
/// written to disk and disappear when Balss quits.
struct DictationHistory {
    static let capacity = 10

    private(set) var entries: [DictationHistoryEntry] = []

    @discardableResult
    mutating func add(
        text: String,
        languageCode: String?,
        createdAt: Date = Date(),
        id: UUID = UUID()
    ) -> DictationHistoryEntry? {
        guard !text.isEmpty else { return nil }
        let entry = DictationHistoryEntry(
            id: id,
            text: text,
            languageCode: languageCode,
            createdAt: createdAt
        )
        entries.insert(entry, at: 0)
        if entries.count > Self.capacity {
            entries.removeLast(entries.count - Self.capacity)
        }
        return entry
    }

    mutating func removeAll() {
        entries.removeAll(keepingCapacity: true)
    }
}
