import AppKit

@MainActor
public enum DictationKeyRecorder {
    private final class CaptureState {
        var hotkey: DictationHotkey?
    }

    public static func record() -> DictationHotkey? {
        let state = CaptureState()
        let capturedKeyLabel = NSTextField(labelWithString: "Press a key…")
        capturedKeyLabel.alignment = .center
        capturedKeyLabel.font = .systemFont(ofSize: 20, weight: .medium)
        capturedKeyLabel.textColor = .secondaryLabelColor
        capturedKeyLabel.widthAnchor.constraint(equalToConstant: 320).isActive = true
        capturedKeyLabel.heightAnchor.constraint(equalToConstant: 42).isActive = true

        let alert = NSAlert()
        alert.messageText = "Set the Balss dictation key"
        alert.informativeText = """
        Press the single physical key you want to hold while speaking. Escape cancels. \
        Balss reserves non-modifier keys globally while it is running.
        """
        alert.accessoryView = capturedKeyLabel
        alert.addButton(withTitle: "Cancel")

        let monitor = NSEvent.addLocalMonitorForEvents(
            matching: [.keyDown, .flagsChanged]
        ) { event in
            if event.type == .keyDown, event.keyCode == 53 {
                NSApp.stopModal(withCode: .cancel)
                return nil
            }
            guard let hotkey = capturedHotkey(from: event) else {
                return event
            }

            state.hotkey = hotkey
            capturedKeyLabel.stringValue = hotkey.displayName
            capturedKeyLabel.textColor = .labelColor
            NSApp.stopModal(withCode: .OK)
            return nil
        }
        defer {
            if let monitor {
                NSEvent.removeMonitor(monitor)
            }
        }

        NSApp.activate(ignoringOtherApps: true)
        _ = alert.runModal()
        return state.hotkey
    }

    public static func capturedHotkey(from event: NSEvent) -> DictationHotkey? {
        let suggestedName = event.type == .keyDown
            ? event.charactersIgnoringModifiers
            : nil
        let hotkey = DictationHotkey.recorded(
            keyCode: CGKeyCode(event.keyCode),
            suggestedName: suggestedName
        )

        switch event.type {
        case .keyDown:
            return hotkey.isModifierOnly ? nil : hotkey
        case .flagsChanged:
            guard hotkey.isModifierOnly,
                  modifierIsPressed(hotkey.modifier, in: event.modifierFlags)
            else { return nil }
            return hotkey
        default:
            return nil
        }
    }

    private static func modifierIsPressed(
        _ modifier: DictationHotkey.Modifier?,
        in flags: NSEvent.ModifierFlags
    ) -> Bool {
        switch modifier {
        case .function: return flags.contains(.function)
        case .shift: return flags.contains(.shift)
        case .control: return flags.contains(.control)
        case .option: return flags.contains(.option)
        case .command: return flags.contains(.command)
        case nil: return false
        }
    }
}
