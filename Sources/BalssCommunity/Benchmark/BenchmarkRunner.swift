import BalssCore
import Foundation
import WhisperKit

enum BenchmarkLanguageMode: String, Sendable {
    case referenceLanguage = "reference-language"
    case monitoredLanguages = "monitored-languages"
}

struct BenchmarkTranscriptScore: Codable, Equatable, Sendable {
    let transcript: String
    let metrics: BenchmarkTextMetrics
}

struct BenchmarkSampleResult: Codable, Equatable, Sendable {
    let id: String
    let audioPath: String
    let reference: String
    let language: String
    let tags: [String]
    let audioSeconds: Double?
    let transcriptionSeconds: Double?
    let realTimeFactor: Double?
    let detectedLanguage: String?
    let local: BenchmarkTranscriptScore?
    let external: [String: BenchmarkTranscriptScore]
    let error: String?
}

struct BenchmarkSystemSummary: Codable, Equatable, Sendable {
    let samples: Int
    let metrics: BenchmarkTextMetrics
}

struct BenchmarkReport: Codable, Equatable, Sendable {
    let version: Int
    let createdAt: Date
    let manifestName: String?
    let modelID: String
    let modelVariant: String?
    let languageMode: String
    let results: [BenchmarkSampleResult]
    let summaries: [String: BenchmarkSystemSummary]
    let languageSummaries: [String: [String: BenchmarkSystemSummary]]
}

struct BenchmarkRunner {
    let model: TranscriptionModel

    func run(
        manifest: BenchmarkManifest,
        manifestURL: URL,
        languageMode: BenchmarkLanguageMode = .referenceLanguage
    ) async throws -> BenchmarkReport {
        let transcriber = WhisperKitTranscriber(model: model)
        try await transcriber.warmUp()

        if languageMode == .monitoredLanguages {
            try await transcriber.updateMonitoredLanguages(
                Self.monitoredLanguages(in: manifest)
            )
        }

        var results: [BenchmarkSampleResult] = []
        for sample in manifest.samples {
            let external = Self.externalScores(for: sample)
            do {
                if languageMode == .referenceLanguage {
                    // Fix the reference language for raw ASR measurement so
                    // recognition and language-routing errors remain separate.
                    try await transcriber.updateMonitoredLanguages([
                        sample.language.lowercased(),
                    ])
                }
                let audioURL = sample.resolvedAudioURL(
                    relativeTo: manifestURL.deletingLastPathComponent()
                )
                let audio = try AudioProcessor.loadAudioAsFloatArray(
                    fromPath: audioURL.path
                )
                let audioSeconds = Double(audio.count) / AudioCapture.targetSampleRate
                let started = Date()
                let transcript = try await transcriber.transcribe(audio)
                let transcriptionSeconds = Date().timeIntervalSince(started)
                let score = BenchmarkTranscriptScore(
                    transcript: transcript.text,
                    metrics: .score(
                        reference: sample.reference,
                        hypothesis: transcript.text
                    )
                )
                results.append(BenchmarkSampleResult(
                    id: sample.id,
                    audioPath: sample.audioPath,
                    reference: sample.reference,
                    language: sample.language.lowercased(),
                    tags: sample.tags ?? [],
                    audioSeconds: audioSeconds,
                    transcriptionSeconds: transcriptionSeconds,
                    realTimeFactor: audioSeconds > 0
                        ? transcriptionSeconds / audioSeconds
                        : nil,
                    detectedLanguage: transcript.languageCode,
                    local: score,
                    external: external,
                    error: nil
                ))
            } catch {
                results.append(BenchmarkSampleResult(
                    id: sample.id,
                    audioPath: sample.audioPath,
                    reference: sample.reference,
                    language: sample.language.lowercased(),
                    tags: sample.tags ?? [],
                    audioSeconds: nil,
                    transcriptionSeconds: nil,
                    realTimeFactor: nil,
                    detectedLanguage: nil,
                    local: nil,
                    external: external,
                    error: String(describing: error)
                ))
            }
        }

        return BenchmarkReport(
            version: 1,
            createdAt: Date(),
            manifestName: manifest.name,
            modelID: model.id,
            modelVariant: model.whisperKitID,
            languageMode: languageMode.rawValue,
            results: results,
            summaries: Self.summaries(results: results, modelID: model.id),
            languageSummaries: Dictionary(grouping: results, by: \.language)
                .mapValues { Self.summaries(results: $0, modelID: model.id) }
        )
    }

    static func monitoredLanguages(in manifest: BenchmarkManifest) -> [String] {
        var seen = Set<String>()
        return manifest.samples.compactMap { sample in
            let language = sample.language.lowercased()
            return seen.insert(language).inserted ? language : nil
        }
    }

    static func summaries(
        results: [BenchmarkSampleResult],
        modelID: String
    ) -> [String: BenchmarkSystemSummary] {
        var metrics: [String: [BenchmarkTextMetrics]] = [:]
        for result in results {
            if let local = result.local {
                metrics[modelID, default: []].append(local.metrics)
            }
            for (name, score) in result.external {
                metrics[name, default: []].append(score.metrics)
            }
        }
        return metrics.mapValues {
            BenchmarkSystemSummary(
                samples: $0.count,
                metrics: .aggregate($0)
            )
        }
    }

    private static func externalScores(
        for sample: BenchmarkSample
    ) -> [String: BenchmarkTranscriptScore] {
        (sample.externalTranscripts ?? [:]).mapValues { transcript in
            BenchmarkTranscriptScore(
                transcript: transcript,
                metrics: .score(
                    reference: sample.reference,
                    hypothesis: transcript
                )
            )
        }
    }
}
