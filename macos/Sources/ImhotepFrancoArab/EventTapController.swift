import AppKit
import ApplicationServices
import Carbon.HIToolbox
import Foundation
import ImhotepFrancoArabKit

/// Global macOS keystroke interceptor powered by `CGEventTap`.
///
/// - Watches for the user's custom toggle shortcut (key combo or double-press modifier) at all times.
/// - When Franco-Arab mode is active, buffers Latin/Franco characters, queries `CoreBridge` (<1ms),
///   drives `CandidatePanelController`, and injects committed Arabic/English Unicode text directly
///   into the focused application without touching the clipboard.
@MainActor
final class EventTapController {
    private let core: CoreBridge
    private let candidatePanel: CandidatePanelController
    private let toast = StatusToastController()
    private let detector: ShortcutDetector

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    private(set) var isActive: Bool = false
    var autoEnglishEnabled: Bool = true
    var isRecordingShortcut: Bool = false

    private var buffer: String = ""
    private var currentResult: SuggestionResult?
    private var selectedIndex: Int = 0
    private var isInjectingSyntheticEvent: Bool = false

    var onActiveStateChanged: ((Bool) -> Void)?

    init(core: CoreBridge, candidatePanel: CandidatePanelController, shortcut: ToggleShortcut) {
        self.core = core
        self.candidatePanel = candidatePanel
        self.detector = ShortcutDetector(shortcut: shortcut)

        self.candidatePanel.onSelectIndex = { [weak self] idx in
            guard let self else { return }
            self.selectedIndex = idx
            self.commitCurrentCandidate(appendSpace: true)
        }
    }

    func updateShortcut(_ shortcut: ToggleShortcut) {
        detector.shortcut = shortcut
        shortcut.save()
    }

    var currentShortcut: ToggleShortcut {
        detector.shortcut
    }

    func setActive(_ active: Bool, showToast: Bool = true) {
        guard isActive != active else { return }
        if !active && !buffer.isEmpty {
            // Flush any unfinished buffer as raw text when turning OFF
            let raw = buffer
            clearBuffer()
            injectUnicodeText(raw)
        }
        isActive = active
        onActiveStateChanged?(active)
        if showToast {
            toast.show(active: active)
        }
    }

    func toggleActive() {
        setActive(!isActive, showToast: true)
    }

    @discardableResult
    func start() -> Bool {
        guard eventTap == nil else { return true }

        let mask: CGEventMask =
            (1 << CGEventType.keyDown.rawValue) |
            (1 << CGEventType.flagsChanged.rawValue) |
            (1 << CGEventType.leftMouseDown.rawValue)

        let refcon = Unmanaged.passUnretained(self).toOpaque()
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { proxy, type, event, refcon in
                guard let refcon else { return Unmanaged.passUnretained(event) }
                let controller = Unmanaged<EventTapController>.fromOpaque(refcon).takeUnretainedValue()
                return controller.handleTapCallback(proxy: proxy, type: type, event: event)
            },
            userInfo: refcon
        ) else {
            return false
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        self.eventTap = tap
        self.runLoopSource = source
        return true
    }

    func stop() {
        clearBuffer()
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        eventTap = nil
        runLoopSource = nil
    }

    // MARK: - CGEventTap Handler (runs on Main RunLoop)

