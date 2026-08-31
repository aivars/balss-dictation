import AVFoundation
import Foundation
import Testing
import WhisperKit
@testable import BalssCore

/// Opt-in real-model coverage for decoder vocabulary prompts.
///
/// This regression harness is adapted from Paweł Karniej's benchmark on
/// `Karniej/ara-parrot` PR #1 (MIT). It stays inert during the normal suite
/// because it loads the roughly 1.6 GB multilingual model and performs real
/// decoder passes.
///
/// Run it after downloading the recommended model:
///
/// ```sh
/// BALSS_VOCAB_BENCH=1 swift test -c release --filter VocabularyPromptIntegration
/// ```
///
/// Results measured on 2026-08-06 with `whisper-large-v3-turbo`:
///
/// | dependency | baseline | one-term prompt |
/// |---|---|---|
/// | WhisperKit 0.18.0 | spoken transcript | empty transcript |
/// | Argmax OSS 1.0.0 | spoken transcript | empty transcript |
///
/// The prompt is encoded exactly like Argmax's own CLI: a leading space and
/// no special tokens. Keep production prompt wiring disabled until a future
/// dependency passes both safety checks here.
@Suite("VocabularyPromptIntegration", .serialized)
struct VocabularyPromptIntegrationTests {
    private static let canonical = "TestFlight"
    private static let utterance = "I pushed the build to TestFlight this morning."

    @Test("a decoder prompt preserves speech and does not leak into silence")
    func promptSafety() async throws {
        guard ProcessInfo.processInfo.environment["BALSS_VOCAB_BENCH"] == "1" else {
            return
        }

        let model = try #require(ModelRegistry.find("whisper-large-v3-turbo"))
        let variant = try #require(model.whisperKitID)
        let folder = try #require(WhisperKitTranscriber.existingModelDirectory(for: variant))
        let pipeline = try await WhisperKit(WhisperKitConfig(
            model: variant,
            downloadBase: WhisperKitTranscriber.modelCacheDirectory,
            modelFolder: folder.path,
            verbose: false,
            prewarm: false,
            load: true,
            download: false
        ))

        let audio = try Self.synthesise(Self.utterance, voice: "Samantha")
        let tokenizer = try #require(pipeline.tokenizer)
        let prompt = tokenizer
            .encode(text: " \(Self.canonical)")
            .filter { $0 < tokenizer.specialTokens.specialTokenBegin }

        let baseline = try await Self.transcribe(pipeline, audio: audio, prompt: nil)
        let hinted = try await Self.transcribe(pipeline, audio: audio, prompt: prompt)
        let silence = try await Self.transcribe(
            pipeline,
            audio: [Float](repeating: 0, count: 16_000),
            prompt: prompt
        )

        print("baseline: \(baseline)")
        print("hinted:   \(hinted)")
        print("silence:  \(silence)")

        #expect(!baseline.isEmpty, "the unprompted model must transcribe the fixture")
        #expect(!hinted.isEmpty, "a decoder prompt erased the spoken transcript")
        #expect(
            hinted.localizedCaseInsensitiveContains(Self.canonical),
            "the decoder prompt did not preserve the canonical spelling"
        )
        #expect(
            !silence.localizedCaseInsensitiveContains(Self.canonical),
            "the decoder emitted a vocabulary term that was never spoken"
        )
    }

    private static func transcribe(
        _ pipeline: WhisperKit,
        audio: [Float],
        prompt: [Int]?
    ) async throws -> String {
        let results: [TranscriptionResult] = try await pipeline.transcribe(
            audioArray: audio,
            decodeOptions: DecodingOptions(
                language: "en",
                detectLanguage: false,
                promptTokens: prompt
            )
        )
        return WhisperKitTranscriber.sanitize(
            results.map(\.text).joined(separator: " ")
        )
    }

    /// `say` creates a small, reproducible 16 kHz mono float fixture without
    /// committing generated audio to the repository.
    private static func synthesise(_ text: String, voice: String) throws -> [Float] {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("balss-vocabulary-\(UUID().uuidString).wav")
        defer { try? FileManager.default.removeItem(at: url) }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/say")
        process.arguments = [
            "-v", voice,
            "--data-format=LEF32@16000",
            "--file-format=WAVE",
            "-o", url.path,
            text,
        ]
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw VocabularyPromptBenchmarkError.synthesisFailed(process.terminationStatus)
        }

        let file = try AVAudioFile(forReading: url)
        let frames = AVAudioFrameCount(file.length)
        guard let buffer = AVAudioPCMBuffer(
            pcmFormat: file.processingFormat,
            frameCapacity: frames
        ) else {
            throw VocabularyPromptBenchmarkError.cannotAllocateAudioBuffer
        }
        try file.read(into: buffer)
        guard let channel = buffer.floatChannelData?[0] else {
            throw VocabularyPromptBenchmarkError.missingAudioChannel
        }
        return Array(UnsafeBufferPointer(
            start: channel,
            count: Int(buffer.frameLength)
        ))
    }
}

private enum VocabularyPromptBenchmarkError: Error {
    case synthesisFailed(Int32)
    case cannotAllocateAudioBuffer
    case missingAudioChannel
}
