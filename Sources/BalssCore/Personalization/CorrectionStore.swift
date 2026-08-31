import Foundation

public struct CorrectionDraft: Sendable {
    public let heard: String
    public let replacement: String
    public let languageCode: String?

    public init(heard: String, replacement: String, languageCode: String?) {
        self.heard = heard
        self.replacement = replacement
        self.languageCode = languageCode
    }
}

public struct VocabularyDraft: Sendable {
    public let term: String
    public let languageCode: String?

    public init(term: String, languageCode: String?) {
        self.term = term
        self.languageCode = languageCode
    }
}

public struct VocabularyTerm: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let languageCode: String?
    public let term: String
    public let updatedAt: Date

    public init(
        id: UUID = UUID(),
        languageCode: String?,
        term: String,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.languageCode = languageCode
        self.term = term
        self.updatedAt = updatedAt
    }
}

public struct SpeechCorrection: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let languageCode: String?
    public let heard: String
    public let replacement: String
    public let updatedAt: Date

    public init(
        id: UUID = UUID(),
        languageCode: String?,
        heard: String,
        replacement: String,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.languageCode = languageCode
        self.heard = heard
        self.replacement = replacement
        self.updatedAt = updatedAt
    }
}

public enum CorrectionStoreError: LocalizedError, Equatable {
    case emptyHeardText
    case emptyReplacement
    case emptyVocabularyTerm
    case unchanged
    case textTooLong
    case unsupportedLanguage(String)
    case unavailable(String)

    public var errorDescription: String? {
        switch self {
        case .emptyHeardText:
            return "enter the word or phrase Balss misheard"
        case .emptyReplacement:
            return "enter the replacement Balss should use"
        case .emptyVocabularyTerm:
            return "enter a vocabulary word or phrase"
        case .unchanged:
            return "the misheard and replacement text are the same"
        case .textTooLong:
            return "corrections must be 200 characters or fewer"
        case let .unsupportedLanguage(code):
            return "unsupported correction language: \(code)"
        case let .unavailable(path):
            return "corrections are unavailable until \(path) is repaired or removed and Balss is restarted"
        }
    }
}

