import AppKit
import ArgumentParser
import Foundation
import WhisperKit

@main
struct Balss: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "balss",
        abstract: "Private multilingual dictation for macOS. Hold your dictation key, speak, release.",
        subcommands: [
            Run.self,
            Setup.self,
            Doctor.self,
            Models.self,
            Benchmark.self,
            Install.self,
        ],
        defaultSubcommand: Run.self
    )
}

struct Run: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "run",
        abstract: "Run the daemon (default)."
    )

    @Flag(name: .long, help: "Skip permission checks at startup.")
    var skipDoctor: Bool = false

    @Flag(name: .long, help: "Print every keyboard event the tap sees (debug).")
    var debugHotkey: Bool = false

    @Flag(name: .long, help: "Write the latest capture to the private Balss cache.")
    var dumpWav: Bool = false

    @Flag(
        name: .long,
        help: "Print full transcript text to stderr. Anything capturing stderr will retain it."
    )
    var echoTranscripts: Bool = false

    @Flag(name: .long, help: "Disable the on-screen recording overlay.")
    var noOverlay: Bool = false

    @Option(name: .long, help: "Model id to use. Defaults to the recommended model.")
    var model: String?

    @Option(
        name: .long,
        help: "Comma-separated language codes to monitor (for example: en,lv,de)."
    )
    var languages: String?

    func run() throws {
        do {
            let copied = try LegacyMigration.copyUserConfigurationIfNeeded()
            if !copied.isEmpty {
                FileHandle.standardError.write(Data(
                    "imported existing Parrot language and correction settings\n".utf8
                ))
            }
        } catch {
            FileHandle.standardError.write(Data(
                "warning: couldn't import existing Parrot settings: \(error)\n".utf8
            ))
        }

        let hotkeyStore = HotkeyPreferencesStore()
        let hotkeyPreferences: HotkeyPreferences
        do {
            hotkeyPreferences = try hotkeyStore.load()
        } catch {
            FileHandle.standardError.write(Data(
                "warning: couldn't load hotkey preferences: \(error); using Fn\n".utf8
            ))
            hotkeyPreferences = .default
        }

        if !skipDoctor {
            let checks = DoctorReport.run(
                dictationHotkey: hotkeyPreferences.dictationHotkey
            )
            if !DoctorReport.allOK(checks) {
                if !StartupFailure.hasReadableTerminal() {
                    StartupFailure.presentAndExit(checks)
                }
                FileHandle.standardError.write(Data("startup checks failed:\n".utf8))
                DoctorReport.print(checks)
                FileHandle.standardError.write(Data("\nfix the above or pass --skip-doctor\n".utf8))
                throw ExitCode(1)
            }
        }

        let preferencesStore = LanguagePreferencesStore()
        var languagePreferences: LanguagePreferences
        do {
            languagePreferences = try preferencesStore.load()
        } catch {
            FileHandle.standardError.write(Data(
                "warning: couldn't load language preferences: \(error)\n".utf8
            ))
            languagePreferences = .default
        }

        if let languages {
            do {
                languagePreferences.monitoredCodes = try LanguageCatalog.parse(languages)
                languagePreferences = try languagePreferences.validated()
                try preferencesStore.save(languagePreferences)
            } catch {
                throw ValidationError(error.localizedDescription)
            }
        }

        let correctionStore = CorrectionStore()
        if let warning = correctionStore.startupWarning {
            FileHandle.standardError.write(Data("warning: \(warning)\n".utf8))
        }

        let chosenModel: TranscriptionModel
        if let id = model {
            guard let m = ModelRegistry.find(id) else {
                FileHandle.standardError.write(Data("unknown model: \(id)\n".utf8))
                FileHandle.standardError.write(Data("run `balss models list` to see options.\n".utf8))
                throw ExitCode(1)
            }
            chosenModel = m
        } else {
            guard let m = ModelRegistry.recommended() else {
                FileHandle.standardError.write(Data("no models registered\n".utf8))
                throw ExitCode(1)
            }
            chosenModel = m
        }

        if !chosenModel.isMultilingual,
           languagePreferences.monitoredCodes.contains(where: { $0 != "en" })
        {
            let monitored = languagePreferences.monitoredCodes.joined(separator: ", ")
            FileHandle.standardError.write(Data(
                """
                model \(chosenModel.id) is English-only, but monitored languages are \(monitored)
                use --model whisper-large-v3-turbo for multilingual dictation

                """.utf8
            ))
            throw ExitCode(64)
        }

        let transcriber = WhisperKitTranscriber(
            model: chosenModel,
            monitoredLanguages: languagePreferences.monitoredCodes,
            lastUsedLanguage: languagePreferences.lastUsedCode
        )

        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)

        let monitor = HotkeyMonitor(
            hotkey: hotkeyPreferences.dictationHotkey,
            debug: debugHotkey
        )
        let capture = AudioCapture()
        let dumpWav = self.dumpWav
        let echoTranscripts = self.echoTranscripts
        let overlay: RecordingOverlay? = noOverlay ? nil : MainActor.assumeIsolated { RecordingOverlay() }
        if let overlay {
            capture.onLevel = { level in overlay.pushLevel(level) }
        }
        let initialLanguagePreferences = languagePreferences
        let menuBar = MainActor.assumeIsolated {
            MenuBarController(
                modelID: chosenModel.id,
                monitoredLanguages: languagePreferences.monitoredCodes,
                lastLanguage: languagePreferences.lastUsedCode,
                dictationHotkey: hotkeyPreferences.dictationHotkey,
                availableLanguages: chosenModel.isMultilingual
                    ? LanguageCatalog.all
                    : LanguageCatalog.all.filter { $0.code == "en" },
                correctionsFileURL: CorrectionStore.defaultURL,
                onLanguagesChanged: { monitoredCodes in
                    var updated = (try? preferencesStore.load())
                        ?? initialLanguagePreferences
                    updated.monitoredCodes = monitoredCodes
                    if let lastUsedCode = updated.lastUsedCode,
                       !monitoredCodes.contains(lastUsedCode)
                    {
                        updated.lastUsedCode = nil
                    }
                    do {
                        try preferencesStore.save(updated)
                    } catch {
                        FileHandle.standardError.write(Data(
                            "warning: couldn't save language preferences: \(error)\n".utf8
                        ))
                    }
                    Task {
                        do {
                            try await transcriber.updateMonitoredLanguages(monitoredCodes)
                        } catch {
                            FileHandle.standardError.write(Data(
                                "warning: couldn't update monitored languages: \(error)\n".utf8
                            ))
                        }
                    }
                },
                onCorrection: { draft in
                    try await correctionStore.learn(draft)
                },
                onDictationHotkeyChanged: { hotkey in
                    try hotkeyStore.save(HotkeyPreferences(dictationHotkey: hotkey))
                    monitor.update(hotkey: hotkey)
                }
            )
        }

        // Make the menu-bar app visible before a first download or Core ML
        // preparation. Pumping the run loop keeps its status responsive while
        // the synchronous command waits for the async model load.
        app.finishLaunching()
        MainActor.assumeIsolated { menuBar.setPreparingModel() }
        let warmupSemaphore = DispatchSemaphore(value: 0)
        var warmupError: Error?
        Task.detached {
            do {
                try await transcriber.warmUp()
            } catch {
                warmupError = error
            }
            warmupSemaphore.signal()
        }
        while warmupSemaphore.wait(timeout: .now()) == .timedOut {
            RunLoop.current.run(
                mode: .default,
                before: Date(timeIntervalSinceNow: 0.05)
            )
        }
        if let warmupError {
            FileHandle.standardError.write(Data("warmup failed: \(warmupError)\n".utf8))
            if !StartupFailure.hasReadableTerminal() {
                StartupFailure.presentWarmupError(warmupError)
            }
            throw ExitCode(1)
        }
        MainActor.assumeIsolated { menuBar.setRecording(false) }

        var focusedTextTarget: FocusedTextTarget?
        do {
            try monitor.start { event in
                switch event {
                case .pressed:
                    do {
                        focusedTextTarget = MainActor.assumeIsolated {
                            FocusedTextTarget.capture()
                        }
                        try capture.start()
                        FileHandle.standardError.write(Data("● recording\n".utf8))
                        MainActor.assumeIsolated {
                            overlay?.show(.recording)
                            menuBar.setRecording(true)
                        }
                    } catch {
                        focusedTextTarget = nil
                        FileHandle.standardError.write(Data("capture failed: \(error)\n".utf8))
                    }
                case .released:
                    let insertionTarget = focusedTextTarget
                    focusedTextTarget = nil
                    let samples = capture.stop()
                    let seconds = Double(samples.count) / AudioCapture.targetSampleRate
                    let signal = measureAudioSignal(samples)
                    FileHandle.standardError.write(Data(
                        String(
                            format: "○ captured %.2fs · rms %.5f · peak %.5f\n",
                            seconds,
                            signal.rms,
                            signal.peak
                        ).utf8
                    ))
                    if dumpWav, !samples.isEmpty {
                        let url = PrivateStorage.debugWAVURL
                        do {
                            try WAVWriter.write(samples: samples, sampleRate: 16_000, to: url)
                            FileHandle.standardError.write(Data("  wrote \(url.path)\n".utf8))
                        } catch {
                            FileHandle.standardError.write(Data("  wav write failed: \(error)\n".utf8))
                        }
                    }
                    guard !samples.isEmpty else {
                        MainActor.assumeIsolated {
                            overlay?.hide()
                            menuBar.setRecording(false)
                        }
                        return
                    }
                    guard signal.hasUsableInput else {
                        FileHandle.standardError.write(Data(
                            "  microphone input is silent or too quiet; skipping transcription\n".utf8
                        ))
                        MainActor.assumeIsolated {
                            overlay?.showNoAudio()
                            menuBar.setNoAudio()
                        }
                        return
                    }
                    MainActor.assumeIsolated {
                        overlay?.show(.transcribing)
                        menuBar.setTranscribing()
                    }
                    Task {
                        let started = Date()
                        do {
                            let transcript = try await transcriber.transcribe(samples)
                            let correctedText = await correctionStore.apply(
                                to: transcript.text,
                                languageCode: transcript.languageCode
                            )
                            let elapsed = Date().timeIntervalSince(started)
                            FileHandle.standardError.write(Data(
                                (TranscriptLog.completed(
                                    seconds: elapsed,
                                    text: correctedText,
                                    echoTranscript: echoTranscripts
                                ) + "\n").utf8
                            ))
                            await MainActor.run {
                                menuBar.setLastTranscript(
                                    correctedText,
                                    languageCode: transcript.languageCode
                                )
                                let shouldInject = insertionTarget?.isStillFocused() ?? true
                                if shouldInject {
                                    TextInjector.inject(correctedText)
                                } else {
                                    FileHandle.standardError.write(Data(
                                        "  focus changed; dictation kept in recent history\n".utf8
                                    ))
                                }
                                if let languageCode = transcript.languageCode {
                                    var updated = (try? preferencesStore.load())
                                        ?? initialLanguagePreferences
                                    if updated.monitoredCodes.contains(languageCode),
                                       updated.lastUsedCode != languageCode
                                    {
                                        updated.lastUsedCode = languageCode
                                        do {
                                            try preferencesStore.save(updated)
                                        } catch {
                                            FileHandle.standardError.write(Data(
                                                "warning: couldn't save last language: \(error)\n".utf8
                                            ))
                                        }
                                    }
                                }
                                overlay?.hide()
                                menuBar.setRecording(false)
                                if !shouldInject {
                                    menuBar.setDictationReadyToCopy()
                                }
                            }
                        } catch {
                            FileHandle.standardError.write(Data("transcription failed: \(error)\n".utf8))
                            await MainActor.run {
                                overlay?.hide()
                                menuBar.setRecording(false)
                            }
                        }
                    }
                }
            }
        } catch {
            FileHandle.standardError.write(Data("failed to register hotkey tap: \(error)\n".utf8))
            FileHandle.standardError.write(Data("run `balss setup` to configure permissions.\n".utf8))
            throw ExitCode(1)
        }

        let sigint = DispatchSource.makeSignalSource(signal: SIGINT, queue: .main)
        sigint.setEventHandler {
            FileHandle.standardError.write(Data("\nshutting down\n".utf8))
            monitor.stop()
            NSApp.terminate(nil)
        }
        sigint.resume()
        signal(SIGINT, SIG_IGN)

        let monitored = languagePreferences.monitoredCodes.joined(separator: ",")
        FileHandle.standardError.write(Data(
            "listening on \(hotkeyPreferences.dictationHotkey.displayName) hold · model: \(chosenModel.id) · languages: \(monitored) · ^C to quit\n".utf8
        ))
        app.run()
    }
}

