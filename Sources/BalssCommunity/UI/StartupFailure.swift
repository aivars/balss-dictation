import AppKit
import BalssCore
import Darwin
import Foundation

/// Gives Finder/Spotlight launches visible feedback when preflight fails.
/// A menu-bar app otherwise exits without a Dock icon, window, or terminal.
enum StartupFailure {
    static func hasReadableTerminal() -> Bool {
        isatty(STDERR_FILENO) == 1
    }

    static func presentAndExit(_ checks: [Check]) -> Never {
        let detail = DoctorReport.failureSummary(checks)
            ?? "A startup check failed. Run `balss doctor` in Terminal for details."

        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        app.activate(ignoringOtherApps: true)

        let alert = NSAlert()
        alert.alertStyle = .critical
        alert.messageText = "Balss cannot start yet"
        alert.informativeText = detail
            + "\n\nmacOS grants privacy permissions to each app identity separately."
        alert.addButton(withTitle: "Open Settings")
        alert.addButton(withTitle: "Quit")

        if alert.runModal() == .alertFirstButtonReturn,
           let url = settingsURL(for: checks)
        {
            NSWorkspace.shared.open(url)
        }
        exit(1)
    }

    static func presentWarmupError(_ error: Error) {
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        app.activate(ignoringOtherApps: true)

        let alert = NSAlert(error: error)
        alert.messageText = "Balss could not prepare its speech model"
        alert.informativeText += "\n\nRun `balss doctor` in Terminal for diagnostics."
        alert.runModal()
        app.terminate(nil)
    }

    static func settingsURL(for checks: [Check]) -> URL? {
        let destination: String
        if DoctorReport.failed(checks, nameContains: "microphone") {
            destination = "com.apple.preference.security?Privacy_Microphone"
        } else if DoctorReport.failed(checks, nameContains: "accessibility") {
            destination = "com.apple.preference.security?Privacy_Accessibility"
        } else {
            destination = "com.apple.Keyboard-Settings.extension"
        }
        return URL(string: "x-apple.systempreferences:\(destination)")
    }
}
