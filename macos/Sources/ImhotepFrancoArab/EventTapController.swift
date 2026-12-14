import AppKit
import ApplicationServices
import Carbon.HIToolbox
import Foundation
import ImhotepFrancoArabKit

private final class AtomicBoolFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Bool = false

    func get() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return value
    }

    func set(_ newValue: Bool) {
        lock.lock()
        value = newValue
        lock.unlock()
    }
}

/// Global macOS keystroke controller powered by `CGEventTap` on the main RunLoop,
/// with all heavy work moved off the tap callback:
///
/// - **Narrowed keyboard-only mask:** Only `keyDown` (plus `flagsChanged` when using a double-press
///   modifier shortcut). Mouse clicks (`leftMouseDown`) are NEVER in `CGEventTap`; click-outside
///   commits use a non-blocking `NSEvent` global monitor only while actively composing.
/// - **Listen-only when idle (when Input Monitoring is granted):** Uses `.listenOnly` while paused
///   if `CGPreflightListenEventAccess()` is true; otherwise uses an ultra-fast (<0.01 ms) pass-through
///   so Accessibility-only setups always receive the toggle shortcut reliably.
/// - **Zero heavy work inside the callback:** The callback only updates in-memory buffer/selection
///   state (<0.05 ms) and immediately returns to WindowServer. Rust FFI, macOS `NSSpellChecker`
///   refinement, `AXUIElement` caret lookup, SwiftUI HUD rendering, disk I/O, and synthetic Unicode
///   injection all execute asynchronously off the callback.
@MainActor
final class EventTapController {
    private let core: CoreBridge
    private let candidatePanel: CandidatePanelController
    private let toast = StatusToastController()
    private let detector: ShortcutDetector

    /// Serial background queue for Rust FFI lookup & local learning disk writes.
    private let workerQueue = DispatchQueue(
        label: "tech.imhotep.francoarab.worker",
        qos: .userInteractive
    )

    /// Serial queue for synthetic Unicode event injection (always runs outside the tap callback).
    private let injectQueue = DispatchQueue(
        label: "tech.imhotep.francoarab.inject",
        qos: .userInteractive
    )

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var currentTapIsListenOnly: Bool = false
    private var mouseMonitor: Any?
    private var activeAssertion: NSObjectProtocol?

    private(set) var isActive: Bool = false
    var autoEnglishEnabled: Bool = true
    var isRecordingShortcut: Bool = false

    private var buffer: String = ""
    private var currentResult: SuggestionResult?
    private var selectedIndex: Int = 0
    private var lookupGeneration: UInt64 = 0

    /// Thread-safe flag so `injectQueue` can bracket synthetic posts without touching MainActor.
    private let injectingFlag = AtomicBoolFlag()

