import BalssCore
import Foundation

struct BenchmarkManifest: Codable, Equatable, Sendable {
    static let currentVersion = 1

    let version: Int
    let name: String?
    let samples: [BenchmarkSample]

    func validated(relativeTo manifestDirectory: URL) throws -> Self {
        guard version == Self.currentVersion else {
            throw BenchmarkManifestError.unsupportedVersion(version)
        }
        guard !samples.isEmpty else {
            throw BenchmarkManifestError.noSamples
        }

        var identifiers = Set<String>()
        for sample in samples {
            guard !sample.id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw BenchmarkManifestError.emptyIdentifier
            }
            guard identifiers.insert(sample.id).inserted else {
                throw BenchmarkManifestError.duplicateIdentifier(sample.id)
            }
            guard !sample.reference.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw BenchmarkManifestError.emptyReference(sample.id)
            }
            guard LanguageCatalog.supportedCodes.contains(sample.language.lowercased()) else {
                throw BenchmarkManifestError.unsupportedLanguage(sample.id, sample.language)
            }
            let audioURL = sample.resolvedAudioURL(relativeTo: manifestDirectory)
            guard FileManager.default.fileExists(atPath: audioURL.path) else {
                throw BenchmarkManifestError.missingAudio(sample.id, audioURL.path)
            }
        }
        return self
    }

    static func load(from url: URL) throws -> Self {
        let data = try Data(contentsOf: url)
        let decoded = try JSONDecoder().decode(Self.self, from: data)
        return try decoded.validated(
            relativeTo: url.deletingLastPathComponent()
        )
    }
}

struct BenchmarkSample: Codable, Equatable, Sendable {
    let id: String
    let audioPath: String
    let reference: String
    let language: String
    let tags: [String]?
    /// Optional transcripts produced from the same audio through tools Balss
    /// cannot invoke directly, such as Wispr Flow or Apple Dictation.
    let externalTranscripts: [String: String]?

    func resolvedAudioURL(relativeTo directory: URL) -> URL {
        let expanded = NSString(string: audioPath).expandingTildeInPath
        if expanded.hasPrefix("/") {
            return URL(fileURLWithPath: expanded).standardizedFileURL
        }
        return directory
            .appendingPathComponent(expanded)
            .standardizedFileURL
    }
}

enum BenchmarkManifestError: LocalizedError, Equatable {
    case unsupportedVersion(Int)
    case noSamples
    case emptyIdentifier
    case duplicateIdentifier(String)
    case emptyReference(String)
    case unsupportedLanguage(String, String)
    case missingAudio(String, String)

    var errorDescription: String? {
        switch self {
        case let .unsupportedVersion(version):
            return "unsupported benchmark manifest version \(version)"
        case .noSamples:
            return "benchmark manifest contains no samples"
        case .emptyIdentifier:
            return "every benchmark sample needs a non-empty id"
        case let .duplicateIdentifier(id):
            return "benchmark sample id is duplicated: \(id)"
        case let .emptyReference(id):
            return "benchmark sample \(id) has an empty reference transcript"
        case let .unsupportedLanguage(id, language):
            return "benchmark sample \(id) uses unsupported language \(language)"
        case let .missingAudio(id, path):
            return "benchmark sample \(id) audio does not exist: \(path)"
        }
    }
}