struct Doctor: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Check microphone, accessibility, and dictation-key configuration."
    )

    func run() throws {
        let hotkey = (try? HotkeyPreferencesStore().load().dictationHotkey) ?? .default
        let checks = DoctorReport.run(dictationHotkey: hotkey)
        DoctorReport.print(checks)
        if !DoctorReport.allOK(checks) {
            throw ExitCode(1)
        }
    }
}

struct Models: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Manage transcription models.",
        subcommands: [List.self, Download.self]
    )

    struct List: ParsableCommand {
        func run() throws {
            for m in ModelRegistry.shared {
                let star = m.recommended ? "★" : " "
                let id = m.id.padding(toLength: 26, withPad: " ", startingAt: 0)
                let langs = "[\(m.languages.joined(separator: ","))]"
                    .padding(toLength: 9, withPad: " ", startingAt: 0)
                let size = String(format: "%5d MB", m.sizeMB)
                print("\(star) \(id) \(size)  \(langs)  \(m.displayName)")
            }
        }
    }

    struct Download: ParsableCommand {
        @Argument(help: "Model id to download.") var id: String

        func run() throws {
            guard let m = ModelRegistry.find(id) else {
                print("unknown model: \(id)")
                throw ExitCode(1)
            }
            let t = WhisperKitTranscriber(model: m)

            let sem = DispatchSemaphore(value: 0)
            var capturedError: Error?
            Task.detached {
                do { try await t.warmUp() } catch { capturedError = error }
                sem.signal()
            }
            sem.wait()
            if let e = capturedError { throw e }
        }
    }
}