    private func handleTapCallback(
        proxy: CGEventTapProxy,
        type: CGEventType,
        event: CGEvent
    ) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return Unmanaged.passUnretained(event)
        }

        // Never intercept our own synthetic injected Unicode events
        if isInjectingSyntheticEvent || event.getIntegerValueField(.eventSourceUserData) == Self.syntheticMarker {
            return Unmanaged.passUnretained(event)
        }

        // Pause interception while the user is recording a new shortcut in Settings
        if isRecordingShortcut {
            return Unmanaged.passUnretained(event)
        }

        if type == .leftMouseDown {
            if !buffer.isEmpty {
                commitCurrentCandidate(appendSpace: false)
            }
            return Unmanaged.passUnretained(event)
        }

        let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
        let flags = event.flags

        // 1. Check double-press modifier shortcut on flagsChanged
        if type == .flagsChanged {
            if detector.handleFlagsChanged(keyCode: keyCode, flags: flags) {
                toggleActive()
            }
            return Unmanaged.passUnretained(event)
        }

        guard type == .keyDown else {
            return Unmanaged.passUnretained(event)
        }

        // 2. Check key-combo toggle shortcut
        if detector.handleKeyDown(keyCode: keyCode, flags: flags) {
            toggleActive()
            return nil // Consume toggle shortcut
        }

        // 3. Pass through everything when Franco-Arab mode is OFF
        guard isActive else {
            return Unmanaged.passUnretained(event)
        }

        // 4. Pass through system shortcuts (Command / Control combinations)
        if flags.contains(.maskCommand) || flags.contains(.maskControl) {
            if !buffer.isEmpty {
                commitCurrentCandidate(appendSpace: false)
            }
            return Unmanaged.passUnretained(event)
        }

        // 5. Handle navigation & commit keys while composing
        switch Int(keyCode) {
        case kVK_Escape:
            if !buffer.isEmpty {
                // Keep raw English/Franco for this word and continue normally
                let raw = buffer
                clearBuffer()
                injectUnicodeText(raw)
                return nil
            }
            return Unmanaged.passUnretained(event)

        case kVK_Space:
            if !buffer.isEmpty {
                commitCurrentCandidate(appendSpace: true)
                return nil
            }
            return Unmanaged.passUnretained(event)

        case kVK_Return, kVK_ANSI_KeypadEnter:
            if !buffer.isEmpty {
                commitCurrentCandidate(appendSpace: false)
                return nil
            }
            return Unmanaged.passUnretained(event)

        case kVK_Delete:
            if !buffer.isEmpty {
                buffer.removeLast()
                refreshCandidates()
                return nil
            }
            return Unmanaged.passUnretained(event)

        case kVK_DownArrow, kVK_Tab:
            if !buffer.isEmpty, let count = currentResult?.candidates.count, count > 0 {
                selectedIndex = (selectedIndex + 1) % count
                renderPanel()
                return nil
            }
            return Unmanaged.passUnretained(event)

        case kVK_UpArrow:
            if !buffer.isEmpty, let count = currentResult?.candidates.count, count > 0 {
                selectedIndex = (selectedIndex - 1 + count) % count
                renderPanel()
                return nil
            }
            return Unmanaged.passUnretained(event)

        default:
            break
        }

        // 6. Inspect typed character
        guard let chars = extractString(from: event), chars.count == 1, let ch = chars.first else {
            if !buffer.isEmpty {
                commitCurrentCandidate(appendSpace: false)
            }
            return Unmanaged.passUnretained(event)
        }

        if isFrancoBufferChar(ch) {
            buffer.append(ch)
            selectedIndex = 0
            refreshCandidates()
            return nil // Consume while composing in HUD
        }

        // Punctuation commits current buffer and appends punctuation
        if !buffer.isEmpty {
            let isArabicCommit = !(currentResult?.isEnglish ?? false && selectedIndex == 0)
            commitCurrentCandidate(appendSpace: false)
            let mappedPunct = mapPunctuation(ch, arabic: isArabicCommit)
            injectUnicodeText(mappedPunct)
            return nil
        }

        return Unmanaged.passUnretained(event)
    }

    // MARK: - Buffer & Candidate Management

    private func refreshCandidates() {
        if buffer.isEmpty {
            clearBuffer()
            return
        }

        var result = core.suggest(buffer, maxResults: 6)
        if !autoEnglishEnabled && result.isEnglish {
            // Strip auto-english override if user disabled Auto-English Detection
            let filtered = result.candidates.filter { $0.source != "english" }
            result = SuggestionResult(input: result.input, isEnglish: false, candidates: filtered)
        }

        currentResult = result
        selectedIndex = min(selectedIndex, max(0, result.candidates.count - 1))
        renderPanel()
    }

    private func renderPanel() {
        guard !buffer.isEmpty, let result = currentResult else {
            candidatePanel.hide()
            return
        }
        candidatePanel.update(buffer: buffer, result: result, selectedIndex: selectedIndex)
    }

    private func commitCurrentCandidate(appendSpace: Bool) {
        let raw = buffer
        let chosen = currentResult?.candidates[safe: selectedIndex]
        let textToInsert = chosen?.text ?? raw

        if let chosen, chosen.source != "english" {
            core.recordChoice(franco: raw, arabic: chosen.text)
        }

        clearBuffer()
        injectUnicodeText(appendSpace ? (textToInsert + " ") : textToInsert)
    }

    private func clearBuffer() {
        buffer = ""
        currentResult = nil
        selectedIndex = 0
        candidatePanel.hide()
    }

    // MARK: - Character Helpers & Unicode Injection

    private static let syntheticMarker: Int64 = 0x494D4854 // "IMHT"

    private func isFrancoBufferChar(_ ch: Character) -> Bool {
        if ch.isASCII && ch.isLetter { return true }
        // Franco digits and technical token characters (for URL/email/snake_case detection)
        if ch.isASCII && ch.isNumber { return true }
        if ch == "'" || ch == "_" || ch == "@" || ch == "/" || ch == ":" { return true }
        // Allow '.' inside buffer if buffer already started (e.g., domain.com)
        if ch == "." && !buffer.isEmpty { return true }
        return false
    }

    private func mapPunctuation(_ ch: Character, arabic: Bool) -> String {
        guard arabic else { return String(ch) }
        switch ch {
        case ",": return "،"
        case "?": return "؟"
        case ";": return "؛"
        default: return String(ch)
        }
    }

    private func extractString(from event: CGEvent) -> String? {
        var length = 0
        var chars = [UniChar](repeating: 0, count: 4)
        event.keyboardGetUnicodeString(maxStringLength: 4, actualStringLength: &length, unicodeString: &chars)
        guard length > 0 else { return nil }
        return String(utf16CodeUnits: chars, count: length)
    }

    private func injectUnicodeText(_ text: String) {
        guard !text.isEmpty else { return }
        let utf16 = Array(text.utf16)
        let source = CGEventSource(stateID: .hidSystemState)

        isInjectingSyntheticEvent = true
        defer { isInjectingSyntheticEvent = false }

        // Chunk into <= 16 UTF-16 code units per event (macOS CGEvent limit)
        let chunkSize = 16
        var offset = 0
        while offset < utf16.count {
            let end = min(offset + chunkSize, utf16.count)
            var slice = Array(utf16[offset..<end])

            if let down = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: true),
               let up = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: false) {
                down.setIntegerValueField(.eventSourceUserData, value: Self.syntheticMarker)
                up.setIntegerValueField(.eventSourceUserData, value: Self.syntheticMarker)
                down.keyboardSetUnicodeString(stringLength: slice.count, unicodeString: &slice)
                up.keyboardSetUnicodeString(stringLength: slice.count, unicodeString: &slice)
                down.post(tap: .cgAnnotatedSessionEventTap)
                up.post(tap: .cgAnnotatedSessionEventTap)
            }
            offset = end
        }
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
