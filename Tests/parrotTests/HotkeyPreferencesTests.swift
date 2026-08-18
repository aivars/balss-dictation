import AppKit
import CoreGraphics
import Foundation
import Testing
@testable import parrot

@Test
func hotkeyPreferenceRoundTrips() throws {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("balss-hotkey-tests-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: directory) }
    let store = HotkeyPreferencesStore(
        fileURL: directory.appendingPathComponent("hotkey.json")
    )

    let expected = HotkeyPreferences(dictationHotkey: .f18)
    try store.save(expected)

    #expect(try store.load() == expected)
}

@Test
func recordedHotkeyRoundTrips() throws {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("balss-recorded-hotkey-tests-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: directory) }
    let store = HotkeyPreferencesStore(
        fileURL: directory.appendingPathComponent("hotkey.json")
    )
    let expected = HotkeyPreferences(
        dictationHotkey: .recorded(keyCode: 0, suggestedName: "a")
    )

    try store.save(expected)

    #expect(try store.load() == expected)
    #expect(expected.dictationHotkey.displayName == "A")
}

@Test
func legacyHotkeyPreferenceStillLoads() throws {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("balss-legacy-hotkey-tests-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: directory) }
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let fileURL = directory.appendingPathComponent("hotkey.json")
    try Data(#"{"dictationHotkey":"rightOption"}"#.utf8).write(to: fileURL)

    #expect(try HotkeyPreferencesStore(fileURL: fileURL).load().dictationHotkey == .rightOption)
}

@Test
func missingHotkeyPreferenceUsesFn() throws {
    let fileURL = FileManager.default.temporaryDirectory
        .appendingPathComponent("missing-balss-hotkey-\(UUID().uuidString).json")
    let store = HotkeyPreferencesStore(fileURL: fileURL)

    #expect(try store.load().dictationHotkey == .fn)
}

@Test
func configurableHotkeysHaveStableNamesAndCodes() {
    #expect(DictationHotkey.f18.displayName == "F18")
    #expect(DictationHotkey.f18.keyCode == 79)
    #expect(DictationHotkey.rightShift.displayName == "Right Shift")
    #expect(DictationHotkey.rightOption.displayName == "Right Option")
    #expect(DictationHotkey.rightControl.displayName == "Right Control")
    #expect(DictationHotkey.presets.count == 12)
    #expect(DictationHotkey.menuPresets.map(\.displayName) == [
        "Fn", "Right Shift", "Right Option", "Right Control",
    ])
}

@Test
func fKeyMonitorUsesKeyDownAndKeyUpEdges() throws {
    let monitor = HotkeyMonitor(hotkey: .f18)
    let source = CGEventSource(stateID: .combinedSessionState)
    let down = try #require(CGEvent(
        keyboardEventSource: source,
        virtualKey: 79,
        keyDown: true
    ))
    let up = try #require(CGEvent(
        keyboardEventSource: source,
        virtualKey: 79,
        keyDown: false
    ))

    #expect(monitor.pressedState(type: .keyDown, event: down) == true)
    #expect(monitor.pressedState(type: .keyUp, event: up) == false)
    #expect(monitor.pressedState(type: .keyDown, event: down.copy()!) == true)
}

@Test
func fnMonitorStillUsesModifierFlags() throws {
    let monitor = HotkeyMonitor(hotkey: .fn)
    let event = try #require(CGEvent(source: nil))
    event.flags = .maskSecondaryFn

    #expect(monitor.pressedState(type: .flagsChanged, event: event) == true)
    event.flags = []
    #expect(monitor.pressedState(type: .flagsChanged, event: event) == false)
}

@Test(arguments: [
    (DictationHotkey.rightShift, CGEventFlags.maskShift),
    (DictationHotkey.rightOption, CGEventFlags.maskAlternate),
    (DictationHotkey.rightControl, CGEventFlags.maskControl),
])
func rightModifierMonitorUsesKeyCodeAndFlags(
    hotkey: DictationHotkey,
    flag: CGEventFlags
) throws {
    let keyCode = try #require(hotkey.keyCode)
    let source = CGEventSource(stateID: .combinedSessionState)
    let event = try #require(CGEvent(
        keyboardEventSource: source,
        virtualKey: keyCode,
        keyDown: true
    ))
    let monitor = HotkeyMonitor(hotkey: hotkey)

    event.flags = flag
    #expect(monitor.pressedState(type: .flagsChanged, event: event) == true)
    event.flags = []
    #expect(monitor.pressedState(type: .flagsChanged, event: event) == false)
}

