import Carbon.HIToolbox
import CoreGraphics
import Foundation

struct DictationHotkey: Codable, Hashable, Sendable {
    enum Modifier: String, Codable, Hashable, Sendable {
        case function
        case shift
        case control
        case option
        case command

        var eventFlag: CGEventFlags {
            switch self {
            case .function: return .maskSecondaryFn
            case .shift: return .maskShift
            case .control: return .maskControl
            case .option: return .maskAlternate
            case .command: return .maskCommand
            }
        }
    }

    private let storedKeyCode: UInt16?
    let displayName: String
    let modifier: Modifier?

    private init(
        keyCode: CGKeyCode?,
        displayName: String,
        modifier: Modifier? = nil
    ) {
        storedKeyCode = keyCode
        self.displayName = displayName
        self.modifier = modifier
    }

    static let fn = DictationHotkey(
        keyCode: nil,
        displayName: "Fn",
        modifier: .function
    )
    static let f13 = key(kVK_F13, "F13")
    static let f14 = key(kVK_F14, "F14")
    static let f15 = key(kVK_F15, "F15")
    static let f16 = key(kVK_F16, "F16")
    static let f17 = key(kVK_F17, "F17")
    static let f18 = key(kVK_F18, "F18")
    static let f19 = key(kVK_F19, "F19")
    static let f20 = key(kVK_F20, "F20")
    static let rightShift = key(kVK_RightShift, "Right Shift", modifier: .shift)
    static let rightOption = key(kVK_RightOption, "Right Option", modifier: .option)
    static let rightControl = key(kVK_RightControl, "Right Control", modifier: .control)

    static let presets: [DictationHotkey] = [
        .fn,
        .f13, .f14, .f15, .f16, .f17, .f18, .f19, .f20,
        .rightShift, .rightOption, .rightControl,
    ]
    static let menuPresets: [DictationHotkey] = [
        .fn, .rightShift, .rightOption, .rightControl,
    ]
    static let `default`: DictationHotkey = .fn

    var keyCode: CGKeyCode? { storedKeyCode }
    var usesFnModifier: Bool { self == .fn }
    var isModifierOnly: Bool { modifier != nil }

    func isPressed(in flags: CGEventFlags) -> Bool {
        guard let modifier else { return false }
        return flags.contains(modifier.eventFlag)
    }

    /// Creates a stable, layout-friendly description of a physical key. Known
    /// keys are normalized so a recorded preset compares equal to its menu item.
    static func recorded(
        keyCode: CGKeyCode,
        suggestedName: String? = nil
    ) -> DictationHotkey {
        if keyCode == CGKeyCode(kVK_Function) {
            return .fn
        }
        if let known = knownKey(keyCode) {
            return known
        }

        let trimmed = suggestedName?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let name: String
        if let trimmed, !trimmed.isEmpty {
            name = trimmed.count == 1 ? trimmed.uppercased() : trimmed
        } else {
            name = "Key \(keyCode)"
        }
        return key(keyCode, name, modifier: modifier(for: keyCode))
    }

    private static func key(
        _ keyCode: Int,
        _ displayName: String,
        modifier: Modifier? = nil
    ) -> DictationHotkey {
        key(CGKeyCode(keyCode), displayName, modifier: modifier)
    }

    private static func key(
        _ keyCode: CGKeyCode,
        _ displayName: String,
        modifier: Modifier? = nil
    ) -> DictationHotkey {
        DictationHotkey(
            keyCode: keyCode,
            displayName: displayName,
            modifier: modifier
        )
    }

    private static func knownKey(_ keyCode: CGKeyCode) -> DictationHotkey? {
        if let preset = presets.first(where: { $0.keyCode == keyCode }) {
            return preset
        }

        let name: String
        switch Int(keyCode) {
        case kVK_Shift: return key(keyCode, "Left Shift", modifier: .shift)
        case kVK_Option: return key(keyCode, "Left Option", modifier: .option)
        case kVK_Control: return key(keyCode, "Left Control", modifier: .control)
        case kVK_Command: return key(keyCode, "Left Command", modifier: .command)
        case kVK_RightCommand: return key(keyCode, "Right Command", modifier: .command)
        case kVK_Return: name = "Return"
        case kVK_Tab: name = "Tab"
        case kVK_Space: name = "Space"
        case kVK_Delete: name = "Delete"
        case kVK_ForwardDelete: name = "Forward Delete"
        case kVK_Home: name = "Home"
        case kVK_End: name = "End"
        case kVK_PageUp: name = "Page Up"
        case kVK_PageDown: name = "Page Down"
        case kVK_LeftArrow: name = "Left Arrow"
        case kVK_RightArrow: name = "Right Arrow"
        case kVK_UpArrow: name = "Up Arrow"
        case kVK_DownArrow: name = "Down Arrow"
        case kVK_Help: name = "Help"
        case kVK_F1: name = "F1"
        case kVK_F2: name = "F2"
        case kVK_F3: name = "F3"
        case kVK_F4: name = "F4"
        case kVK_F5: name = "F5"
        case kVK_F6: name = "F6"
        case kVK_F7: name = "F7"
        case kVK_F8: name = "F8"
        case kVK_F9: name = "F9"
        case kVK_F10: name = "F10"
        case kVK_F11: name = "F11"
        case kVK_F12: name = "F12"
        default: return nil
        }
        return key(keyCode, name)
    }