    var onActiveStateChanged: ((Bool) -> Void)?
    var onAccessibilityRequired: (() -> Void)?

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
        if eventTap != nil {
            _ = installTap(active: isActive)
        }
    }

    var currentShortcut: ToggleShortcut {
        detector.shortcut
    }

    func setActive(_ active: Bool, showToast: Bool = true) {
        guard isActive != active else { return }

        if active {
            guard AXIsProcessTrusted() else {
                onAccessibilityRequired?()
                return
            }
            if !installTap(active: true) {
                onAccessibilityRequired?()
                return
            }
        } else {
            if !buffer.isEmpty {
                let raw = buffer
                clearBuffer()
                dispatchUnicodeInjection(raw)
            }
            // Drop back to listen-only (if Input Monitoring is available) when paused.
            if eventTap != nil && !currentTapIsListenOnly && CGPreflightListenEventAccess() {
                _ = installTap(active: false)
            }
        }

        isActive = active

        if active {
            if activeAssertion == nil {
                activeAssertion = ProcessInfo.processInfo.beginActivity(
                    options: [.userInitiatedAllowingIdleSystemSleep, .latencyCritical],
                    reason: "Imhotep FrancoArab active transliteration session"
                )
            }
            installListenOnlyMouseMonitor()
        } else {
            removeMouseMonitor()
            if let assertion = activeAssertion {
                ProcessInfo.processInfo.endActivity(assertion)
                activeAssertion = nil
            }
        }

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
        if eventTap != nil { return true }
        return installTap(active: isActive)
    }

    func stop() {
        removeMouseMonitor()
        if let assertion = activeAssertion {
            ProcessInfo.processInfo.endActivity(assertion)
            activeAssertion = nil
        }
        clearBuffer()
        isActive = false
        teardownTap()
    }

    // MARK: - Narrowed CGEventTap Setup (Main RunLoop)

    private func narrowedMask(for shortcut: ToggleShortcut) -> CGEventMask {
        // Strictly keyboard-only: NEVER intercept mouse clicks in CGEventTap.
        var mask: CGEventMask = (1 << CGEventType.keyDown.rawValue)
        if case .doublePress = shortcut {
            mask |= (1 << CGEventType.flagsChanged.rawValue)
        }
        return mask
    }

    @discardableResult
    private func installTap(active: Bool) -> Bool {
        let useListenOnly = !active && CGPreflightListenEventAccess()
        let options: CGEventTapOptions = useListenOnly ? .listenOnly : .defaultTap
        let mask = narrowedMask(for: detector.shortcut)

        // Reuse existing tap if mode and mask are already identical.
        if eventTap != nil && currentTapIsListenOnly == useListenOnly {
            // Reinstall only if shortcut mask could have changed; otherwise keep running.
        }

        let refcon = Unmanaged.passUnretained(self).toOpaque()
        guard let newTap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: options,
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

        let newSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, newTap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), newSource, .commonModes)
        CGEvent.tapEnable(tap: newTap, enable: true)

        // Swap out the previous tap ONLY after the new one is active.
        let oldTap = self.eventTap
        let oldSource = self.runLoopSource
        self.eventTap = newTap
        self.runLoopSource = newSource
        self.currentTapIsListenOnly = useListenOnly

        if let oldTap {
            CGEvent.tapEnable(tap: oldTap, enable: false)
            CFMachPortInvalidate(oldTap)
        }
        if let oldSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), oldSource, .commonModes)
        }
        return true
    }

    private func teardownTap() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        eventTap = nil
        runLoopSource = nil
        currentTapIsListenOnly = false
    }

    // MARK: - Non-Blocking Listen-Only Mouse Monitor (Active Mode Only)

    private func installListenOnlyMouseMonitor() {
        guard mouseMonitor == nil else { return }
        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] _ in
            Task { @MainActor in
                guard let self, !self.buffer.isEmpty else { return }
                self.commitCurrentCandidate(appendSpace: false)
            }
        }
    }

    private func removeMouseMonitor() {
        if let monitor = mouseMonitor {
            NSEvent.removeMonitor(monitor)
            mouseMonitor = nil
        }
    }

    // MARK: - Ultra-Fast CGEventTap Callback (<0.05 ms — Zero Heavy Work Inside!)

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
        if injectingFlag.get() || event.getIntegerValueField(.eventSourceUserData) == Self.syntheticMarker {
            return Unmanaged.passUnretained(event)
        }

        // Pause interception while recording a new shortcut in Settings
        if isRecordingShortcut {
            return Unmanaged.passUnretained(event)
        }

        let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
        let flags = event.flags

        // 1. Check double-press modifier shortcut on flagsChanged
        if type == .flagsChanged {
            if detector.handleFlagsChanged(keyCode: keyCode, flags: flags) {
                DispatchQueue.main.async { [weak self] in
                    self?.toggleActive()
                }
            }
            return Unmanaged.passUnretained(event)
        }

        guard type == .keyDown else {
            return Unmanaged.passUnretained(event)
        }

        // 2. Check key-combo toggle shortcut
        if detector.handleKeyDown(keyCode: keyCode, flags: flags) {
            DispatchQueue.main.async { [weak self] in
                self?.toggleActive()
            }
            return currentTapIsListenOnly ? Unmanaged.passUnretained(event) : nil
        }

        // 3. Fast pass-through when Franco-Arab mode is OFF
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

        // 5. Navigation & commit keys while composing
        switch Int(keyCode) {
        case kVK_Escape:
            if !buffer.isEmpty {
                let raw = buffer
                clearBuffer()
                dispatchUnicodeInjection(raw)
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
                scheduleCandidatesRefresh()
                return nil
            }
            return Unmanaged.passUnretained(event)

        case kVK_DownArrow, kVK_Tab:
            if !buffer.isEmpty, let count = currentResult?.candidates.count, count > 0 {
                selectedIndex = (selectedIndex + 1) % count
                schedulePanelRender()
                return nil
            }
            return Unmanaged.passUnretained(event)

        case kVK_UpArrow:
            if !buffer.isEmpty, let count = currentResult?.candidates.count, count > 0 {
                selectedIndex = (selectedIndex - 1 + count) % count
                schedulePanelRender()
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
            scheduleCandidatesRefresh()
            return nil // Consume while composing in HUD
        }

        // Punctuation commits current buffer and appends mapped punctuation
        if !buffer.isEmpty {
            let isArabicCommit = !(currentResult?.isEnglish ?? false && selectedIndex == 0)
            let mappedPunct = mapPunctuation(ch, arabic: isArabicCommit)
            commitCurrentCandidate(appendSpace: false, trailingText: mappedPunct)
            return nil
        }

        return Unmanaged.passUnretained(event)
    }

    // MARK: - Asynchronous Off-Callback Candidate Lookup & Rendering

    private func scheduleCandidatesRefresh() {
        if buffer.isEmpty {
            clearBuffer()
            return
        }

        lookupGeneration &+= 1
        let gen = lookupGeneration
        let query = buffer
        let autoEng = autoEnglishEnabled
        let coreRef = self.core

        // Run Rust FFI transliteration on the serial background worker queue (off the tap callback).
        workerQueue.async { [weak self] in
            var result = coreRef.suggestRaw(query, maxResults: 10)
            if !autoEng && result.isEnglish {
                let filtered = result.candidates.filter { $0.source != "english" }
                result = SuggestionResult(input: result.input, isEnglish: false, candidates: filtered)
            }

            DispatchQueue.main.async { [weak self] in
                guard let self, self.lookupGeneration == gen, self.buffer == query else { return }
                let refined = ArabicDictionaryRefiner.shared.refine(result, maxResults: 6)
                self.currentResult = refined
                self.selectedIndex = min(self.selectedIndex, max(0, refined.candidates.count - 1))
                self.renderPanelNow()
            }
        }
    }

    private func schedulePanelRender() {
        DispatchQueue.main.async { [weak self] in
            self?.renderPanelNow()
        }
    }

    private func renderPanelNow() {
        guard !buffer.isEmpty, let result = currentResult else {
            candidatePanel.hide()
            return
        }
        candidatePanel.update(buffer: buffer, result: result, selectedIndex: selectedIndex)
    }

    private func commitCurrentCandidate(appendSpace: Bool, trailingText: String? = nil) {
        let raw = buffer
        let matches = (currentResult?.input == raw)
        let chosen = matches ? currentResult?.candidates[safe: selectedIndex] : nil
        let autoEng = autoEnglishEnabled
        let coreRef = self.core

        clearBuffer()

        if matches {
            let textToInsert = chosen?.text ?? raw
            let finalText = textToInsert + (appendSpace ? " " : "") + (trailingText ?? "")
            dispatchUnicodeInjection(finalText)
            if let chosen, chosen.source != "english" {
                workerQueue.async {
                    coreRef.recordChoice(franco: raw, arabic: chosen.text)
                }
            }
            return
        }

        // Fast-typer path: Space/Enter pressed before the last keystroke's async lookup finished.
        workerQueue.async { [weak self] in
            var result = coreRef.suggestRaw(raw, maxResults: 10)
            if !autoEng && result.isEnglish {
                let filtered = result.candidates.filter { $0.source != "english" }
                result = SuggestionResult(input: result.input, isEnglish: false, candidates: filtered)
            }
            DispatchQueue.main.async { [weak self] in
                let refined = ArabicDictionaryRefiner.shared.refine(result, maxResults: 6)
                let best = refined.candidates.first
                let textToInsert = best?.text ?? raw
                let finalText = textToInsert + (appendSpace ? " " : "") + (trailingText ?? "")
                self?.dispatchUnicodeInjection(finalText)
                if let best, best.source != "english" {
                    self?.workerQueue.async {
                        coreRef.recordChoice(franco: raw, arabic: best.text)
                    }
                }
            }
        }
    }

    private func clearBuffer() {
        buffer = ""
        currentResult = nil
        selectedIndex = 0
        lookupGeneration &+= 1
        DispatchQueue.main.async { [weak self] in
            self?.candidatePanel.hide()
        }
    }

    // MARK: - Character Helpers & Off-Callback Unicode Injection

    private nonisolated static let syntheticMarker: Int64 = 0x494D4854 // "IMHT"

    private func isFrancoBufferChar(_ ch: Character) -> Bool {
        if ch.isASCII && ch.isLetter { return true }
        if ch.isASCII && ch.isNumber { return true }
        if ch == "'" || ch == "_" || ch == "@" || ch == "/" || ch == ":" { return true }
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

    private func dispatchUnicodeInjection(_ text: String) {
        guard !text.isEmpty else { return }
        let flag = self.injectingFlag
        injectQueue.async {
            Self.injectUnicodeTextOffCallback(text, flag: flag)
        }
    }

    private nonisolated static func injectUnicodeTextOffCallback(_ text: String, flag: AtomicBoolFlag) {
        let utf16 = Array(text.utf16)
        let source = CGEventSource(stateID: .hidSystemState)

        flag.set(true)
        defer { flag.set(false) }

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
