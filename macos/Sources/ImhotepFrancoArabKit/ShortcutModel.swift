import AppKit
import Carbon.HIToolbox
import Foundation

/// Modifier keys supported for double-press triggers.
public enum ModifierTrigger: String, Codable, CaseIterable, Equatable, Sendable {
    case leftShift
    case rightShift
    case leftOption
    case rightOption
    case leftCommand
    case rightCommand
    case leftControl
    case rightControl

    public var keyCode: UInt16 {
        switch self {
        case .leftShift: return UInt16(kVK_Shift)
        case .rightShift: return UInt16(kVK_RightShift)
        case .leftOption: return UInt16(kVK_Option)
        case .rightOption: return UInt16(kVK_RightOption)
        case .leftCommand: return UInt16(kVK_Command)
        case .rightCommand: return UInt16(kVK_RightCommand)
        case .leftControl: return UInt16(kVK_Control)
        case .rightControl: return UInt16(kVK_RightControl)
        }
    }

    public var cgFlag: CGEventFlags {
        switch self {
        case .leftShift, .rightShift: return .maskShift
        case .leftOption, .rightOption: return .maskAlternate
        case .leftCommand, .rightCommand: return .maskCommand
        case .leftControl, .rightControl: return .maskControl
        }
    }

    public var displayName: String {
        switch self {
        case .leftShift: return "⇧ Left Shift"
        case .rightShift: return "⇧ Right Shift"
        case .leftOption: return "⌥ Left Option"
        case .rightOption: return "⌥ Right Option"
        case .leftCommand: return "⌘ Left Command"
        case .rightCommand: return "⌘ Right Command"
        case .leftControl: return "⌃ Left Control"
        case .rightControl: return "⌃ Right Control"
        }
    }

    public static func from(keyCode: UInt16) -> ModifierTrigger? {
        allCases.first { $0.keyCode == keyCode }
    }
}

/// User-configurable global toggle shortcut: supports both key combinations and double-press modifiers.
public enum ToggleShortcut: Codable, Equatable, Sendable {
    case combo(keyCode: UInt16, modifiersRaw: UInt64)
    case doublePress(modifier: ModifierTrigger, maxIntervalMs: Int)

    /// Sensible default: Double-tap Right Shift (zero conflict with macOS shortcuts).
    public static let defaultShortcut: ToggleShortcut = .doublePress(modifier: .rightShift, maxIntervalMs: 360)

    public var displayString: String {
        switch self {
        case let .doublePress(modifier, _):
            return "2× \(modifier.displayName)"
        case let .combo(keyCode, modifiersRaw):
            let flags = CGEventFlags(rawValue: modifiersRaw)
            var parts: [String] = []
            if flags.contains(.maskControl) { parts.append("⌃") }
            if flags.contains(.maskAlternate) { parts.append("⌥") }
            if flags.contains(.maskShift) { parts.append("⇧") }
            if flags.contains(.maskCommand) { parts.append("⌘") }
            parts.append(KeyCodeFormatter.name(for: keyCode))
            return parts.joined(separator: " ")
        }
    }

    private static let defaultsKey = "ImhotepFrancoArab.ToggleShortcut"

    public static func load() -> ToggleShortcut {
        guard let data = UserDefaults.standard.data(forKey: defaultsKey),
              let decoded = try? JSONDecoder().decode(ToggleShortcut.self, from: data)
        else {
            return .defaultShortcut
        }
        return decoded
    }

    public func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.defaultsKey)
        }
    }
}

public enum KeyCodeFormatter {
    public static func name(for keyCode: UInt16) -> String {
        switch Int(keyCode) {
        case kVK_Space: return "Space"
        case kVK_Return: return "Return"
        case kVK_Tab: return "Tab"
        case kVK_Escape: return "Esc"
        case kVK_Delete: return "Delete"
        case kVK_ANSI_A: return "A"
        case kVK_ANSI_B: return "B"
        case kVK_ANSI_C: return "C"
        case kVK_ANSI_D: return "D"
        case kVK_ANSI_E: return "E"
        case kVK_ANSI_F: return "F"
        case kVK_ANSI_G: return "G"
        case kVK_ANSI_H: return "H"
        case kVK_ANSI_I: return "I"
        case kVK_ANSI_J: return "J"
        case kVK_ANSI_K: return "K"
        case kVK_ANSI_L: return "L"
        case kVK_ANSI_M: return "M"
        case kVK_ANSI_N: return "N"
        case kVK_ANSI_O: return "O"
        case kVK_ANSI_P: return "P"
        case kVK_ANSI_Q: return "Q"
        case kVK_ANSI_R: return "R"
        case kVK_ANSI_S: return "S"
        case kVK_ANSI_T: return "T"
        case kVK_ANSI_U: return "U"
        case kVK_ANSI_V: return "V"
        case kVK_ANSI_W: return "W"
        case kVK_ANSI_X: return "X"
        case kVK_ANSI_Y: return "Y"
        case kVK_ANSI_Z: return "Z"
        case kVK_ANSI_0: return "0"
        case kVK_ANSI_1: return "1"
        case kVK_ANSI_2: return "2"
        case kVK_ANSI_3: return "3"
        case kVK_ANSI_4: return "4"
        case kVK_ANSI_5: return "5"
        case kVK_ANSI_6: return "6"
        case kVK_ANSI_7: return "7"
        case kVK_ANSI_8: return "8"
        case kVK_ANSI_9: return "9"
        case kVK_ANSI_Grave: return "`"
        case kVK_F1: return "F1"
        case kVK_F2: return "F2"
        case kVK_F3: return "F3"
        case kVK_F4: return "F4"
        case kVK_F5: return "F5"
        case kVK_F6: return "F6"
        case kVK_F7: return "F7"
        case kVK_F8: return "F8"
        case kVK_F9: return "F9"
        case kVK_F10: return "F10"
        case kVK_F11: return "F11"
        case kVK_F12: return "F12"
        default: return "Key(\(keyCode))"
        }
    }
}
