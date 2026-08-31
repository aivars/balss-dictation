import Foundation
import Testing
@testable import BalssCommunity
@testable import BalssCore

@Test
func benchmarkMetricsIgnoreCaseAndPunctuation() {
    let metrics = BenchmarkTextMetrics.score(
        reference: "Hello, WORLD!",
        hypothesis: "hello world"
    )

    #expect(metrics.wordErrorRate == 0)
    #expect(metrics.characterErrorRate == 0)
}

@Test
func benchmarkMetricsPreserveLatvianLetters() {
    let metrics = BenchmarkTextMetrics.score(
        reference: "Māja ir zaļa.",
        hypothesis: "Masa ir zala"
    )

    #expect(metrics.wordErrors == 2)
    #expect(metrics.referenceWords == 3)
    #expect(metrics.characterErrors == 3)
}

@Test
func benchmarkMetricsCanonicalizeCombiningMarks() {
    let decomposed = "ma\u{304}ja"
    let metrics = BenchmarkTextMetrics.score(
        reference: "māja",
        hypothesis: decomposed
    )

    #expect(metrics.wordErrorRate == 0)
    #expect(metrics.characterErrorRate == 0)
}

@Test
func benchmarkMetricsCountMissingTranscript() {
    let metrics = BenchmarkTextMetrics.score(
        reference: "divi vārdi",
        hypothesis: ""
    )

    #expect(metrics.wordErrors == 2)
    #expect(metrics.wordErrorRate == 1)
    #expect(metrics.characterErrorRate == 1)
}

@Test
func benchmarkSummariesWeightByReferenceLength() {
    let short = BenchmarkTextMetrics.score(reference: "one", hypothesis: "wrong")
    let long = BenchmarkTextMetrics.score(
        reference: "one two three four",
        hypothesis: "one two three four"
    )
    let aggregate = BenchmarkTextMetrics.aggregate([short, long])

    #expect(aggregate.wordErrors == 1)
    #expect(aggregate.referenceWords == 5)
    #expect(aggregate.wordErrorRate == 0.2)
}

@Test
func benchmarkMetricsEncodeCalculatedRates() throws {
    let metrics = BenchmarkTextMetrics.score(
        reference: "one two",
        hypothesis: "one too"
    )
    let object = try #require(
        JSONSerialization.jsonObject(with: JSONEncoder().encode(metrics))
            as? [String: Any]
    )

    #expect(object["wordErrorRate"] as? Double == 0.5)
    #expect(object["characterErrorRate"] as? Double != nil)
}

@Test
func benchmarkReportDoesNotRestrictAnExistingOutputDirectory() throws {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("balss-report-permissions-\(UUID().uuidString)")
    try FileManager.default.createDirectory(
        at: directory,
        withIntermediateDirectories: true
    )
    defer { try? FileManager.default.removeItem(at: directory) }
    try FileManager.default.setAttributes(
        [.posixPermissions: 0o755],
        ofItemAtPath: directory.path
    )
    let report = BenchmarkReport(
        version: 1,
        createdAt: Date(timeIntervalSince1970: 0),
        manifestName: "permissions",
        modelID: "fixture",
        modelVariant: nil,
        languageMode: "reference-language",
        results: [],
        summaries: [:],
        languageSummaries: [:]
    )
    let output = directory.appendingPathComponent("report.json")

    try Benchmark.write(report, to: output)

    let directoryMode = try #require(
        FileManager.default.attributesOfItem(atPath: directory.path)[.posixPermissions]
            as? NSNumber
    ).intValue & 0o777
    let fileMode = try #require(
        FileManager.default.attributesOfItem(atPath: output.path)[.posixPermissions]
            as? NSNumber
    ).intValue & 0o777
    #expect(directoryMode == 0o755)
    #expect(fileMode == 0o600)
}

@Test
func benchmarkManifestRejectsDuplicateIdentifiers() throws {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("balss-benchmark-\(UUID().uuidString)")
    try FileManager.default.createDirectory(
        at: directory,
        withIntermediateDirectories: true
    )
    defer { try? FileManager.default.removeItem(at: directory) }
    let audio = directory.appendingPathComponent("fixture.wav")
    try Data().write(to: audio)
    let sample = BenchmarkSample(
        id: "same",
        audioPath: "fixture.wav",
        reference: "hello",
        language: "en",
        tags: nil,
        externalTranscripts: nil
    )
    let manifest = BenchmarkManifest(
        version: 1,
        name: nil,
        samples: [sample, sample]
    )

    #expect(throws: BenchmarkManifestError.duplicateIdentifier("same")) {
        try manifest.validated(relativeTo: directory)
    }
}

@Test
func benchmarkRoutingUsesEachManifestLanguageOnceInFirstSeenOrder() {
    let samples = ["en", "en", "lv", "en", "de"].enumerated().map { index, language in
        BenchmarkSample(
            id: "sample-\(index)",
            audioPath: "unused.wav",
            reference: "unused",
            language: language,
            tags: nil,
            externalTranscripts: nil
        )
    }
    let manifest = BenchmarkManifest(version: 1, name: nil, samples: samples)

    #expect(BenchmarkRunner.monitoredLanguages(in: manifest) == ["en", "lv", "de"])
}

@Test
func modelRegistryRecommendsMeasuredArgmaxMultilingualVariant() throws {
    let model = try #require(ModelRegistry.find("whisper-large-v3-626mb"))

    #expect(model.whisperKitID == "openai_whisper-large-v3-v20240930_626MB")
    #expect(model.isMultilingual)
    #expect(model.recommended)
    #expect(ModelRegistry.recommended()?.id == model.id)
}
