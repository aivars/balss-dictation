import AppKit
import ApplicationServices
import CoreGraphics
import Foundation

/// Watches the configured dictation key and emits press/release edges.
/// Requires Accessibility permission. If the tap fails to register, callers
/// will see an error from `start()`.
final class HotkeyMonitor {
    enum Event: Equatable { case pressed, released }
    enum HotkeyError: Error { case tapCreateFailed }

    private var hotkey: DictationHotkey
    private let debug: Bool
    private var onEvent: ((Event) -> Void)?
    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var isPressed = false
    private var ignoresEventsUntilRelease = false

    init(hotkey: DictationHotkey = .default, debug: Bool = false) {
        self.hotkey = hotkey
        self.debug = debug
    }

    func update(hotkey: DictationHotkey) {
        if isPressed {
            isPressed = false
            onEvent?(.released)
        }
        ignoresEventsUntilRelease = false
        self.hotkey = hotkey
    }

    func start(onEvent: @escaping (Event) -> Void) throws {
        self.onEvent = onEvent

        let promptKey = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let trusted = AXIsProcessTrustedWithOptions([promptKey: true] as CFDictionary)
        if !trusted {
            FileHandle.standardError.write(Data(
                "accessibility not granted — system prompt opened. Grant access, then quit and relaunch Balss.\n".utf8
            ))
            throw HotkeyError.tapCreateFailed
        }

        let mask: CGEventMask =
            (1 << CGEventType.flagsChanged.rawValue)
            | (1 << CGEventType.keyDown.rawValue)
            | (1 << CGEventType.keyUp.rawValue)
        let userInfo = Unmanaged.passUnretained(self).toOpaque()

        // .cgSessionEventTap is the right level for an accessibility-granted
        // user process (.cghidEventTap requires root).
        guard
            let tap = CGEvent.tapCreate(
                tap: .cgSessionEventTap,
                place: .headInsertEventTap,
                options: .defaultTap,
                eventsOfInterest: mask,
                callback: hotkeyCallback,
                userInfo: userInfo
            )
        else {
            throw HotkeyError.tapCreateFailed
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        self.tap = tap
        self.runLoopSource = source
    }

    func stop() {
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        tap = nil
        runLoopSource = nil
        onEvent = nil
    }

    @discardableResult
    func handle(type: CGEventType, event: CGEvent) -> Event? {
        if debug {
            let flags = event.flags
            let keycode = event.getIntegerValueField(.keyboardEventKeycode)
            FileHandle.standardError.write(
                Data(
                    "  [debug] type=\(type.rawValue) keycode=\(keycode) flags=\(String(flags.rawValue, radix: 16))\n"
                        .utf8
                ))
        }
        guard let pressed = pressedState(type: type, event: event) else { return nil }
        if ignoresEventsUntilRelease {
            if !pressed {
                ignoresEventsUntilRelease = false
            }
            return nil
        }
        guard pressed != isPressed else { return nil }
        isPressed = pressed
        let result: Event = pressed ? .pressed : .released
        onEvent?(result)
        return result
    }

    func pressedState(type: CGEventType, event: CGEvent) -> Bool? {
        if hotkey == .fn {
            guard type == .flagsChanged else { return nil }
            return event.flags.contains(.maskSecondaryFn)
        }

        guard let keyCode = hotkey.keyCode else { return nil }
        let eventKeyCode = CGKeyCode(
            event.getIntegerValueField(.keyboardEventKeycode)
        )
        guard eventKeyCode == keyCode else { return nil }

        if hotkey.isModifierOnly {
            guard type == .flagsChanged else { return nil }
            return hotkey.isPressed(in: event.flags)
        }

        switch type {
        case .keyDown: return true
        case .keyUp: return false
        default: return nil
        }
    }

    func shouldConsume(type: CGEventType, event: CGEvent) -> Bool {
        !hotkey.isModifierOnly && pressedState(type: type, event: event) != nil
    }

    /// Recover when Secure Input or a slow callback makes macOS disable the
    /// event tap. End an in-flight hold through the normal release path so a
    /// recording cannot remain stuck after the missed events.
    @discardableResult
    func handleTapDisabled(_ type: CGEventType) -> Event? {
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: true)
        }
        let reason = type == .tapDisabledByUserInput ? "secure input" : "timeout"
        FileHandle.standardError.write(Data(
            "hotkey tap disabled by macOS (\(reason)); re-enabled\n".utf8
        ))

        guard isPressed else { return nil }
        isPressed = false
        // Ignore key-repeat or modifier events that still report the old key
        // as held. Resume only after observing its physical release.
        ignoresEventsUntilRelease = true
        onEvent?(.released)
        return .released
    }
}

private func hotkeyCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let userInfo else { return Unmanaged.passUnretained(event) }
    let monitor = Unmanaged<HotkeyMonitor>.fromOpaque(userInfo).takeUnretainedValue()

    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        // Keep recovery ordered with ordinary hotkey edges, which are also
        // delivered on the main queue below.
        DispatchQueue.main.async {
            monitor.handleTapDisabled(type)
        }
        return Unmanaged.passUnretained(event)
    }

    let shouldConsume = monitor.shouldConsume(type: type, event: event)
    let copy = event.copy()
    DispatchQueue.main.async {
        if let copy {
            monitor.handle(type: type, event: copy)
        }
    }
    return shouldConsume ? nil : Unmanaged.passUnretained(event)
}
