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
    private let modelID: String
    private let onLanguagesChanged: ([String]) -> Void
    private var monitoredCodes: Set<String>
    private var languageItems: [String: NSMenuItem] = [:]

    init(
        modelID: String,
        monitoredLanguages: [String],
        lastLanguage: String?,
        availableLanguages: [SpeechLanguage],
        onLanguagesChanged: @escaping ([String]) -> Void
    ) {
        self.modelID = modelID
        self.monitoredCodes = Set(monitoredLanguages)
        self.onLanguagesChanged = onLanguagesChanged
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        let menu = NSMenu()
        menu.autoenablesItems = false

        stateLabel = NSMenuItem(title: "idle · hold fn to dictate", action: nil, keyEquivalent: "")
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

        menu.addItem(.separator())

        let quit = NSMenuItem(
            title: "Quit parrot",
            action: #selector(quitClicked),
            keyEquivalent: "q"
        )
        quit.target = self
        menu.addItem(quit)

        statusItem.menu = menu
        configureButton(recording: false)
    }

    func setRecording(_ recording: Bool) {
        stateLabel.title = recording ? "● recording" : "idle · hold fn to dictate"
    }

    func setTranscribing() {
        stateLabel.title = "transcribing…"
    }

    func setLastLanguage(_ code: String?) {
        lastLanguageLabel.title = Self.lastLanguageTitle(code)
    }

    private func configureButton(recording: Bool) {
        guard let button = statusItem.button else { return }
        let image = Self.birdImage()
        image?.isTemplate = true
        button.image = image
    }

    // Inlined Lucide bird SVG. Keeping it in source means the executable has
    // no separate resource bundle to install alongside it — true single-binary.
    private static let birdSVG = """
    <svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" \
    viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" \
    stroke-linecap="round" stroke-linejoin="round">\
    <path d="M16 7h.01"/>\
    <path d="M3.4 18H12a8 8 0 0 0 8-8V7a4 4 0 0 0-7.28-2.3L2 20"/>\
    <path d="m20 7 2 .5-2 .5"/>\
    <path d="M10 18v3"/>\
    <path d="M14 17.75V21"/>\
    <path d="M7 18a6 6 0 0 0 3.84-10.61"/>\
    </svg>
    """

    private static func birdImage() -> NSImage? {
        guard let data = birdSVG.data(using: .utf8),
              let image = NSImage(data: data)
        else { return nil }
        // Menu-bar status icons are nominally 18pt tall; size the SVG to match.
        image.size = NSSize(width: 16, height: 16)
        return image
    }

    @objc private func quitClicked() {
        NSApp.terminate(nil)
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

    private static func lastLanguageTitle(_ code: String?) -> String {
        guard let code else { return "last language: none yet" }
        let name = LanguageCatalog.language(for: code)?.displayName ?? code.uppercased()
        return "last language: \(name) (\(code))"
    }
}
