import ApplicationServices
import ArgumentParser
import AVFoundation
import BalssCore
import Foundation

struct Setup: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Choose monitored languages and configure permissions."
    )

    @Option(
        name: .long,
        help: "Comma-separated language codes to monitor without prompting (for example: en,lv,de)."
    )
    var languages: String?

    func run() throws {
        do {
            let copied = try LegacyMigration.copyUserConfigurationIfNeeded()
            if !copied.isEmpty {
                print("✓ imported existing Parrot language and correction settings")
            }
        } catch {
            print("! couldn't import existing Parrot settings: \(error)")
        }

        print("balss setup")
        print("===========")
        print()
        try configureLanguages()
        let hotkey = (try? HotkeyPreferencesStore().load().dictationHotkey) ?? .default
        print()
        print("Balss needs two permissions:")
        print("  1. Accessibility — to detect \(hotkey.displayName) globally and inject text at the cursor.")
        print("  2. Microphone — to record audio while you hold \(hotkey.displayName).")
        print()
        print("For the installed app, enable Balss. CLI development runs may use your terminal's grant.")
        print()

        try waitForAccessibility()
        print()
        try waitForMicrophone()
        print()
        print("✓ all set. Open Balss from Spotlight or run `balss`.")
    }

    private func configureLanguages() throws {
        let store = LanguagePreferencesStore()
        let current: LanguagePreferences
        do {
            current = try store.load()
        } catch {
            print("! couldn't load the existing language selection: \(error)")
            print("  using English until a new selection is saved")
            current = .default
        }

        print("Choose the languages Balss should monitor.")
        print("Use comma-separated Whisper/ISO language codes, such as en,lv,de.")

        if let languages {
            do {
                try saveLanguages(languages, current: current, store: store)
                return
            } catch let error as LanguageSelectionError {
                throw ValidationError(error.localizedDescription)
            }
        }

        while true {
            let existing = current.monitoredCodes.joined(separator: ",")
            FileHandle.standardOutput.write(
                Data("Monitored language codes [\(existing)]: ".utf8)
            )

            guard let input = readLine() else {
                print()
                try saveLanguages(existing, current: current, store: store)
                return
            }

            let selection = input.trimmingCharacters(in: .whitespacesAndNewlines)
            do {
                try saveLanguages(
                    selection.isEmpty ? existing : selection,
                    current: current,
                    store: store
                )
                return
            } catch let error as LanguageSelectionError {
                print("✗ \(error.localizedDescription). Try again.")
            }
        }
    }

    private func saveLanguages(
        _ selection: String,
        current: LanguagePreferences,
        store: LanguagePreferencesStore
    ) throws {
        let monitoredCodes = try LanguageCatalog.parse(selection)
        let updated = LanguagePreferences(
            monitoredCodes: monitoredCodes,
            lastUsedCode: current.lastUsedCode
        )
        try store.save(updated)
        print("✓ monitored languages: \(monitoredCodes.joined(separator: ", "))")
    }

    private func waitForAccessibility() throws {
        if AXIsProcessTrusted() {
            print("✓ accessibility already granted")
            return
        }

        print("→ opening accessibility prompt...")
        let promptKey = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([promptKey: true] as CFDictionary)

        print()
        print("  1. Toggle Balss (or your terminal for a CLI run) on in Accessibility.")
        print("  2. Re-run `balss setup` — macOS only picks up the grant on a fresh process.")
        throw ExitCode(0)
    }

    private func waitForMicrophone() throws {
        let status = AVCaptureDevice.authorizationStatus(for: .audio)
        switch status {
        case .authorized:
            print("✓ microphone already granted")
            return
        case .denied, .restricted:
            print("✗ microphone is denied — macOS won't re-prompt once denied.")
            print("  opening Settings → Privacy & Security → Microphone...")
            openSettings("Privacy_Microphone")
            print("  enable Balss (or your terminal for a CLI run), then re-run `balss setup`.")
            throw ExitCode(1)
        case .notDetermined:
            print("→ requesting microphone access...")
            let semaphore = DispatchSemaphore(value: 0)
            var granted = false
            AVCaptureDevice.requestAccess(for: .audio) { ok in
                granted = ok
                semaphore.signal()
            }
            semaphore.wait()
            if granted {
                print("  ✓ microphone granted")
            } else {
                print("  ✗ microphone denied")
                throw ExitCode(1)
            }
        @unknown default:
            print("? microphone in unknown state")
        }
    }

    private func openSettings(_ pane: String) {
        let url = "x-apple.systempreferences:com.apple.preference.security?\(pane)"
        let task = Process()
        task.launchPath = "/usr/bin/open"
        task.arguments = [url]
        try? task.run()
    }
}
