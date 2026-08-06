import AppKit

/// Status bar item in the top-right of the menu bar. Shows recording state at
/// a glance and provides the only persistent control surface for the daemon
/// (since we run as `.accessory` — no dock icon, no main window).
@MainActor
final class MenuBarController {
    private let statusItem: NSStatusItem
    private let modelLabel: NSMenuItem
    private let stateLabel: NSMenuItem
    private let lastLanguageLabel: NSMenuItem
    private let monitoredLanguagesItem: NSMenuItem
    private let dictationKeyItem: NSMenuItem
    private let hotkeyMenu: NSMenu
    private let copyLastItem: NSMenuItem
    private let earlierDictationsItem: NSMenuItem
    private let earlierDictationsMenu: NSMenu
    private let correctLastItem: NSMenuItem
    private let modelID: String
    private let correctionsFileURL: URL
    private let onLanguagesChanged: ([String]) -> Void
    private let onCorrection: (CorrectionDraft) async throws -> Void
    private let onDictationHotkeyChanged: (DictationHotkey) throws -> Void
    private var monitoredCodes: Set<String>
    private var dictationHotkey: DictationHotkey
    private var languageItems: [String: NSMenuItem] = [:]
    private var hotkeyItems: [DictationHotkey: NSMenuItem] = [:]
    private var recordedHotkeyItem: NSMenuItem?
    private var lastTranscript: (text: String, languageCode: String?)?
    private var dictationHistory = DictationHistory()

