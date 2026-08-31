import AVFoundation
import AppKit
import ApplicationServices
import BalssCore
import Foundation

enum CheckStatus {
    case ok
    case warn(String)
    case fail(String)
}

struct Check {
    let name: String
    let status: CheckStatus
    let remediation: String?
}

enum DoctorReport {
    static func run(dictationHotkey: DictationHotkey = .default) -> [Check] {
        var checks = [
            checkMicrophone(),
            checkAccessibility(),
        ]
        if dictationHotkey.usesFnModifier {
            checks.append(checkFnKeyMapping())
        }
        checks.append(checkLegacyPrivacyArtifacts())
        return checks
    }

    static let legacyPrivacyArtifactPaths = [
        "/tmp/parrot.out.log",
        "/tmp/parrot.err.log",
        "/tmp/parrot-last.wav",
    ]

    static func checkLegacyPrivacyArtifacts(
        fileExists: (String) -> Bool = FileManager.default.fileExists(atPath:)
    ) -> Check {
        let existing = legacyPrivacyArtifactPaths.filter(fileExists)
        guard !existing.isEmpty else {
            return Check(name: "legacy privacy files", status: .ok, remediation: nil)
        }
        return Check(
            name: "legacy privacy files",
            status: .warn("old transcript or audio files remain in /tmp"),
            remediation: "review and remove: \(existing.joined(separator: ", "))"
        )
    }

    static func checkMicrophone() -> Check {
        let status = AVCaptureDevice.authorizationStatus(for: .audio)
        switch status {
        case .authorized:
            return Check(name: "microphone", status: .ok, remediation: nil)
        case .notDetermined:
            return Check(
                name: "microphone",
                status: .warn("not yet requested — will prompt on first recording"),
                remediation: "run Balss and hold the configured dictation key once; macOS will prompt"
            )
        case .denied, .restricted:
            return Check(
                name: "microphone",
                status: .fail("denied"),
                remediation: "System Settings → Privacy & Security → Microphone → enable Balss"
            )
        @unknown default:
            return Check(name: "microphone", status: .fail("unknown state"), remediation: nil)
        }
    }

    static func checkAccessibility() -> Check {
        if AXIsProcessTrusted() {
            return Check(name: "accessibility", status: .ok, remediation: nil)
        }
        let parent = parentProcessName()
        let permissionTarget: String
        if let parent, parent != "launchd" {
            permissionTarget = "Balss or \(parent)"
        } else {
            permissionTarget = "Balss"
        }
        return Check(
            name: "accessibility",
            status: .fail("not granted"),
            remediation: "System Settings → Privacy & Security → Accessibility → enable \(permissionTarget). If Balss is already on after a local rebuild, turn it off and on once."
        )
    }

    /// macOS routes Fn (🌐) to one of: Do Nothing / Change Input Source / Show Emoji / Start Dictation.
    /// "Do Nothing" gives Balss a clean modifier, but a conflicting mapping
    /// should not prevent the menu-bar app from launching.
    static func checkFnKeyMapping() -> Check {
        let raw = readDefault(domain: "com.apple.HIToolbox", key: "AppleFnUsageType")
        return checkFnKeyMapping(value: raw.flatMap(Int.init))
    }

    static func checkFnKeyMapping(value: Int?) -> Check {
        guard let value else {
            return Check(
                name: "fn key mapping",
                status: .warn("unset — system default may intercept Fn"),
                remediation: "System Settings → Keyboard → Press 🌐 key to → Do Nothing"
            )
        }
        switch value {
        case 0:
            return Check(name: "fn key mapping", status: .ok, remediation: nil)
        case 1:
            return Check(
                name: "fn key mapping",
                status: .warn("set to Change Input Source — Fn may be intercepted"),
                remediation: "System Settings → Keyboard → Press 🌐 key to → Do Nothing"
            )
        case 2:
            return Check(
                name: "fn key mapping",
                status: .warn("set to Show Emoji & Symbols — Fn may be intercepted"),
                remediation: "System Settings → Keyboard → Press 🌐 key to → Do Nothing"
            )
        case 3:
            return Check(
                name: "fn key mapping",
                status: .warn("set to Start Dictation — Fn may be intercepted"),
                remediation: "System Settings → Keyboard → Press 🌐 key to → Do Nothing"
            )
        default:
            return Check(
                name: "fn key mapping",
                status: .warn("unknown value \(value)"),
                remediation: "System Settings → Keyboard → Press 🌐 key to → Do Nothing"
            )
        }
    }

    private static func readDefault(domain: String, key: String) -> String? {
        let task = Process()
        task.launchPath = "/usr/bin/defaults"
        task.arguments = ["read", domain, key]
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = Pipe()
        do {
            try task.run()
        } catch {
            return nil
        }
        task.waitUntilExit()
        guard task.terminationStatus == 0 else { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func parentProcessName() -> String? {
        let ppid = getppid()
        let task = Process()
        task.launchPath = "/bin/ps"
        task.arguments = ["-p", String(ppid), "-o", "comm="]
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = Pipe()
        do {
            try task.run()
        } catch {
            return nil
        }
        task.waitUntilExit()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        guard let s = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty else {
            return nil
        }
        return (s as NSString).lastPathComponent
    }

    static func print(_ checks: [Check]) {
        for c in checks {
            let (mark, label): (String, String) = {
                switch c.status {
                case .ok: return ("✓", "ok")
                case .warn(let msg): return ("!", msg)
                case .fail(let msg): return ("✗", msg)
                }
            }()
            Swift.print("\(mark) \(c.name): \(label)")
            if let r = c.remediation {
                Swift.print("    → \(r)")
            }
        }
    }

    /// True if no checks are in a hard-fail state. Warnings don't block.
    static func allOK(_ checks: [Check]) -> Bool {
        checks.allSatisfy {
            if case .fail = $0.status { return false }
            return true
        }
    }

    /// True only if every check passed cleanly (used by `balss doctor` exit code).
    static func allClean(_ checks: [Check]) -> Bool {
        checks.allSatisfy {
            if case .ok = $0.status { return true }
            return false
        }
    }

    static func failed(_ checks: [Check], nameContains needle: String) -> Bool {
        for check in checks where check.name.localizedCaseInsensitiveContains(needle) {
            if case .fail = check.status { return true }
        }
        return false
    }

    static func failureSummary(_ checks: [Check]) -> String? {
        let failures = checks.compactMap { check -> String? in
            guard case let .fail(message) = check.status else { return nil }
            let remediation = check.remediation.map { "\n   \($0)" } ?? ""
            return "• \(check.name): \(message)\(remediation)"
        }
        return failures.isEmpty ? nil : failures.joined(separator: "\n\n")
    }
}
