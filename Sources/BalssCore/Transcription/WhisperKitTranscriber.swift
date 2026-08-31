import Foundation
import WhisperKit

public actor WhisperKitTranscriber: Transcriber {
    public let modelID: String
    private let model: TranscriptionModel
    private var pipeline: WhisperKit?
    private var monitoredLanguages: [String]
    private var lastUsedLanguage: String?

    public init(
        model: TranscriptionModel,
        monitoredLanguages: [String] = LanguageCatalog.defaultCodes,
        lastUsedLanguage: String? = nil
    ) {
        self.modelID = model.id
        self.model = model
        self.monitoredLanguages = monitoredLanguages
        self.lastUsedLanguage = lastUsedLanguage
    }

    /// WhisperKit's default cache lives under `~/Documents`, which a
    /// background app cannot access without an unnecessary Files and Folders
    /// permission. Application Support is the appropriate home for model data.
    public static var modelCacheDirectory: URL {
        ProductIdentity.applicationSupportDirectory
    }

    public static let requiredModelEntries = [
        "config.json",
        "MelSpectrogram.mlmodelc",
        "AudioEncoder.mlmodelc",
        "TextDecoder.mlmodelc",
    ]

    /// Loads the model into memory; downloads first if not already on disk.
    /// Call once at startup so the first hotkey press isn't blocked on model
    /// download/load.
    public func warmUp() async throws {
        if pipeline != nil { return }
        guard let whisperKitID = model.whisperKitID else {
            throw TranscriberError.missingEngineID
        }
        let cache = Self.modelCacheDirectory
        try FileManager.default.createDirectory(
            at: cache,
            withIntermediateDirectories: true
        )

        if let localFolder = Self.existingModelDirectory(for: whisperKitID) {
            do {
                pipeline = try await Self.loadPipeline(
                    variant: whisperKitID,
                    folder: localFolder,
                    downloadBase: cache
                )
            } catch {
                FileHandle.standardError.write(Data(
                    "\(model.id) did not load from disk (\(type(of: error))); re-checking the download...\n".utf8
                ))
                pipeline = try await Self.downloadAndLoad(
                    variant: whisperKitID,
                    downloadBase: cache
                )
            }
        } else {
            pipeline = try await Self.downloadAndLoad(
                variant: whisperKitID,
                downloadBase: cache
            )
        }
        FileHandle.standardError.write(Data("✓ \(model.id) ready\n".utf8))
    }

    /// A warm cache should not require a network round-trip just to compare
    /// etags. If a local model proves incomplete at load time, `warmUp` falls
    /// back to WhisperKit's downloader once to repair it.
    public static func existingModelDirectory(
        for variant: String,
        fileManager: FileManager = .default,
        preferredCache: URL = modelCacheDirectory,
        legacyCache: URL = ProductIdentity.legacyApplicationSupportDirectory
    ) -> URL? {
        let candidates = [
            modelDirectory(for: variant, in: preferredCache),
            modelDirectory(for: variant, in: legacyCache),
        ]
        return candidates.first { isCompleteModel(at: $0, fileManager: fileManager) }
    }

    public static func modelDirectory(for variant: String, in cache: URL) -> URL {
        cache
            .appendingPathComponent("models/argmaxinc/whisperkit-coreml", isDirectory: true)
            .appendingPathComponent(variant, isDirectory: true)
    }

    public static func isCompleteModel(
        at directory: URL,
        fileManager: FileManager = .default
    ) -> Bool {
        requiredModelEntries.allSatisfy {
            fileManager.fileExists(atPath: directory.appendingPathComponent($0).path)
        }
    }

    private static func downloadAndLoad(
        variant: String,
        downloadBase: URL
    ) async throws -> WhisperKit {
        FileHandle.standardError.write(Data("downloading \(variant) if needed...\n".utf8))
        let folder = try await WhisperKit.download(
            variant: variant,
            downloadBase: downloadBase
        )
        return try await loadPipeline(
            variant: variant,
            folder: folder,
            downloadBase: downloadBase
        )
    }

    private static func loadPipeline(
        variant: String,
        folder: URL,
        downloadBase: URL
    ) async throws -> WhisperKit {
        FileHandle.standardError.write(Data("loading \(variant)...\n".utf8))
        let watchdog = Task.detached {
            try? await Task.sleep(nanoseconds: 20_000_000_000)
            guard !Task.isCancelled else { return }
            FileHandle.standardError.write(Data(
                "still preparing \(variant) for the Neural Engine. macOS may compile a model once per system version; large models can take a few minutes. Do not quit.\n".utf8
            ))
        }
        defer { watchdog.cancel() }

        let config = WhisperKitConfig(
            model: variant,
            downloadBase: downloadBase,
            modelFolder: folder.path,
            verbose: false,
            prewarm: false,
            load: true,
            download: false
        )
        return try await WhisperKit(config)
    }

    public func updateMonitoredLanguages(_ languages: [String]) throws {
        let languages = try LanguageCatalog.validate(languages)
        monitoredLanguages = languages
        if let lastUsedLanguage, !languages.contains(lastUsedLanguage) {
            self.lastUsedLanguage = nil
        }
    }

    public func transcribe(_ audio: [Float]) async throws -> Transcript {
        if pipeline == nil { try await warmUp() }
        guard let pipeline else { throw TranscriberError.notLoaded }

        let monitored = monitoredLanguages
        let previous = lastUsedLanguage.flatMap { monitored.contains($0) ? $0 : nil }

        let chosen: PassResult
        let decision: String

        if monitored.count == 1, let language = monitored.first {
            chosen = try await transcribePass(
                audio,
                pipeline: pipeline,
                language: language,
                detectLanguage: false
            )
            decision = "fixed"
        } else {
            (chosen, decision) = try await transcribeMonitored(
                audio,
                pipeline: pipeline,
                monitored: monitored,
                previous: previous
            )
        }

        let text = Self.sanitize(chosen.text)
        let resolvedLanguage = text.isEmpty ? nil : chosen.language
        if let language = resolvedLanguage, monitored.contains(language) {
            lastUsedLanguage = language
        }

        if let language = chosen.language {
            FileHandle.standardError.write(Data("  language: \(language) · \(decision)\n".utf8))
        }
        return Transcript(text: text, languageCode: resolvedLanguage)
    }

    private func transcribePass(
        _ audio: [Float],
        pipeline: WhisperKit,
        language: String?,
        detectLanguage: Bool
    ) async throws -> PassResult {
        let options = DecodingOptions(
            language: language,
            detectLanguage: detectLanguage
        )
        let results = try await pipeline.transcribe(
            audioArray: audio,
            decodeOptions: options
        )
        let raw = results.map(\.text).joined(separator: " ")
        let resolvedLanguage = language ?? Self.dominantLanguage(in: results)
        return PassResult(
            text: raw,
            language: resolvedLanguage,
            confidence: Self.confidenceScore(results)
        )
    }

    /// Detect the most likely monitored language with Whisper's inexpensive
    /// language-token pass, then decode the utterance only once in that
    /// language. The previous implementation fully decoded both monitored
    /// languages, doubling the common path even when a user stayed in the
    /// same language for dozens of dictations.
    private func transcribeMonitored(
        _ audio: [Float],
        pipeline: WhisperKit,
        monitored: [String],
        previous: String?
    ) async throws -> (PassResult, String) {
        do {
            // WhisperKit 0.18 exposes the sample-array overload with this
            // misspelled API name. Keep the typo isolated here so upgrading
            // the dependency is straightforward later.
            let detection = try await pipeline.detectLangauge(audioArray: audio)
            let detected = detection.language.lowercased()
            let probabilities = Dictionary(
                uniqueKeysWithValues: detection.langProbs.map {
                    ($0.key.lowercased(), $0.value)
                }
            )
            guard let selected = LanguagePolicy.selectMonitoredLanguage(
                probabilities: probabilities,
                detected: detected,
                lastUsed: previous,
                monitored: monitored
            ) else {
                throw TranscriberError.noMonitoredLanguages
            }

            let transcript = try await transcribePass(
                audio,
                pipeline: pipeline,
                language: selected,
                detectLanguage: false
            )
            let decision = selected == detected
                ? "fast detected"
                : "fast monitored \(selected) over \(detected)"
            return (transcript, decision)
        } catch {
            FileHandle.standardError.write(Data(
                "  fast language routing failed (\(type(of: error))); using full decoder fallback\n"
                    .utf8
            ))
            let automatic = try await transcribePass(
                audio,
                pipeline: pipeline,
                language: nil,
                detectLanguage: true
            )
            return await refine(
                audio,
                pipeline: pipeline,
                automatic: automatic,
                monitored: monitored,
                previous: previous
            )
        }
    }

    /// Hardening adapted from Karniej/ara-parrot (MIT): a language refinement
    /// may improve the selected language, but it must never lose a transcript
    /// that the automatic pass already produced.
    private func refine(
        _ audio: [Float],
        pipeline: WhisperKit,
        automatic: PassResult,
        monitored: [String],
        previous: String?
    ) async -> (PassResult, String) {
        do {
            if !monitored.contains(automatic.language ?? "") {
                // WhisperKit's standalone `detectLangauge` currently reports
                // only its top language, not a useful distribution. Calling
                // it would repeat mel/encoder work without helping rank the
                // monitored set, so degrade directly to session context.
                guard let monitoredLanguage = previous ?? monitored.first else {
                    return (automatic, "detected")
                }
                let candidate = try await transcribePass(
                    audio,
                    pipeline: pipeline,
                    language: monitoredLanguage,
                    detectLanguage: false
                )
                return refinedResult(
                    automatic,
                    candidate: candidate,
                    decision: automatic.language.map {
                        "monitored fallback over \($0)"
                    } ?? "monitored fallback"
                )
            }

            guard let alternativeLanguage = LanguagePolicy.comparisonLanguage(
                detected: automatic.language,
                lastUsed: previous,
                monitored: monitored
            ) else {
                return (automatic, "detected")
            }

            let alternative = try await transcribePass(
                audio,
                pipeline: pipeline,
                language: alternativeLanguage,
                detectLanguage: false
            )
            let chosenLanguage = LanguagePolicy.chooseLanguage(
                detected: automatic.language,
                detectedScore: automatic.confidence,
                alternative: alternativeLanguage,
                alternativeScore: alternative.confidence,
                lastUsed: previous,
                monitored: monitored
            )
            guard chosenLanguage != automatic.language else {
                return (automatic, "kept over \(alternativeLanguage)")
            }
            return refinedResult(
                automatic,
                candidate: alternative,
                decision: automatic.language.map {
                    "preferred over \($0)"
                } ?? "monitored fallback"
            )
        } catch {
            FileHandle.standardError.write(Data(
                "  language refinement failed (\(type(of: error))); keeping the automatic pass\n"
                    .utf8
            ))
            return (automatic, "detected")
        }
    }

    private func refinedResult(
        _ automatic: PassResult,
        candidate: PassResult,
        decision: String
    ) -> (PassResult, String) {
        Self.shouldUseRefinedText(candidate.text, over: automatic.text)
            ? (candidate, decision)
            : (automatic, "detected — refinement transcribed nothing")
    }

    public static func shouldUseRefinedText(_ candidate: String, over automatic: String) -> Bool {
        !sanitize(candidate).isEmpty || sanitize(automatic).isEmpty
    }

    private static func dominantLanguage(in results: [TranscriptionResult]) -> String? {
        let languages = results
            .map { $0.language.lowercased() }
            .filter { !$0.isEmpty }
        return dominantLanguage(in: languages)
    }

    /// Ties go to the earliest reported window. Dictionary iteration order is
    /// not stable enough to decide identical audio differently across runs.
    public static func dominantLanguage(in languages: [String]) -> String? {
        let languages = languages.map { $0.lowercased() }.filter { !$0.isEmpty }
        var counts: [String: Int] = [:]
        for language in languages {
            counts[language, default: 0] += 1
        }

        var best: String?
        var bestCount = 0
        for language in languages where counts[language, default: 0] > bestCount {
            best = language
            bestCount = counts[language, default: 0]
        }
        return best
    }

    private static func confidenceScore(_ results: [TranscriptionResult]) -> Float {
        let segments = results.flatMap(\.segments)
        guard !segments.isEmpty else { return -.infinity }

        var weightedScore: Float = 0
        var totalWeight: Float = 0
        for segment in segments {
            let weight = max(segment.duration, 0.1)
            weightedScore += segment.avgLogprob * weight
            totalWeight += weight
        }
        return totalWeight > 0 ? weightedScore / totalWeight : -.infinity
    }

    /// Strip Whisper's non-speech bracket tokens ([BLANK_AUDIO], [MUSIC],
    /// (silence), <|nospeech|>, etc.) and collapse whitespace. When the model
    /// hears silence it emits these literally; we don't want to paste them.
    public static func sanitize(_ text: String) -> String {
        let patterns = [
            #"\[[^\]]*\]"#,        // [BLANK_AUDIO], [MUSIC], [Applause]
            #"\([^)]*\)"#,          // (silence), (music playing)
            #"<\|[^|]*\|>"#,        // <|nospeech|>, <|endoftext|>
            #"\*[^*]*\*"#,          // *background noise*
        ]
        var out = text
        for p in patterns {
            out = out.replacingOccurrences(of: p, with: " ", options: .regularExpression)
        }
        out = out.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        return out.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private struct PassResult {
        let text: String
        let language: String?
        let confidence: Float
    }
}

public enum TranscriberError: Error {
    case missingEngineID
    case notLoaded
    case noMonitoredLanguages
}