    init(
        modelID: String,
        monitoredLanguages: [String],
        lastLanguage: String?,
        dictationHotkey: DictationHotkey,
        availableLanguages: [SpeechLanguage],
        correctionsFileURL: URL,
        onLanguagesChanged: @escaping ([String]) -> Void,
        onCorrection: @escaping (CorrectionDraft) async throws -> Void,
        onDictationHotkeyChanged: @escaping (DictationHotkey) throws -> Void
    ) {
        self.modelID = modelID
        self.monitoredCodes = Set(monitoredLanguages)
        self.dictationHotkey = dictationHotkey
        self.correctionsFileURL = correctionsFileURL
        self.onLanguagesChanged = onLanguagesChanged
        self.onCorrection = onCorrection
        self.onDictationHotkeyChanged = onDictationHotkeyChanged
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        let menu = NSMenu()
        menu.autoenablesItems = false

        stateLabel = NSMenuItem(
            title: Self.idleTitle(for: dictationHotkey),
            action: nil,
            keyEquivalent: ""
        )
        stateLabel.isEnabled = false
        menu.addItem(stateLabel)

        modelLabel = NSMenuItem(title: "model: \(modelID)", action: nil, keyEquivalent: "")
        modelLabel.isEnabled = false
        menu.addItem(modelLabel)

        lastLanguageLabel = NSMenuItem(
            title: Self.lastLanguageTitle(lastLanguage),
            action: nil,
            keyEquivalent: ""
        )
        lastLanguageLabel.isEnabled = false
        menu.addItem(lastLanguageLabel)

        monitoredLanguagesItem = NSMenuItem(
            title: "Monitored languages (\(monitoredLanguages.count))",
            action: nil,
            keyEquivalent: ""
        )
        let languagesMenu = NSMenu(title: "Monitored languages")
        monitoredLanguagesItem.submenu = languagesMenu
        menu.addItem(monitoredLanguagesItem)

        dictationKeyItem = NSMenuItem(
            title: "Dictation key: \(dictationHotkey.displayName)",
            action: nil,
            keyEquivalent: ""
        )
        hotkeyMenu = NSMenu(title: "Dictation key")
        dictationKeyItem.submenu = hotkeyMenu
        menu.addItem(dictationKeyItem)

        correctLastItem = NSMenuItem(
            title: "Correct last dictation…",
            action: #selector(correctLastClicked),
            keyEquivalent: ""
        )
        copyLastItem = NSMenuItem(
            title: "Copy last dictation",
            action: #selector(copyLastDictationClicked),
            keyEquivalent: ""
        )
        earlierDictationsItem = NSMenuItem(
            title: "Earlier dictations (0)",
            action: nil,
            keyEquivalent: ""
        )
        earlierDictationsMenu = NSMenu(title: "Earlier dictations")
        earlierDictationsItem.submenu = earlierDictationsMenu

        for language in availableLanguages {
            let item = NSMenuItem(
                title: "\(language.displayName) (\(language.code))",
                action: #selector(languageClicked(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = language.code
            item.state = monitoredCodes.contains(language.code) ? .on : .off
            languagesMenu.addItem(item)
            languageItems[language.code] = item
        }

        for (index, hotkey) in DictationHotkey.menuPresets.enumerated() {
            let item = NSMenuItem(
                title: hotkey.displayName,
                action: #selector(dictationHotkeyClicked(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = index
            item.state = hotkey == dictationHotkey ? .on : .off
            hotkeyMenu.addItem(item)
            hotkeyItems[hotkey] = item
        }

        hotkeyMenu.addItem(.separator())
        let recordHotkey = NSMenuItem(
            title: "Record another key…",
            action: #selector(recordDictationHotkeyClicked),
            keyEquivalent: ""
        )
        recordHotkey.target = self
        hotkeyMenu.addItem(recordHotkey)

        menu.addItem(.separator())

        copyLastItem.target = self
        copyLastItem.isEnabled = false
        menu.addItem(copyLastItem)

        menu.addItem(earlierDictationsItem)

        correctLastItem.target = self
        correctLastItem.isEnabled = false
        menu.addItem(correctLastItem)

        let openCorrections = NSMenuItem(
            title: "Open corrections file…",
            action: #selector(openCorrectionsClicked),
            keyEquivalent: ""
        )
        openCorrections.target = self
        menu.addItem(openCorrections)

        menu.addItem(.separator())

        let quit = NSMenuItem(
            title: "Quit Balss",
            action: #selector(quitClicked),
            keyEquivalent: "q"
        )
        quit.target = self
        menu.addItem(quit)

        statusItem.menu = menu
        rebuildEarlierDictationsMenu()
        refreshHotkeyMenu()
        configureButton(recording: false)
    }

    func setRecording(_ recording: Bool) {
        stateLabel.title = recording ? "● recording" : Self.idleTitle(for: dictationHotkey)
    }

    func setTranscribing() {
        stateLabel.title = "transcribing…"
    }

    func setPreparingModel() {
        stateLabel.title = "preparing speech model…"
    }

    func setNoAudio() {
        showTemporaryState("⚠ no microphone audio")
    }

    func setLastLanguage(_ code: String?) {
        lastLanguageLabel.title = Self.lastLanguageTitle(code)
    }

    func setLastTranscript(_ text: String, languageCode: String?) {
        guard dictationHistory.add(text: text, languageCode: languageCode) != nil else {
            return
        }
        lastTranscript = (text, languageCode)
        copyLastItem.title = "Copy last dictation — ready"
        copyLastItem.state = .on
        copyLastItem.isEnabled = true
        correctLastItem.isEnabled = lastTranscript != nil
        rebuildEarlierDictationsMenu()
        setLastLanguage(languageCode)
    }

    func setDictationReadyToCopy() {
        showTemporaryState("✓ dictation ready to copy")
    }

    private func configureButton(recording: Bool) {
        guard let button = statusItem.button else { return }
        let image = Self.waveformImage()
        image?.isTemplate = true
        button.image = image
    }

    // Keep the menu-bar mark inline so the CLI build remains self-contained.
    // It mirrors the voice-waveform and insertion-cursor idea of the app icon.
    private static let waveformSVG = """
    <svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" \
    viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" \
    stroke-linecap="round" stroke-linejoin="round">\
    <path d="M3 12h.01M6 9v6M9 6v12M12 8v8M15 5v14M19 4v16"/>\
    </svg>
    """

    private static func waveformImage() -> NSImage? {
        guard let data = waveformSVG.data(using: .utf8),
              let image = NSImage(data: data)
        else { return nil }
        // Menu-bar status icons are nominally 18pt tall; size the SVG to match.
        image.size = NSSize(width: 16, height: 16)
        return image
    }

    @objc private func quitClicked() {
        NSApp.terminate(nil)
    }

    @objc private func copyLastDictationClicked() {
        guard let entry = dictationHistory.entries.first else {
            NSSound.beep()
            return
        }
        guard copyToPasteboard(entry.text) else { return }
        copyLastItem.title = "Copy last dictation"
        copyLastItem.state = .off
        showTemporaryState("✓ last dictation copied")
    }

    @objc private func copyEarlierDictationClicked(_ sender: NSMenuItem) {
        guard dictationHistory.entries.indices.contains(sender.tag) else {
            NSSound.beep()
            return
        }
        guard copyToPasteboard(dictationHistory.entries[sender.tag].text) else { return }
        showTemporaryState("✓ earlier dictation copied")
    }

    @objc private func clearDictationHistoryClicked() {
        dictationHistory.removeAll()
        lastTranscript = nil
        copyLastItem.title = "Copy last dictation"
        copyLastItem.state = .off
        copyLastItem.isEnabled = false
        correctLastItem.isEnabled = false
        rebuildEarlierDictationsMenu()
        showTemporaryState("✓ dictation history cleared")
    }

    private func copyToPasteboard(_ text: String) -> Bool {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        guard pasteboard.setString(text, forType: .string) else {
            NSSound.beep()
            return false
        }
        FileHandle.standardError.write(Data(
            "  copied dictation · \(text.count) chars\n".utf8
        ))
        return true
    }

    private func rebuildEarlierDictationsMenu() {
        earlierDictationsMenu.removeAllItems()
        let earlierEntries = dictationHistory.entries.dropFirst()
        earlierDictationsItem.title = "Earlier dictations (\(earlierEntries.count))"

        if earlierEntries.isEmpty {
            let empty = NSMenuItem(
                title: "No earlier dictations",
                action: nil,
                keyEquivalent: ""
            )
            empty.isEnabled = false
            earlierDictationsMenu.addItem(empty)
        } else {
            for (index, entry) in dictationHistory.entries.enumerated().dropFirst() {
                let item = NSMenuItem(
                    title: Self.metadataTitle(for: entry),
                    action: #selector(copyEarlierDictationClicked(_:)),
                    keyEquivalent: ""
                )
                item.target = self
                item.tag = index
                earlierDictationsMenu.addItem(item)
            }
        }

        earlierDictationsMenu.addItem(.separator())
        let clear = NSMenuItem(
            title: "Clear dictation history",
            action: #selector(clearDictationHistoryClicked),
            keyEquivalent: ""
        )
        clear.target = self
        clear.isEnabled = !dictationHistory.entries.isEmpty
        earlierDictationsMenu.addItem(clear)
    }

    private static func metadataTitle(for entry: DictationHistoryEntry) -> String {
        let language = entry.languageCode
            .flatMap { LanguageCatalog.language(for: $0)?.displayName }
            ?? "Unknown language"
        let time = entry.createdAt.formatted(date: .omitted, time: .shortened)
        let unit = entry.characterCount == 1 ? "character" : "characters"
        return "\(language) · \(time) · \(entry.characterCount) \(unit)"
    }

    @objc private func correctLastClicked() {
        guard let lastTranscript else {
            NSSound.beep()
            return
        }

        let heardField = NSTextField(string: lastTranscript.text)
        heardField.placeholderString = "Word or phrase Balss misheard"
        let replacementField = NSTextField(string: "")
        replacementField.placeholderString = "What Balss should use next time"

        let grid = NSGridView(views: [
            [NSTextField(labelWithString: "Misheard:"), heardField],
            [NSTextField(labelWithString: "Replace with:"), replacementField],
        ])
        grid.rowSpacing = 8
        grid.columnSpacing = 10
        grid.column(at: 0).xPlacement = .trailing
        heardField.widthAnchor.constraint(equalToConstant: 340).isActive = true

        let languageName = lastTranscript.languageCode
            .flatMap { LanguageCatalog.language(for: $0)?.displayName }
            ?? "all languages"
        let alert = NSAlert()
        alert.messageText = "Teach Balss a correction"
        alert.informativeText = """
        Shorten “Misheard” to the recurring word or phrase. This \(languageName) \
        correction affects future dictations; it does not edit text already inserted.
        """
        alert.accessoryView = grid
        alert.addButton(withTitle: "Learn")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = heardField

        NSApp.activate(ignoringOtherApps: true)
        heardField.selectText(nil)
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        let draft = CorrectionDraft(
            heard: heardField.stringValue,
            replacement: replacementField.stringValue,
            languageCode: lastTranscript.languageCode
        )
        let save = onCorrection
        Task { [weak self] in
            do {
                try await save(draft)
                self?.showTemporaryState("✓ correction learned")
            } catch {
                let errorAlert = NSAlert(error: error)
                errorAlert.runModal()
            }
        }
    }

    @objc private func openCorrectionsClicked() {
        NSWorkspace.shared.open(correctionsFileURL)
    }

    @objc private func languageClicked(_ sender: NSMenuItem) {
        guard let code = sender.representedObject as? String else { return }

        if monitoredCodes.contains(code) {
            guard monitoredCodes.count > 1 else {
                NSSound.beep()
                return
            }
            monitoredCodes.remove(code)
        } else {
            monitoredCodes.insert(code)
        }

        for (code, item) in languageItems {
            item.state = monitoredCodes.contains(code) ? .on : .off
        }
        monitoredLanguagesItem.title = "Monitored languages (\(monitoredCodes.count))"
        onLanguagesChanged(monitoredCodes.sorted())
    }

    @objc private func dictationHotkeyClicked(_ sender: NSMenuItem) {
        guard let index = sender.representedObject as? Int,
              DictationHotkey.menuPresets.indices.contains(index)
        else { return }
        applyDictationHotkey(DictationHotkey.menuPresets[index])
    }

    @objc private func recordDictationHotkeyClicked() {
        guard let hotkey = DictationKeyRecorder.record() else { return }
        applyDictationHotkey(hotkey)
    }

    private func applyDictationHotkey(_ hotkey: DictationHotkey) {
        guard hotkey != dictationHotkey else { return }

        do {
            try onDictationHotkeyChanged(hotkey)
        } catch {
            NSAlert(error: error).runModal()
            return
        }

        dictationHotkey = hotkey
        dictationKeyItem.title = "Dictation key: \(hotkey.displayName)"
        refreshHotkeyMenu()
        setRecording(false)
        showTemporaryState("✓ dictation key: \(hotkey.displayName)")
    }

    private func refreshHotkeyMenu() {
        if let recordedHotkeyItem {
            hotkeyMenu.removeItem(recordedHotkeyItem)
            self.recordedHotkeyItem = nil
        }

        for (candidate, item) in hotkeyItems {
            item.state = candidate == dictationHotkey ? .on : .off
        }
        if !DictationHotkey.menuPresets.contains(dictationHotkey) {
            let item = NSMenuItem(
                title: "Recorded: \(dictationHotkey.displayName)",
                action: nil,
                keyEquivalent: ""
            )
            item.state = .on
            item.isEnabled = false
            hotkeyMenu.insertItem(item, at: 0)
            recordedHotkeyItem = item
        }
    }

    private func showTemporaryState(_ title: String) {
        stateLabel.title = title
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            guard let self, self.stateLabel.title == title else { return }
            self.stateLabel.title = Self.idleTitle(for: self.dictationHotkey)
        }
    }

    private static func lastLanguageTitle(_ code: String?) -> String {
        guard let code else { return "last language: none yet" }
        let name = LanguageCatalog.language(for: code)?.displayName ?? code.uppercased()
        return "last language: \(name) (\(code))"
    }

    private static func idleTitle(for hotkey: DictationHotkey) -> String {
        "idle · hold \(hotkey.displayName) to dictate"
    }
}
