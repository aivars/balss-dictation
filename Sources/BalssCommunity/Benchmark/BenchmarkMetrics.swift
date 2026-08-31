import BalssCore
import Foundation

struct BenchmarkTextMetrics: Codable, Equatable, Sendable {
    let wordErrors: Int
    let referenceWords: Int
    let wordErrorRate: Double
    let characterErrors: Int
    let referenceCharacters: Int
    let characterErrorRate: Double

    init(
        wordErrors: Int,
        referenceWords: Int,
        characterErrors: Int,
        referenceCharacters: Int
    ) {
        self.wordErrors = wordErrors
        self.referenceWords = referenceWords
        self.wordErrorRate = Self.rate(
            errors: wordErrors,
            referenceCount: referenceWords
        )
        self.characterErrors = characterErrors
        self.referenceCharacters = referenceCharacters
        self.characterErrorRate = Self.rate(
            errors: characterErrors,
            referenceCount: referenceCharacters
        )
    }

    static func score(reference: String, hypothesis: String) -> Self {
        let referenceWords = BenchmarkTextNormalizer.words(in: reference)
        let hypothesisWords = BenchmarkTextNormalizer.words(in: hypothesis)
        let referenceCharacters = BenchmarkTextNormalizer.characters(in: reference)
        let hypothesisCharacters = BenchmarkTextNormalizer.characters(in: hypothesis)

        return Self(
            wordErrors: editDistance(referenceWords, hypothesisWords),
            referenceWords: referenceWords.count,
            characterErrors: editDistance(referenceCharacters, hypothesisCharacters),
            referenceCharacters: referenceCharacters.count
        )
    }

    static func aggregate(_ metrics: [Self]) -> Self {
        Self(
            wordErrors: metrics.reduce(0) { $0 + $1.wordErrors },
            referenceWords: metrics.reduce(0) { $0 + $1.referenceWords },
            characterErrors: metrics.reduce(0) { $0 + $1.characterErrors },
            referenceCharacters: metrics.reduce(0) { $0 + $1.referenceCharacters }
        )
    }

    private static func rate(errors: Int, referenceCount: Int) -> Double {
        if referenceCount == 0 {
            return errors == 0 ? 0 : 1
        }
        return Double(errors) / Double(referenceCount)
    }
}

enum BenchmarkTextNormalizer {
    /// WER and CER should measure recognition, not capitalization or dictated
    /// punctuation style. Latvian letters and other Unicode alphabetic marks
    /// remain significant.
    static func words(in text: String) -> [String] {
        normalizedFields(in: text)
    }

    /// CER deliberately excludes whitespace and punctuation. Word boundaries
    /// are already measured by WER, while this view is useful for inflected and
    /// lower-resource languages where one word error may contain one bad letter.
    static func characters(in text: String) -> [Character] {
        Array(normalizedFields(in: text).joined())
    }

    private static func normalizedFields(in text: String) -> [String] {
        let canonical = text
            .precomposedStringWithCanonicalMapping
            .lowercased()
        let accepted = CharacterSet.letters
            .union(.decimalDigits)
            .union(.nonBaseCharacters)

        var fields: [String] = []
        var current = ""
        for scalar in canonical.unicodeScalars {
            if accepted.contains(scalar) {
                current.unicodeScalars.append(scalar)
            } else if !current.isEmpty {
                fields.append(current)
                current = ""
            }
        }
        if !current.isEmpty {
            fields.append(current)
        }
        return fields
    }
}

private func editDistance<Element: Equatable>(
    _ source: [Element],
    _ target: [Element]
) -> Int {
    guard !source.isEmpty else { return target.count }
    guard !target.isEmpty else { return source.count }

    var previous = Array(0 ... target.count)
    for (sourceIndex, sourceElement) in source.enumerated() {
        var current = [sourceIndex + 1]
        current.reserveCapacity(target.count + 1)
        for (targetIndex, targetElement) in target.enumerated() {
            let substitution = previous[targetIndex]
                + (sourceElement == targetElement ? 0 : 1)
            let insertion = current[targetIndex] + 1
            let deletion = previous[targetIndex + 1] + 1
            current.append(min(substitution, insertion, deletion))
        }
        previous = current
    }
    return previous[target.count]
}
