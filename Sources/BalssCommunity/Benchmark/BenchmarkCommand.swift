import ArgumentParser
import BalssCore
import Foundation

struct Benchmark: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Measure local transcription quality from an audio manifest."
    )

    @Argument(help: "Path to a version 1 benchmark manifest JSON file.")
    var manifest: String

    @Option(name: .long, help: "Registered local model id to evaluate.")
    var model: String?

    @Option(
        name: .long,
        help: "JSON report path. Defaults to a private, git-ignored benchmark directory."
    )
    var output: String?

    @Flag(
        name: .long,
        help: "Exercise the app's monitored-language routing instead of forcing each sample's reference language."
    )
    var productionRouting = false

    func run() throws {
        let manifestURL = Self.absoluteURL(manifest)
        let loaded: BenchmarkManifest
        do {
            loaded = try BenchmarkManifest.load(from: manifestURL)
        } catch {
            throw ValidationError(error.localizedDescription)
        }

        let chosenModel: TranscriptionModel
        if let model {
            guard let registered = ModelRegistry.find(model) else {
                throw ValidationError(
                    "unknown model \(model); run `balss models list` to see options"
                )
            }
            chosenModel = registered
        } else if let recommended = ModelRegistry.recommended() {
            chosenModel = recommended
        } else {
            throw ValidationError("no models registered")
        }

        if !chosenModel.isMultilingual,
           loaded.samples.contains(where: { $0.language.lowercased() != "en" })
        {
            throw ValidationError(
                "model \(chosenModel.id) is English-only but the manifest includes other languages"
            )
        }

        let semaphore = DispatchSemaphore(value: 0)
        var outcome: Result<BenchmarkReport, Error>?
        Task.detached {
            do {
                outcome = .success(try await BenchmarkRunner(model: chosenModel).run(
                    manifest: loaded,
                    manifestURL: manifestURL,
                    languageMode: productionRouting
                        ? .monitoredLanguages
                        : .referenceLanguage
                ))
            } catch {
                outcome = .failure(error)
            }
            semaphore.signal()
        }
        semaphore.wait()
        let report = try outcome!.get()
        let outputURL = try Self.outputURL(output, modelID: chosenModel.id)
        try Self.write(report, to: outputURL)
        Self.printSummary(report, outputURL: outputURL)
        if report.results.contains(where: { $0.error != nil }) {
            throw ExitCode(1)
        }
    }

    static func absoluteURL(_ path: String) -> URL {
        let expanded = NSString(string: path).expandingTildeInPath
        if expanded.hasPrefix("/") {
            return URL(fileURLWithPath: expanded).standardizedFileURL
        }
        return URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent(expanded)
            .standardizedFileURL
    }

    static func outputURL(_ path: String?, modelID: String) throws -> URL {
        if let path {
            return absoluteURL(path)
        }
        let directory = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent(".balss-benchmark/reports", isDirectory: true)
        try PrivateStorage.preparePrivateDirectory(directory)
        let stamp = ISO8601DateFormatter()
            .string(from: Date())
            .replacingOccurrences(of: ":", with: "-")
        return directory.appendingPathComponent("\(stamp)-\(modelID).json")
    }

    static func write(_ report: BenchmarkReport, to url: URL) throws {
        let parent = url.deletingLastPathComponent()
        if !FileManager.default.fileExists(atPath: parent.path) {
            try FileManager.default.createDirectory(
                at: parent,
                withIntermediateDirectories: true,
                attributes: [.posixPermissions: PrivateStorage.directoryPermissions]
            )
        }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(report).write(to: url, options: .atomic)
        try PrivateStorage.secureExistingFile(url)
    }

    static func printSummary(_ report: BenchmarkReport, outputURL: URL) {
        print("benchmark: \(report.manifestName ?? "unnamed")")
        print("model:     \(report.modelID)")
        print("mode:      \(report.languageMode)")
        print("")
        for name in report.summaries.keys.sorted() {
            guard let summary = report.summaries[name] else { continue }
            let wer = String(format: "%.2f%%", summary.metrics.wordErrorRate * 100)
            let cer = String(format: "%.2f%%", summary.metrics.characterErrorRate * 100)
            print("\(name): \(summary.samples) samples · WER \(wer) · CER \(cer)")
        }
        for language in report.languageSummaries.keys.sorted() {
            guard let systems = report.languageSummaries[language] else { continue }
            for name in systems.keys.sorted() {
                guard let summary = systems[name] else { continue }
                let wer = String(format: "%.2f%%", summary.metrics.wordErrorRate * 100)
                let cer = String(format: "%.2f%%", summary.metrics.characterErrorRate * 100)
                print("  \(language) · \(name): \(summary.samples) samples · WER \(wer) · CER \(cer)")
            }
        }
        let failures = report.results.filter { $0.error != nil }
        if !failures.isEmpty {
            print("failures:  \(failures.count)")
            for failure in failures {
                print("  \(failure.id): \(failure.error ?? "unknown error")")
            }
        }
        print("report:    \(outputURL.path)")
        print("warning: the report contains transcript text; keep it private")
    }
}