@Test
func recordedNonModifierKeyIsMonitoredAndReserved() throws {
    let hotkey = DictationHotkey.recorded(keyCode: 0, suggestedName: "a")
    let monitor = HotkeyMonitor(hotkey: hotkey)
    let source = CGEventSource(stateID: .combinedSessionState)
    let down = try #require(CGEvent(
        keyboardEventSource: source,
        virtualKey: 0,
        keyDown: true
    ))
    let up = try #require(CGEvent(
        keyboardEventSource: source,
        virtualKey: 0,
        keyDown: false
    ))

    #expect(monitor.pressedState(type: .keyDown, event: down) == true)
    #expect(monitor.pressedState(type: .keyUp, event: up) == false)
    #expect(monitor.shouldConsume(type: .keyDown, event: down))
    #expect(monitor.shouldConsume(type: .keyUp, event: up))
}

@Test
func disabledTapEndsAnInFlightHotkeyHold() throws {
    let monitor = HotkeyMonitor(hotkey: .f18)
    let down = try #require(CGEvent(
        keyboardEventSource: nil,
        virtualKey: 79,
        keyDown: true
    ))
    let up = try #require(CGEvent(
        keyboardEventSource: nil,
        virtualKey: 79,
        keyDown: false
    ))

    #expect(monitor.handle(type: .keyDown, event: down) == .pressed)

    #expect(monitor.handleTapDisabled(.tapDisabledByTimeout) == .released)
    #expect(monitor.handleTapDisabled(.tapDisabledByTimeout) == nil)
    #expect(monitor.handle(type: .keyDown, event: down) == nil)
    #expect(monitor.handle(type: .keyUp, event: up) == nil)
    #expect(monitor.handle(type: .keyDown, event: down) == .pressed)
}

@Test
func disabledTapWithNoActiveHoldNeedsNoSyntheticRelease() {
    let monitor = HotkeyMonitor(hotkey: .rightOption)

    #expect(monitor.handleTapDisabled(.tapDisabledByUserInput) == nil)
}

@MainActor
@Test
func recorderCapturesRightShiftPressButNotRelease() throws {
    let rightShiftKeyCode = try #require(DictationHotkey.rightShift.keyCode)
    let down = try #require(NSEvent.keyEvent(
        with: .flagsChanged,
        location: .zero,
        modifierFlags: .shift,
        timestamp: 0,
        windowNumber: 0,
        context: nil,
        characters: "",
        charactersIgnoringModifiers: "",
        isARepeat: false,
        keyCode: UInt16(rightShiftKeyCode)
    ))
    let up = try #require(NSEvent.keyEvent(
        with: .flagsChanged,
        location: .zero,
        modifierFlags: [],
        timestamp: 0,
        windowNumber: 0,
        context: nil,
        characters: "",
        charactersIgnoringModifiers: "",
        isARepeat: false,
        keyCode: UInt16(rightShiftKeyCode)
    ))

    #expect(DictationKeyRecorder.capturedHotkey(from: down) == .rightShift)
    #expect(DictationKeyRecorder.capturedHotkey(from: up) == nil)
}

@MainActor
@Test
func recorderCapturesAndNamesAnOrdinaryPhysicalKey() throws {
    let event = try #require(NSEvent.keyEvent(
        with: .keyDown,
        location: .zero,
        modifierFlags: [],
        timestamp: 0,
        windowNumber: 0,
        context: nil,
        characters: "a",
        charactersIgnoringModifiers: "a",
        isARepeat: false,
        keyCode: 0
    ))

    let hotkey = try #require(DictationKeyRecorder.capturedHotkey(from: event))
    #expect(hotkey.displayName == "A")
    #expect(hotkey.keyCode == 0)
}
