import Foundation

public struct SpeechLanguage: Hashable, Identifiable, Sendable {
    public let code: String
    public let displayName: String

    public init(code: String, displayName: String) {
        self.code = code
        self.displayName = displayName
    }

    public var id: String { code }
}

public enum LanguageCatalog {
    public static let defaultCodes = ["en"]

    // Whisper's multilingual tokenizer language set.
    private static let codes = [
        "af", "am", "ar", "as", "az", "ba", "be", "bg", "bn", "bo",
        "br", "bs", "ca", "cs", "cy", "da", "de", "el", "en", "es",
        "et", "eu", "fa", "fi", "fo", "fr", "gl", "gu", "ha", "haw",
        "he", "hi", "hr", "ht", "hu", "hy", "id", "is", "it", "ja",
        "jw", "ka", "kk", "km", "kn", "ko", "la", "lb", "ln", "lo",
        "lt", "lv", "mg", "mi", "mk", "ml", "mn", "mr", "ms", "mt",
        "my", "ne", "nl", "nn", "no", "oc", "pa", "pl", "ps", "pt",
        "ro", "ru", "sa", "sd", "si", "sk", "sl", "sn", "so", "sq",
        "sr", "su", "sv", "sw", "ta", "te", "tg", "th", "tk", "tl",
        "tr", "tt", "uk", "ur", "uz", "vi", "yi", "yo", "zh",
    ]

    public static let supportedCodes = Set(codes)

    public static let all: [SpeechLanguage] = codes
        .map { code in
            let localized = Locale.current.localizedString(forLanguageCode: code)
            let name = localized?.capitalized(with: Locale.current) ?? code.uppercased()
            return SpeechLanguage(code: code, displayName: name)
        }
        .sorted {
            $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending
        }

    public static func language(for code: String) -> SpeechLanguage? {
        all.first { $0.code == code.lowercased() }
    }

    public static func parse(_ value: String) throws -> [String] {
        let requested = value
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        return try validate(requested)
    }

    public static func validate(_ codes: [String]) throws -> [String] {
        var seen = Set<String>()
        let normalized = codes
            .map { $0.lowercased() }
            .filter { seen.insert($0).inserted }

        guard !normalized.isEmpty else {
            throw LanguageSelectionError.emptySelection
        }

        let unsupported = normalized.filter { !supportedCodes.contains($0) }
        guard unsupported.isEmpty else {
            throw LanguageSelectionError.unsupportedCodes(unsupported)
        }

        return normalized
    }
}

public enum LanguageSelectionError: LocalizedError, Equatable {
    case emptySelection
    case unsupportedCodes([String])

    public var errorDescription: String? {
        switch self {
        case .emptySelection:
            return "select at least one monitored language"
        case let .unsupportedCodes(codes):
            return "unsupported language code\(codes.count == 1 ? "" : "s"): \(codes.joined(separator: ", "))"
        }
    }
}