public actor CorrectionStore {
    public static let globalLanguageKey = "*"
    public static let maximumTextLength = 200

    public let fileURL: URL
    public nonisolated let startupWarning: String?
    private var corrections: [SpeechCorrection]
    private var vocabulary: [VocabularyTerm]

    public init(fileURL: URL = CorrectionStore.defaultURL) {
        self.fileURL = fileURL
        if FileManager.default.fileExists(atPath: fileURL.path) {
            do {
                let data = try Data(contentsOf: fileURL)
                let decoder = JSONDecoder()
                decoder.dateDecodingStrategy = .iso8601
                let file = try decoder.decode(CorrectionFile.self, from: data)
                guard file.version == 1 else {
                    throw CorrectionFileError.unsupportedVersion(file.version)
                }
                corrections = file.corrections
                vocabulary = file.vocabulary
                startupWarning = nil
            } catch {
                corrections = []
                vocabulary = []
                startupWarning = """
                couldn't load corrections from \(fileURL.path): \(error). \
                The file was left unchanged; dictation will continue without personal corrections.
                """
            }
        } else {
            corrections = []
            vocabulary = []
            do {
                try Self.persist(corrections, vocabulary: vocabulary, to: fileURL)
                startupWarning = nil
            } catch {
                startupWarning = """
                couldn't create corrections at \(fileURL.path): \(error). \
                Dictation will continue without personal corrections.
                """
            }
        }
    }

    @discardableResult
    public func learn(_ draft: CorrectionDraft) throws -> SpeechCorrection {
        guard startupWarning == nil else {
            throw CorrectionStoreError.unavailable(fileURL.path)
        }

        let heard = draft.heard.trimmingCharacters(in: .whitespacesAndNewlines)
        let replacement = draft.replacement.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !heard.isEmpty else { throw CorrectionStoreError.emptyHeardText }
        guard !replacement.isEmpty else { throw CorrectionStoreError.emptyReplacement }
        guard heard.count <= Self.maximumTextLength,
              replacement.count <= Self.maximumTextLength
        else {
            throw CorrectionStoreError.textTooLong
        }
        guard heard != replacement else {
            throw CorrectionStoreError.unchanged
        }

        let languageCode = try Self.validateLanguage(draft.languageCode)
        var updatedCorrections = corrections
        let correction: SpeechCorrection
        if let index = updatedCorrections.firstIndex(where: {
            $0.languageCode == languageCode
                && $0.heard.compare(heard, options: [.caseInsensitive]) == .orderedSame
        }) {
            correction = SpeechCorrection(
                id: updatedCorrections[index].id,
                languageCode: languageCode,
                heard: heard,
                replacement: replacement
            )
            updatedCorrections[index] = correction
        } else {
            correction = SpeechCorrection(
                languageCode: languageCode,
                heard: heard,
                replacement: replacement
            )
            updatedCorrections.append(correction)
        }

        try Self.persist(updatedCorrections, vocabulary: vocabulary, to: fileURL)
        corrections = updatedCorrections
        return correction
    }

    @discardableResult
    public func addVocabulary(_ draft: VocabularyDraft) throws -> VocabularyTerm {
        guard startupWarning == nil else {
            throw CorrectionStoreError.unavailable(fileURL.path)
        }

        let term = draft.term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { throw CorrectionStoreError.emptyVocabularyTerm }
        guard term.count <= Self.maximumTextLength else {
            throw CorrectionStoreError.textTooLong
        }

        let languageCode = try Self.validateLanguage(draft.languageCode)
        var updatedVocabulary = vocabulary
        let learned: VocabularyTerm
        if let index = updatedVocabulary.firstIndex(where: {
            $0.languageCode == languageCode
                && $0.term.compare(term, options: [.caseInsensitive]) == .orderedSame
        }) {
            learned = VocabularyTerm(
                id: updatedVocabulary[index].id,
                languageCode: languageCode,
                term: term
            )
            updatedVocabulary[index] = learned
        } else {
            learned = VocabularyTerm(languageCode: languageCode, term: term)
            updatedVocabulary.append(learned)
        }

        try Self.persist(corrections, vocabulary: updatedVocabulary, to: fileURL)
        vocabulary = updatedVocabulary
        return learned
    }

    public func apply(to text: String, languageCode: String?) -> String {
        let applicable = corrections
            .filter {
                $0.languageCode == nil
                    || $0.languageCode == languageCode?.lowercased()
            }
            .sorted {
                if $0.heard.count == $1.heard.count {
                    return $0.updatedAt > $1.updatedAt
                }
                return $0.heard.count > $1.heard.count
            }

        var output = text
        var placeholders: [(token: String, replacement: String)] = []
        for (index, correction) in applicable.enumerated() {
            let token = String(repeating: "\u{F0000}", count: index + 1) + "\u{F0001}"
            let replaced = Self.replaceWholePhrase(
                correction.heard,
                with: token,
                in: output
            )
            output = replaced.text
            if replaced.didReplace {
                placeholders.append((token, correction.replacement))
            }
        }

        for placeholder in placeholders {
            output = output.replacingOccurrences(
                of: placeholder.token,
                with: placeholder.replacement
            )
        }
        return output
    }

    public func vocabularyHintsByLanguage(
        limitPerLanguage: Int = 50
    ) -> [String: [String]] {
        var result: [String: [String]] = [:]
        var seen: [String: Set<String>] = [:]

        let hints: [(languageCode: String?, text: String, updatedAt: Date)] =
            corrections.map { ($0.languageCode, $0.replacement, $0.updatedAt) }
                + vocabulary.map { ($0.languageCode, $0.term, $0.updatedAt) }

        for hint in hints.sorted(by: { $0.updatedAt > $1.updatedAt }) {
            let key = hint.languageCode ?? Self.globalLanguageKey
            let normalized = hint.text.lowercased()
            guard seen[key, default: []].insert(normalized).inserted else { continue }
            guard result[key, default: []].count < limitPerLanguage else { continue }
            result[key, default: []].append(hint.text)
        }
        return result
    }

    private static func validateLanguage(_ code: String?) throws -> String? {
        guard let code else { return nil }
        let normalized = code.lowercased()
        guard LanguageCatalog.supportedCodes.contains(normalized) else {
            throw CorrectionStoreError.unsupportedLanguage(code)
        }
        return normalized
    }

    private static func replaceWholePhrase(
        _ heard: String,
        with replacement: String,
        in text: String
    ) -> (text: String, didReplace: Bool) {
        var ranges: [Range<String.Index>] = []
        var searchStart = text.startIndex

        while searchStart < text.endIndex,
              let range = text.range(
                  of: heard,
                  options: [.caseInsensitive],
                  range: searchStart..<text.endIndex
              )
        {
            if hasWordBoundaries(range, in: text) {
                ranges.append(range)
            }
            searchStart = range.upperBound
        }

        guard !ranges.isEmpty else { return (text, false) }
        var output = text
        for range in ranges.reversed() {
            output.replaceSubrange(range, with: replacement)
        }
        return (output, true)
    }

    private static func hasWordBoundaries(
        _ range: Range<String.Index>,
        in text: String
    ) -> Bool {
        if range.lowerBound > text.startIndex {
            let before = text[text.index(before: range.lowerBound)]
            if isWordCharacter(before) { return false }
        }
        if range.upperBound < text.endIndex,
           isWordCharacter(text[range.upperBound])
        {
            return false
        }
        return true
    }

    private static func isWordCharacter(_ character: Character) -> Bool {
        let wordCharacters = CharacterSet.alphanumerics
            .union(.nonBaseCharacters)
            .union(CharacterSet(charactersIn: "_"))
        return character.unicodeScalars.contains { wordCharacters.contains($0) }
    }

    private static func persist(
        _ corrections: [SpeechCorrection],
        vocabulary: [VocabularyTerm],
        to fileURL: URL
    ) throws {
        try PrivateStorage.preparePrivateDirectory(fileURL.deletingLastPathComponent())
        let file = CorrectionFile(
            version: 1,
            corrections: corrections,
            vocabulary: vocabulary
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(file).write(to: fileURL, options: .atomic)
        try PrivateStorage.secureExistingFile(fileURL)
    }

    public static var defaultURL: URL {
        ProductIdentity.configurationDirectory
            .appendingPathComponent("corrections.json")
    }

    private struct CorrectionFile: Codable {
        let version: Int
        let corrections: [SpeechCorrection]
        let vocabulary: [VocabularyTerm]

        init(
            version: Int,
            corrections: [SpeechCorrection],
            vocabulary: [VocabularyTerm]
        ) {
            self.version = version
            self.corrections = corrections
            self.vocabulary = vocabulary
        }

        private enum CodingKeys: String, CodingKey {
            case version
            case corrections
            case vocabulary
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            version = try container.decode(Int.self, forKey: .version)
            corrections = try container.decode([SpeechCorrection].self, forKey: .corrections)
            vocabulary = try container.decodeIfPresent(
                [VocabularyTerm].self,
                forKey: .vocabulary
            ) ?? []
        }
    }

    private enum CorrectionFileError: LocalizedError {
        case unsupportedVersion(Int)

        var errorDescription: String? {
            switch self {
            case let .unsupportedVersion(version):
                return "unsupported corrections file version \(version)"
            }
        }
    }
}
