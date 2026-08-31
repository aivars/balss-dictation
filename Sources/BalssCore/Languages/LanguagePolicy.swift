import Foundation

public enum LanguagePolicy {
    /// A modest log-probability prior for the language used by the previous
    /// dictation. The newly detected language still wins when it is clearly
    /// more confident.
    public static let lastLanguageBias: Float = 0.12

    public static func comparisonLanguage(
        detected: String?,
        lastUsed: String?,
        monitored: [String]
    ) -> String? {
        guard let detected,
              monitored.contains(detected)
        else { return nil }

        if let lastUsed,
           monitored.contains(lastUsed),
           detected != lastUsed
        {
            return lastUsed
        }

        // With exactly two monitored languages there is one unambiguous
        // alternative. Compare it even when automatic detection agrees with
        // session history: that agreement may itself be a sticky
        // misclassification (for example Latvian speech decoded as English
        // after an English sentence).
        guard monitored.count == 2 else { return nil }
        return monitored.first { $0 != detected }
    }

    public static func selectMonitoredLanguage(
        probabilities: [String: Float],
        detected: String?,
        lastUsed: String?,
        monitored: [String],
        bias: Float = lastLanguageBias
    ) -> String? {
        guard let first = monitored.first else { return nil }

        var selection = first
        var selectionScore = score(
            for: first,
            probabilities: probabilities,
            lastUsed: lastUsed,
            bias: bias
        )

        for language in monitored.dropFirst() {
            let candidateScore = score(
                for: language,
                probabilities: probabilities,
                lastUsed: lastUsed,
                bias: bias
            )
            if candidateScore > selectionScore {
                selection = language
                selectionScore = candidateScore
            }
        }

        if selectionScore.isFinite {
            return selection
        }
        if let detected, monitored.contains(detected) {
            return detected
        }
        if let lastUsed, monitored.contains(lastUsed) {
            return lastUsed
        }
        return first
    }

    public static func chooseLanguage(
        detected: String?,
        detectedScore: Float,
        alternative: String,
        alternativeScore: Float,
        lastUsed: String?,
        monitored: [String],
        bias: Float = lastLanguageBias
    ) -> String {
        guard let detected, monitored.contains(detected) else {
            return alternative
        }
        guard monitored.contains(alternative) else {
            return detected
        }

        let adjustedDetectedScore = detectedScore
            + (detected == lastUsed ? bias : 0)
        let adjustedAlternativeScore = alternativeScore
            + (alternative == lastUsed ? bias : 0)
        return adjustedAlternativeScore > adjustedDetectedScore
            ? alternative
            : detected
    }

    private static func score(
        for language: String,
        probabilities: [String: Float],
        lastUsed: String?,
        bias: Float
    ) -> Float {
        guard let probability = probabilities[language] else {
            return -.infinity
        }
        return probability + (language == lastUsed ? bias : 0)
    }
}
