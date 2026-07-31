import Foundation
import Testing
@testable import parrot

@Test
func learnsPersistsAndAppliesCaseInsensitiveCorrection() async throws {
    let directory = temporaryCorrectionDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let fileURL = directory.appendingPathComponent("corrections.json")
    let store = CorrectionStore(fileURL: fileURL)

    try await store.learn(CorrectionDraft(
        heard: "whisper flow",
        replacement: "Wispr Flow",
        languageCode: "en"
    ))

    #expect(
        await store.apply(
            to: "I compared WHISPER FLOW today.",
            languageCode: "en"
        ) == "I compared Wispr Flow today."
    )

    let reloaded = CorrectionStore(fileURL: fileURL)
    #expect(
        await reloaded.apply(
            to: "whisper flow",
            languageCode: "en"
        ) == "Wispr Flow"
    )
    #expect(
        await reloaded.vocabularyHintsByLanguage()["en"] == ["Wispr Flow"]
    )
}

@Test
func correctionOnlyAppliesToItsLanguage() async throws {
    let directory = temporaryCorrectionDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let store = CorrectionStore(
        fileURL: directory.appendingPathComponent("corrections.json")
    )

    try await store.learn(CorrectionDraft(
        heard: "Riga",
        replacement: "Rīga",
        languageCode: "lv"
    ))

    #expect(await store.apply(to: "Riga", languageCode: "en") == "Riga")
    #expect(await store.apply(to: "Riga", languageCode: "lv") == "Rīga")
}

@Test
func correctionUsesWholePhraseBoundaries() async throws {
    let directory = temporaryCorrectionDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let store = CorrectionStore(
        fileURL: directory.appendingPathComponent("corrections.json")
    )

    try await store.learn(CorrectionDraft(
        heard: "parrot",
        replacement: "Parrot",
        languageCode: nil
    ))

    #expect(
        await store.apply(
            to: "parrot and parrotfish",
            languageCode: "en"
        ) == "Parrot and parrotfish"
    )
}

@Test
func longerCorrectionDoesNotCascadeIntoShorterCorrection() async throws {
    let directory = temporaryCorrectionDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let store = CorrectionStore(
        fileURL: directory.appendingPathComponent("corrections.json")
    )

    try await store.learn(CorrectionDraft(
        heard: "flow",
        replacement: "plūsma",
        languageCode: "en"
    ))
    try await store.learn(CorrectionDraft(
        heard: "wispr flow",
        replacement: "Wispr Flow",
        languageCode: "en"
    ))

    #expect(
        await store.apply(
            to: "wispr flow",
            languageCode: "en"
        ) == "Wispr Flow"
    )
}

@Test
func relearningPhraseUpdatesExistingCorrection() async throws {
    let directory = temporaryCorrectionDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let store = CorrectionStore(
        fileURL: directory.appendingPathComponent("corrections.json")
    )

    let first = try await store.learn(CorrectionDraft(
        heard: "rigga",
        replacement: "Riga",
        languageCode: "lv"
    ))
    let updated = try await store.learn(CorrectionDraft(
        heard: "RIGGA",
        replacement: "Rīga",
        languageCode: "lv"
    ))

    #expect(first.id == updated.id)
    #expect(await store.vocabularyHintsByLanguage()["lv"] == ["Rīga"])
}

@Test
func rejectsEmptyCorrection() async throws {
    let directory = temporaryCorrectionDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let store = CorrectionStore(
        fileURL: directory.appendingPathComponent("corrections.json")
    )

    await #expect(throws: CorrectionStoreError.emptyReplacement) {
        try await store.learn(CorrectionDraft(
            heard: "wrong",
            replacement: " ",
            languageCode: "en"
        ))
    }
}

@Test
func modelCacheUsesApplicationSupport() {
    let cache = WhisperKitTranscriber.modelCacheDirectory
    #expect(cache.lastPathComponent == "parrot")
    #expect(cache.deletingLastPathComponent().lastPathComponent == "Application Support")
}

@Test
func malformedCorrectionsFileDoesNotPreventStartupOrLoseData() async throws {
    let directory = temporaryCorrectionDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    try FileManager.default.createDirectory(
        at: directory,
        withIntermediateDirectories: true
    )
    let fileURL = directory.appendingPathComponent("corrections.json")
    let malformedData = Data("{not valid json".utf8)
    try malformedData.write(to: fileURL)

    let store = CorrectionStore(fileURL: fileURL)

    #expect(store.startupWarning != nil)
    #expect(await store.apply(to: "parrot", languageCode: "en") == "parrot")
    await #expect(throws: CorrectionStoreError.unavailable(fileURL.path)) {
        try await store.learn(CorrectionDraft(
            heard: "parrot",
            replacement: "Parrot",
            languageCode: "en"
        ))
    }
    #expect(try Data(contentsOf: fileURL) == malformedData)
}

private func temporaryCorrectionDirectory() -> URL {
    FileManager.default.temporaryDirectory
        .appendingPathComponent("parrot-correction-tests-\(UUID().uuidString)")
}
