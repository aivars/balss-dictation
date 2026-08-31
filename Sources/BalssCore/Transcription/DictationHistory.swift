import Foundation

public struct DictationHistoryEntry: Equatable, Identifiable {
    public let id: UUID
    public let text: String
    public let languageCode: String?
    public let createdAt: Date

    public init(id: UUID, text: String, languageCode: String?, createdAt: Date) {
        self.id = id
        self.text = text
        self.languageCode = languageCode
        self.createdAt = createdAt
    }

    public var characterCount: Int { text.count }

    public func menuPreview(maxCharacters: Int = 72) -> String {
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
public struct DictationHistory {
    public static let capacity = 10

    public private(set) var entries: [DictationHistoryEntry] = []

    public init() {}

    @discardableResult
    public mutating func add(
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

    public mutating func removeAll() {
        entries.removeAll(keepingCapacity: true)
    }
}
