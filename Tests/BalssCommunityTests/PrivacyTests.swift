import Foundation
import Testing
@testable import BalssCommunity
@testable import BalssCore

@Test
func transcriptLoggingIsPrivateByDefault() {
    let line = TranscriptLog.completed(
        seconds: 1.234,
        text: "secret dictation",
        echoTranscript: false
    )

    #expect(line.contains("1.23s"))
    #expect(line.contains("16 chars"))
    #expect(!line.contains("secret dictation"))
}

@Test
func transcriptEchoRequiresExplicitOptIn() {
    let line = TranscriptLog.completed(
        seconds: 1,
        text: "visible by request",
        echoTranscript: true
    )

    #expect(line.contains("visible by request"))
}

@Test
func privateStorageCreatesRestrictedDirectoryAndFile() throws {
    let root = FileManager.default.temporaryDirectory
        .appendingPathComponent("parrot-private-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: root) }
    let file = root.appendingPathComponent("nested/private.log")

    try PrivateStorage.preparePrivateFile(file)

    let directoryMode = try permissions(
        at: file.deletingLastPathComponent())
    let fileMode = try permissions(at: file)
    #expect(directoryMode == PrivateStorage.directoryPermissions)
    #expect(fileMode == PrivateStorage.filePermissions)
}

@Test
func debugWAVIsWrittenPrivately() throws {
    let root = FileManager.default.temporaryDirectory
        .appendingPathComponent("parrot-wav-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: root) }
    let file = root.appendingPathComponent("nested/last.wav")

    try WAVWriter.write(samples: [0, 0.5, -0.5], sampleRate: 16_000, to: file)

    #expect(try Data(contentsOf: file).starts(with: Data("RIFF".utf8)))
    #expect(try permissions(at: file) == PrivateStorage.filePermissions)
    #expect(
        try permissions(at: file.deletingLastPathComponent())
            == PrivateStorage.directoryPermissions
    )
}

@Test
func privatePathsStayInsideUserLibrary() {
    #expect(PrivateStorage.logsDirectory.path.contains("/Library/Logs/Balss"))
    #expect(PrivateStorage.cacheDirectory.path.contains("/Library/Caches/Balss"))
    #expect(PrivateStorage.standardErrorLogURL.lastPathComponent == "balss.err.log")
    #expect(PrivateStorage.debugWAVURL.lastPathComponent == "balss-last.wav")
}

@Test
func launchAgentUsesPrivateLogsWithoutSensitiveDebugFlags() {
    let output = URL(fileURLWithPath: "/private/logs/out.log")
    let error = URL(fileURLWithPath: "/private/logs/err.log")
    let plist = Install.agentPropertyList(
        binary: "/Applications/Balss.app/Contents/MacOS/balss",
        standardOutput: output,
        standardError: error
    )

    #expect(plist["StandardOutPath"] as? String == output.path)
    #expect(plist["StandardErrorPath"] as? String == error.path)
    #expect(
        plist["ProgramArguments"] as? [String]
            == ["/Applications/Balss.app/Contents/MacOS/balss", "run"]
    )
    #expect(plist["Label"] as? String == "com.aivars.balss")
    #expect(plist["KeepAlive"] == nil)
}

@Test
func startupFailureSummaryIncludesOnlyHardFailures() {
    let checks = [
        Check(name: "microphone", status: .fail("denied"), remediation: "enable Balss"),
        Check(name: "fn key mapping", status: .warn("unset"), remediation: "choose Do Nothing"),
    ]

    #expect(DoctorReport.failed(checks, nameContains: "microphone"))
    #expect(!DoctorReport.failed(checks, nameContains: "fn key"))
    #expect(DoctorReport.failureSummary(checks)?.contains("enable Balss") == true)
    #expect(DoctorReport.failureSummary(checks)?.contains("unset") == false)
}

@Test
func conflictingFnMappingWarnsWithoutBlockingStartup() {
    let check = DoctorReport.checkFnKeyMapping(value: 2)
    let isFailure: Bool
    if case .fail = check.status {
        isFailure = true
    } else {
        isFailure = false
    }

    #expect(!isFailure)
    #expect(DoctorReport.allOK([check]))
    #expect(check.remediation?.contains("Do Nothing") == true)
}

@Test
func doctorReportsLegacyTemporaryArtifactsWithoutDeletingThem() {
    let existing = Set(["/tmp/parrot.err.log", "/tmp/parrot-last.wav"])
    let check = DoctorReport.checkLegacyPrivacyArtifacts {
        existing.contains($0)
    }

    guard case .warn(let message) = check.status else {
        Issue.record("expected a warning for legacy privacy files")
        return
    }
    #expect(message.contains("/tmp"))
    #expect(check.remediation?.contains("/tmp/parrot.err.log") == true)
    #expect(check.remediation?.contains("/tmp/parrot-last.wav") == true)
}

@Test
func doctorAcceptsAnEmptyLegacyLocation() {
    let check = DoctorReport.checkLegacyPrivacyArtifacts { _ in false }
    guard case .ok = check.status else {
        Issue.record("expected no legacy privacy warning")
        return
    }
    #expect(check.remediation == nil)
}

private func permissions(at url: URL) throws -> Int {
    let value = try FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions]
    return (value as? NSNumber)?.intValue ?? -1
}