    private static func modifier(for keyCode: CGKeyCode) -> Modifier? {
        switch Int(keyCode) {
        case kVK_Function: return .function
        case kVK_Shift, kVK_RightShift: return .shift
        case kVK_Control, kVK_RightControl: return .control
        case kVK_Option, kVK_RightOption: return .option
        case kVK_Command, kVK_RightCommand: return .command
        default: return nil
        }
    }

    private static func legacyPreset(named name: String) -> DictationHotkey? {
        switch name {
        case "fn": return .fn
        case "f13": return .f13
        case "f14": return .f14
        case "f15": return .f15
        case "f16": return .f16
        case "f17": return .f17
        case "f18": return .f18
        case "f19": return .f19
        case "f20": return .f20
        case "rightShift": return .rightShift
        case "rightOption": return .rightOption
        case "rightControl": return .rightControl
        default: return nil
        }
    }

    private var legacyName: String? {
        let pairs: [(String, DictationHotkey)] = [
            ("fn", .fn),
            ("f13", .f13), ("f14", .f14), ("f15", .f15), ("f16", .f16),
            ("f17", .f17), ("f18", .f18), ("f19", .f19), ("f20", .f20),
            ("rightShift", .rightShift),
            ("rightOption", .rightOption),
            ("rightControl", .rightControl),
        ]
        return pairs.first(where: { $0.1 == self })?.0
    }

    private enum CodingKeys: String, CodingKey {
        case keyCode
        case displayName
        case modifier
    }

    init(from decoder: Decoder) throws {
        if let container = try? decoder.singleValueContainer(),
           let legacyName = try? container.decode(String.self),
           let legacy = Self.legacyPreset(named: legacyName)
        {
            self = legacy
            return
        }

        let container = try decoder.container(keyedBy: CodingKeys.self)
        let keyCode = try container.decode(UInt16.self, forKey: .keyCode)
        let displayName = try container.decode(String.self, forKey: .displayName)
        let modifier = try container.decodeIfPresent(Modifier.self, forKey: .modifier)
        self.init(
            keyCode: CGKeyCode(keyCode),
            displayName: displayName,
            modifier: modifier
        )
    }

    func encode(to encoder: Encoder) throws {
        if let legacyName {
            var container = encoder.singleValueContainer()
            try container.encode(legacyName)
            return
        }

        guard let storedKeyCode else {
            throw EncodingError.invalidValue(
                self,
                EncodingError.Context(
                    codingPath: encoder.codingPath,
                    debugDescription: "Only Fn may omit a key code."
                )
            )
        }
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(storedKeyCode, forKey: .keyCode)
        try container.encode(displayName, forKey: .displayName)
        try container.encodeIfPresent(modifier, forKey: .modifier)
    }
}

struct HotkeyPreferences: Codable, Equatable, Sendable {
    var dictationHotkey: DictationHotkey

    static let `default` = HotkeyPreferences(dictationHotkey: .default)
}

final class HotkeyPreferencesStore {
    let fileURL: URL

    init(fileURL: URL = HotkeyPreferencesStore.defaultURL) {
        self.fileURL = fileURL
    }

    func load() throws -> HotkeyPreferences {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return .default
        }
        let data = try Data(contentsOf: fileURL)
        return try JSONDecoder().decode(HotkeyPreferences.self, from: data)
    }

    func save(_ preferences: HotkeyPreferences) throws {
        try PrivateStorage.preparePrivateDirectory(fileURL.deletingLastPathComponent())
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(preferences).write(to: fileURL, options: .atomic)
        try PrivateStorage.secureExistingFile(fileURL)
    }

    static var defaultURL: URL {
        ProductIdentity.configurationDirectory
            .appendingPathComponent("hotkey.json")
    }
}
