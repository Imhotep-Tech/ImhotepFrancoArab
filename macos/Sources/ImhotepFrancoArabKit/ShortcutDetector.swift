import CoreGraphics
import Foundation

/// Pure state machine that detects both key-combination shortcuts and double-press modifier shortcuts.
/// Designed to be completely deterministic and unit-testable with injected timestamps.
public final class ShortcutDetector {
    public var shortcut: ToggleShortcut {
        didSet { reset() }
    }

    private enum DoubleTapState {
        case idle
        case firstDown(timestamp: TimeInterval)
        case firstUp(timestamp: TimeInterval)
        case secondDown(timestamp: TimeInterval)
    }

    private var state: DoubleTapState = .idle
    private static let relevantModifiers: CGEventFlags = [.maskShift, .maskControl, .maskAlternate, .maskCommand]

    public init(shortcut: ToggleShortcut) {
        self.shortcut = shortcut
    }

    public func reset() {
        state = .idle
    }

    /// Process a key-down event. Returns `true` if this event triggered the toggle shortcut.
    public func handleKeyDown(keyCode: UInt16, flags: CGEventFlags, now: TimeInterval = ProcessInfo.processInfo.systemUptime) -> Bool {
        // Any regular key press cancels an in-progress modifier double-tap (e.g., Shift+A)
        state = .idle

        guard case let .combo(targetCode, targetModsRaw) = shortcut else {
            return false
        }
        let targetMods = CGEventFlags(rawValue: targetModsRaw).intersection(Self.relevantModifiers)
        let actualMods = flags.intersection(Self.relevantModifiers)
        return keyCode == targetCode && actualMods == targetMods
    }

    /// Process a modifier flagsChanged event. Returns `true` if a double-press trigger completed.
    public func handleFlagsChanged(keyCode: UInt16, flags: CGEventFlags, now: TimeInterval = ProcessInfo.processInfo.systemUptime) -> Bool {
        guard case let .doublePress(modifier, maxIntervalMs) = shortcut else {
            return false
        }

        let maxInterval = Double(maxIntervalMs) / 1000.0
        let activeMods = flags.intersection(Self.relevantModifiers)

        // If a different modifier key was touched, cancel double-tap
        guard keyCode == modifier.keyCode else {
            state = .idle
            return false
        }

        let isTargetDown = activeMods.contains(modifier.cgFlag)
        let hasOtherModifiers = !activeMods.subtracting(modifier.cgFlag).isEmpty
        if hasOtherModifiers {
            state = .idle
            return false
        }

        switch state {
        case .idle:
            if isTargetDown {
                state = .firstDown(timestamp: now)
            }
            return false

        case let .firstDown(t0):
            if !isTargetDown {
                if now - t0 <= maxInterval {
                    state = .firstUp(timestamp: now)
                } else {
                    state = .idle
                }
            }
            return false

        case let .firstUp(t1):
            if isTargetDown {
                if now - t1 <= maxInterval {
                    state = .secondDown(timestamp: now)
                } else {
                    state = .firstDown(timestamp: now)
                }
            }
            return false

        case let .secondDown(t2):
            if !isTargetDown {
                state = .idle
                return (now - t2) <= maxInterval
            }
            return false
        }
    }
}
