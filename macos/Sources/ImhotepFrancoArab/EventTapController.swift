import AppKit
import ApplicationServices
import Carbon.HIToolbox
import Foundation
import ImhotepFrancoArabKit

/// Thread-safe, lock-protected snapshot of composing state shared between the dedicated
/// `CGEventTap` thread, the background transliteration worker queue, and the MainActor UI.
private final class TapSharedState: @unchecked Sendable {
    let lock = NSLock()

    var isActive: Bool = false
    var autoEnglishEnabled: Bool = true
    var isRecordingShortcut: Bool = false
    var isInjectingSyntheticEvent: Bool = false

    var detector: ShortcutDetector
    var buffer: String = ""
    var currentResult: SuggestionResult?
    var selectedIndex: Int = 0
    var generation: UInt64 = 0

    init(shortcut: ToggleShortcut) {
        self.detector = ShortcutDetector(shortcut: shortcut)
    }
}

/// Dedicated high-priority background thread that owns the `CFRunLoop` and `CGEventTap`.
///
/// Running `CGEventTap` off the Main Thread with a two-tier design prevents macOS input freezes:
/// - **Idle / Background (`isActive == false`):** Uses `.listenOnly` with the narrowest mask
///   required for the toggle shortcut (never `.defaultTap`, never `leftMouseDown`), so
///   WindowServer NEVER blocks waiting on this process.
/// - **Active Composing (`isActive == true`):** Uses `.defaultTap` with a narrowed keyboard-only
///   mask (`keyDown`, plus `flagsChanged` only if the shortcut is a modifier double-press).
///   The callback performs O(1) in-memory state updates only (<0.05 ms) and dispatches all
///   transliteration, dictionary lookup, UI updates, disk I/O, and Unicode injection off-thread.
private final class EventTapRunner: @unchecked Sendable {
    private let stateLock = NSLock()
    private var thread: Thread?
    private var runLoop: CFRunLoop?
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var isStopped: Bool = false
    private var lastInstallSucceeded: Bool = false

    private let onEvent: @Sendable (CGEventTapProxy, CGEventType, CGEvent) -> Unmanaged<CGEvent>?

    init(onEvent: @escaping @Sendable (CGEventTapProxy, CGEventType, CGEvent) -> Unmanaged<CGEvent>?) {
        self.onEvent = onEvent
    }

    /// Starts the dedicated tap thread and installs the initial tap (listen-only when idle).
    func start(active: Bool, shortcut: ToggleShortcut) -> Bool {
        stateLock.lock()
        if thread != nil {
            stateLock.unlock()
            reconfigure(active: active, shortcut: shortcut)
            return true
        }
        isStopped = false
        stateLock.unlock()

        let readySem = DispatchSemaphore(value: 0)
        let installSem = DispatchSemaphore(value: 0)

        let t = Thread { [weak self] in
            guard let self else {
                readySem.signal()
                installSem.signal()
                return
            }
            let rl = CFRunLoopGetCurrent()
            self.stateLock.lock()
            self.runLoop = rl
            self.stateLock.unlock()
            readySem.signal()

            let ok = self.installTapOnCurrentRunLoop(active: active, shortcut: shortcut)
            self.stateLock.lock()
            self.lastInstallSucceeded = ok
            self.stateLock.unlock()
            installSem.signal()

            if ok {
                CFRunLoopRun()
            }

            self.teardownTapOnCurrentRunLoop()
            self.stateLock.lock()
            self.runLoop = nil
            self.thread = nil
            self.stateLock.unlock()
        }
        t.name = "tech.imhotep.francoarab.eventtap"
        t.qualityOfService = .userInteractive

        stateLock.lock()
        self.thread = t
        self.lastInstallSucceeded = false
        stateLock.unlock()

        t.start()
        readySem.wait()
        installSem.wait()

        stateLock.lock()
        let installSucceeded = self.lastInstallSucceeded
        if !installSucceeded {
            self.thread = nil
            self.runLoop = nil
        }
        stateLock.unlock()
        return installSucceeded
    }

    /// Switches between `.listenOnly` (idle) and `.defaultTap` (active), or updates the narrowed event mask.
    /// Calls `completion` with `true` if the new tap was installed, or `false` if macOS rejected it.
    func reconfigure(
        active: Bool,
        shortcut: ToggleShortcut,
        completion: (@Sendable (Bool) -> Void)? = nil
    ) {
        stateLock.lock()
        let rl = self.runLoop
        stateLock.unlock()
        guard let rl else {
            completion?(false)
            return
        }

        CFRunLoopPerformBlock(rl, CFRunLoopMode.commonModes.rawValue) { [weak self] in
            guard let self else {
                completion?(false)
                return
            }
            let ok = self.installTapOnCurrentRunLoop(active: active, shortcut: shortcut)
            completion?(ok)
        }
        CFRunLoopWakeUp(rl)
    }

    /// Re-enables the current tap if macOS disabled it due to timeout or user input.
    func reenableCurrentTap() {
        stateLock.lock()
        let tap = self.eventTap
        stateLock.unlock()
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: true)
        }
    }

    /// Tears down the tap and exits the dedicated tap thread.
    func stop() {
        stateLock.lock()
        isStopped = true
        let rl = self.runLoop
        stateLock.unlock()

        guard let rl else { return }
        CFRunLoopPerformBlock(rl, CFRunLoopMode.commonModes.rawValue) { [weak self] in
            self?.teardownTapOnCurrentRunLoop()
            CFRunLoopStop(rl)
        }
        CFRunLoopWakeUp(rl)
    }

    // MARK: - Tap Thread Internals

    private static func narrowedMask(for shortcut: ToggleShortcut) -> CGEventMask {
        // Strictly keyboard-only: NEVER intercept mouse events in CGEventTap.
        var mask: CGEventMask = (1 << CGEventType.keyDown.rawValue)
        if case .doublePress = shortcut {
            mask |= (1 << CGEventType.flagsChanged.rawValue)
        }
        return mask
    }

    @discardableResult
    private func installTapOnCurrentRunLoop(active: Bool, shortcut: ToggleShortcut) -> Bool {
        stateLock.lock()
        let stopped = isStopped
        stateLock.unlock()
        if stopped { return false }

        let mask = Self.narrowedMask(for: shortcut)
        // Listen-only whenever Franco-Arab mode is OFF so WindowServer never blocks on us.
        let options: CGEventTapOptions = active ? .defaultTap : .listenOnly
        let refcon = Unmanaged.passUnretained(self).toOpaque()

        // Create the new tap BEFORE tearing down the old one so a failed upgrade
        // (e.g. missing Accessibility) never kills the existing tap or exits CFRunLoopRun().
        guard let newTap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: options,
            eventsOfInterest: mask,
            callback: { proxy, type, event, refcon in
                guard let refcon else { return Unmanaged.passUnretained(event) }
                let runner = Unmanaged<EventTapRunner>.fromOpaque(refcon).takeUnretainedValue()
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    runner.reenableCurrentTap()
                    return Unmanaged.passUnretained(event)
                }
                return runner.onEvent(proxy, type, event)
            },
            userInfo: refcon
        ) else {
            return false
        }

        let newSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, newTap, 0)
        CFRunLoopAddSource(CFRunLoopGetCurrent(), newSource, .commonModes)
        CGEvent.tapEnable(tap: newTap, enable: true)

        stateLock.lock()
        let oldTap = self.eventTap
        let oldSource = self.runLoopSource
        self.eventTap = newTap
        self.runLoopSource = newSource
        stateLock.unlock()

        if let oldTap {
            CGEvent.tapEnable(tap: oldTap, enable: false)
            CFMachPortInvalidate(oldTap)
        }
        if let oldSource {
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(), oldSource, .commonModes)
        }
        return true
    }

    private func teardownTapOnCurrentRunLoop() {
        stateLock.lock()
        let tap = self.eventTap
        let source = self.runLoopSource
        self.eventTap = nil
        self.runLoopSource = nil
        stateLock.unlock()

        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        if let source {
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, .commonModes)
        }
    }
}

/// Global macOS keystroke controller powered by a two-tier, off-main-thread `CGEventTap`.
///
/// - **Idle / Background:** `.listenOnly` tap with narrowed shortcut-only mask (zero input blocking).
/// - **Active:** `.defaultTap` with narrowed keyboard-only mask; the callback only updates lock-protected
///   in-memory state (<0.05 ms) and dispatches transliteration, `NSSpellChecker`, UI, disk I/O, and
///   Unicode injection off the callback thread.
@MainActor
final class EventTapController {
    private let core: CoreBridge
    private let candidatePanel: CandidatePanelController
    private let toast = StatusToastController()
    private let shared: TapSharedState

    /// Serial background queue for Rust FFI + macOS Arabic dictionary refinement + learning persistence.
    private let workerQueue = DispatchQueue(
        label: "tech.imhotep.francoarab.worker",
        qos: .userInteractive
    )

    /// Serial queue for synthetic Unicode event injection (always runs outside the CGEventTap callback).
    private let injectQueue = DispatchQueue(
        label: "tech.imhotep.francoarab.inject",
        qos: .userInteractive
    )

    private var runner: EventTapRunner?
    private var mouseMonitor: Any?
    private var activeAssertion: NSObjectProtocol?

    private(set) var isActive: Bool = false

    var autoEnglishEnabled: Bool {
        get {
            shared.lock.lock()
            defer { shared.lock.unlock() }
            return shared.autoEnglishEnabled
        }
        set {
            shared.lock.lock()
            shared.autoEnglishEnabled = newValue
            shared.lock.unlock()
        }
    }

    var isRecordingShortcut: Bool {
        get {
            shared.lock.lock()
            defer { shared.lock.unlock() }
            return shared.isRecordingShortcut
        }
        set {
            shared.lock.lock()
            shared.isRecordingShortcut = newValue
            shared.lock.unlock()
        }
    }

    var onActiveStateChanged: ((Bool) -> Void)?
    var onAccessibilityRequired: (() -> Void)?

    init(core: CoreBridge, candidatePanel: CandidatePanelController, shortcut: ToggleShortcut) {
        self.core = core
        self.candidatePanel = candidatePanel
        self.shared = TapSharedState(shortcut: shortcut)

        self.candidatePanel.onSelectIndex = { [weak self] idx in
            guard let self else { return }
            self.commitFromUI(at: idx, appendSpace: true)
        }
    }

    func updateShortcut(_ shortcut: ToggleShortcut) {
        shared.lock.lock()
        shared.detector.shortcut = shortcut
        let active = shared.isActive
        shared.lock.unlock()

        shortcut.save()
        runner?.reconfigure(active: active, shortcut: shortcut)
    }

    var currentShortcut: ToggleShortcut {
        shared.lock.lock()
        defer { shared.lock.unlock() }
        return shared.detector.shortcut
    }

    func setActive(_ active: Bool, showToast: Bool = true) {
        guard isActive != active else { return }

        if active {
            // Never claim Active (gold icon) if Accessibility isn't granted or tap cannot start.
            guard AXIsProcessTrusted() else {
                onAccessibilityRequired?()
                return
            }
            if runner == nil && !start() {
                onAccessibilityRequired?()
                return
            }
        }

        shared.lock.lock()
        let rawToFlush = (!active && !shared.buffer.isEmpty) ? shared.buffer : nil
        if !active {
            shared.buffer = ""
            shared.currentResult = nil
            shared.selectedIndex = 0
            shared.generation &+= 1
        }
        shared.isActive = active
        let shortcut = shared.detector.shortcut
        shared.lock.unlock()

        isActive = active

        if let rawToFlush {
            candidatePanel.hide()
            dispatchUnicodeInjection(rawToFlush)
        } else if !active {
            candidatePanel.hide()
        }

        // Prevent App Nap only while actively composing; stay completely sleep-friendly in background.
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

        // Switch tap between `.defaultTap` (active) and `.listenOnly` (idle/background).
        runner?.reconfigure(active: active, shortcut: shortcut) { [weak self] succeeded in
            guard !succeeded, active else { return }
            DispatchQueue.main.async { [weak self] in
                guard let self, self.isActive else { return }
                // Active .defaultTap failed (usually Accessibility permission missing/reset).
                self.setActive(false, showToast: false)
                self.onAccessibilityRequired?()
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
        if runner != nil { return true }

        let sharedState = self.shared
        let coreRef = self.core
        let workerQ = self.workerQueue
        let injectQ = self.injectQueue

        // Capture weak self for main-thread UI/state transitions only.
        let newRunner = EventTapRunner { [weak self] _, type, event in
            guard let self else { return Unmanaged.passUnretained(event) }
            return Self.handleTapEventOffMain(
                type: type,
                event: event,
                shared: sharedState,
                core: coreRef,
                workerQueue: workerQ,
                injectQueue: injectQ,
                controller: self
            )
        }

        let shortcut = currentShortcut
        let started = newRunner.start(active: isActive, shortcut: shortcut)
        if started {
            self.runner = newRunner
        }
        return started
    }

    func stop() {
        removeMouseMonitor()
        if let assertion = activeAssertion {
            ProcessInfo.processInfo.endActivity(assertion)
            activeAssertion = nil
        }

        shared.lock.lock()
        shared.buffer = ""
        shared.currentResult = nil
        shared.selectedIndex = 0
        shared.generation &+= 1
        shared.isActive = false
        shared.lock.unlock()

        isActive = false
        candidatePanel.hide()

        runner?.stop()
        runner = nil
    }

    // MARK: - Non-Blocking Listen-Only Mouse Monitor (Active Mode Only)

    private func installListenOnlyMouseMonitor() {
        guard mouseMonitor == nil else { return }
        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] _ in
            Task { @MainActor in
                self?.commitIfBufferNonEmpty(appendSpace: false)
            }
        }
    }

    private func removeMouseMonitor() {
        if let monitor = mouseMonitor {
            NSEvent.removeMonitor(monitor)
            mouseMonitor = nil
        }
    }

    private func commitFromUI(at index: Int, appendSpace: Bool) {
        shared.lock.lock()
        guard !shared.buffer.isEmpty else {
            shared.lock.unlock()
            return
        }
        shared.selectedIndex = index
        let snap = Self.takeCommitSnapshotLocked(shared: shared)
        shared.lock.unlock()

        candidatePanel.hide()
        Self.executeCommitOffCallback(
            snapshot: snap,
            appendSpace: appendSpace,
            trailingText: nil,
            core: core,
            workerQueue: workerQueue,
            injectQueue: injectQueue,
            shared: shared
        )
    }

    private func commitIfBufferNonEmpty(appendSpace: Bool) {
        shared.lock.lock()
        guard !shared.buffer.isEmpty else {
            shared.lock.unlock()
            return
        }
        let snap = Self.takeCommitSnapshotLocked(shared: shared)
        shared.lock.unlock()

        candidatePanel.hide()
        Self.executeCommitOffCallback(
            snapshot: snap,
            appendSpace: appendSpace,
            trailingText: nil,
            core: core,
            workerQueue: workerQueue,
            injectQueue: injectQueue,
            shared: shared
        )
    }

    private func dispatchUnicodeInjection(_ text: String) {
        let sharedState = self.shared
        injectQueue.async {
            Self.injectUnicodeText(text, shared: sharedState)
        }
    }

    // MARK: - Ultra-Fast CGEventTap Callback (Runs on Dedicated Tap Thread, <0.05 ms)

    private struct CommitSnapshot {
        let rawBuffer: String
        let chosen: TransliterationCandidate?
        let resultMatchesBuffer: Bool
        let isArabicCommit: Bool
        let autoEnglishEnabled: Bool
    }

    private nonisolated static func takeCommitSnapshotLocked(shared: TapSharedState) -> CommitSnapshot {
        let raw = shared.buffer
        let result = shared.currentResult
        let matches = (result?.input == raw)
        let chosen = matches ? result?.candidates[safe: shared.selectedIndex] : nil
        let isArabic = !(matches && (result?.isEnglish ?? false) && shared.selectedIndex == 0)
        let autoEng = shared.autoEnglishEnabled

        shared.buffer = ""
        shared.currentResult = nil
        shared.selectedIndex = 0
        shared.generation &+= 1

        return CommitSnapshot(
            rawBuffer: raw,
            chosen: chosen,
            resultMatchesBuffer: matches,
            isArabicCommit: isArabic,
            autoEnglishEnabled: autoEng
        )
    }

    private nonisolated static func handleTapEventOffMain(
        type: CGEventType,
        event: CGEvent,
        shared: TapSharedState,
        core: CoreBridge,
        workerQueue: DispatchQueue,
        injectQueue: DispatchQueue,
        controller: EventTapController
    ) -> Unmanaged<CGEvent>? {
        // Timeout/disabled events are already re-enabled directly on the tap thread in EventTapRunner.
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            return Unmanaged.passUnretained(event)
        }

        // Fast-path: never intercept our own synthetic Unicode events
        if event.getIntegerValueField(.eventSourceUserData) == Self.syntheticMarker {
            return Unmanaged.passUnretained(event)
        }

        let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
        let flags = event.flags

        shared.lock.lock()

        if shared.isInjectingSyntheticEvent || shared.isRecordingShortcut {
            shared.lock.unlock()
            return Unmanaged.passUnretained(event)
        }

        // 1. Double-press modifier shortcut on flagsChanged (works in both .listenOnly and .defaultTap)
        if type == .flagsChanged {
            let triggered = shared.detector.handleFlagsChanged(keyCode: keyCode, flags: flags)
            shared.lock.unlock()
            if triggered {
                DispatchQueue.main.async { [weak controller] in
                    controller?.toggleActive()
                }
            }
            return Unmanaged.passUnretained(event)
        }

        guard type == .keyDown else {
            shared.lock.unlock()
            return Unmanaged.passUnretained(event)
        }

        // 2. Key-combo toggle shortcut
        if shared.detector.handleKeyDown(keyCode: keyCode, flags: flags) {
            let wasActive = shared.isActive
            shared.lock.unlock()
            DispatchQueue.main.async { [weak controller] in
                controller?.toggleActive()
            }
            // In .listenOnly mode (idle), returning nil is ignored anyway; in .defaultTap, consume it.
            return wasActive ? nil : Unmanaged.passUnretained(event)
        }

        // 3. Pass through everything when Franco-Arab mode is OFF
        guard shared.isActive else {
            shared.lock.unlock()
            return Unmanaged.passUnretained(event)
        }

        // 4. Pass through system shortcuts (Command / Control combinations)
        if flags.contains(.maskCommand) || flags.contains(.maskControl) {
            let snap: CommitSnapshot? = shared.buffer.isEmpty ? nil : takeCommitSnapshotLocked(shared: shared)
            shared.lock.unlock()
            if let snap {
                DispatchQueue.main.async { [weak controller] in
                    controller?.candidatePanel.hide()
                }
                executeCommitOffCallback(
                    snapshot: snap,
                    appendSpace: false,
                    trailingText: nil,
                    core: core,
                    workerQueue: workerQueue,
                    injectQueue: injectQueue,
                    shared: shared
                )
            }
            return Unmanaged.passUnretained(event)
        }

        // 5. Navigation & commit keys while composing
        switch Int(keyCode) {
        case kVK_Escape:
            if !shared.buffer.isEmpty {
                let raw = shared.buffer
                shared.buffer = ""
                shared.currentResult = nil
                shared.selectedIndex = 0
                shared.generation &+= 1
                shared.lock.unlock()

                DispatchQueue.main.async { [weak controller] in
                    controller?.candidatePanel.hide()
                }
                injectQueue.async {
                    Self.injectUnicodeText(raw, shared: shared)
                }
                return nil
            }
            shared.lock.unlock()
            return Unmanaged.passUnretained(event)

        case kVK_Space:
            if !shared.buffer.isEmpty {
                let snap = takeCommitSnapshotLocked(shared: shared)
                shared.lock.unlock()

                DispatchQueue.main.async { [weak controller] in
                    controller?.candidatePanel.hide()
                }
                executeCommitOffCallback(
                    snapshot: snap,
                    appendSpace: true,
                    trailingText: nil,
                    core: core,
                    workerQueue: workerQueue,
                    injectQueue: injectQueue,
                    shared: shared
                )
                return nil
            }
            shared.lock.unlock()
            return Unmanaged.passUnretained(event)

        case kVK_Return, kVK_ANSI_KeypadEnter:
            if !shared.buffer.isEmpty {
                let snap = takeCommitSnapshotLocked(shared: shared)
                shared.lock.unlock()

                DispatchQueue.main.async { [weak controller] in
                    controller?.candidatePanel.hide()
                }
                executeCommitOffCallback(
                    snapshot: snap,
                    appendSpace: false,
                    trailingText: nil,
                    core: core,
                    workerQueue: workerQueue,
                    injectQueue: injectQueue,
                    shared: shared
                )
                return nil
            }
            shared.lock.unlock()
            return Unmanaged.passUnretained(event)

        case kVK_Delete:
            if !shared.buffer.isEmpty {
                shared.buffer.removeLast()
                shared.generation &+= 1
                let gen = shared.generation
                let buf = shared.buffer
                let autoEng = shared.autoEnglishEnabled
                if buf.isEmpty {
                    shared.currentResult = nil
                    shared.selectedIndex = 0
                }
                shared.lock.unlock()

                if buf.isEmpty {
                    DispatchQueue.main.async { [weak controller] in
                        controller?.candidatePanel.hide()
                    }
                } else {
                    scheduleLookupOffCallback(
                        buffer: buf,
                        generation: gen,
                        autoEnglishEnabled: autoEng,
                        shared: shared,
                        core: core,
                        workerQueue: workerQueue,
                        controller: controller
                    )
                }
                return nil
            }
            shared.lock.unlock()
            return Unmanaged.passUnretained(event)

        case kVK_DownArrow, kVK_Tab:
            if !shared.buffer.isEmpty,
               let result = shared.currentResult,
               !result.candidates.isEmpty {
                shared.selectedIndex = (shared.selectedIndex + 1) % result.candidates.count
                let buf = shared.buffer
                let idx = shared.selectedIndex
                shared.lock.unlock()

                DispatchQueue.main.async { [weak controller] in
                    controller?.candidatePanel.update(buffer: buf, result: result, selectedIndex: idx)
                }
                return nil
            }
            shared.lock.unlock()
            return Unmanaged.passUnretained(event)

        case kVK_UpArrow:
            if !shared.buffer.isEmpty,
               let result = shared.currentResult,
               !result.candidates.isEmpty {
                shared.selectedIndex = (shared.selectedIndex - 1 + result.candidates.count) % result.candidates.count
                let buf = shared.buffer
                let idx = shared.selectedIndex
                shared.lock.unlock()

                DispatchQueue.main.async { [weak controller] in
                    controller?.candidatePanel.update(buffer: buf, result: result, selectedIndex: idx)
                }
                return nil
            }
            shared.lock.unlock()
            return Unmanaged.passUnretained(event)

        default:
            break
        }

        // 6. Inspect typed character
        guard let chars = extractString(from: event), chars.count == 1, let ch = chars.first else {
            let snap: CommitSnapshot? = shared.buffer.isEmpty ? nil : takeCommitSnapshotLocked(shared: shared)
            shared.lock.unlock()
            if let snap {
                DispatchQueue.main.async { [weak controller] in
                    controller?.candidatePanel.hide()
                }
                executeCommitOffCallback(
                    snapshot: snap,
                    appendSpace: false,
                    trailingText: nil,
                    core: core,
                    workerQueue: workerQueue,
                    injectQueue: injectQueue,
                    shared: shared
                )
            }
            return Unmanaged.passUnretained(event)
        }

        if isFrancoBufferChar(ch, bufferNotEmpty: !shared.buffer.isEmpty) {
            shared.buffer.append(ch)
            shared.selectedIndex = 0
            shared.generation &+= 1
            let gen = shared.generation
            let buf = shared.buffer
            let autoEng = shared.autoEnglishEnabled
            shared.lock.unlock()

            scheduleLookupOffCallback(
                buffer: buf,
                generation: gen,
                autoEnglishEnabled: autoEng,
                shared: shared,
                core: core,
                workerQueue: workerQueue,
                controller: controller
            )
            return nil // Consume while composing in HUD
        }

        // Punctuation commits current buffer and appends mapped punctuation
        if !shared.buffer.isEmpty {
            let snap = takeCommitSnapshotLocked(shared: shared)
            shared.lock.unlock()

            let mappedPunct = mapPunctuation(ch, arabic: snap.isArabicCommit)
            DispatchQueue.main.async { [weak controller] in
                controller?.candidatePanel.hide()
            }
            executeCommitOffCallback(
                snapshot: snap,
                appendSpace: false,
                trailingText: mappedPunct,
                core: core,
                workerQueue: workerQueue,
                injectQueue: injectQueue,
                shared: shared
            )
            return nil
        }

        shared.lock.unlock()
        return Unmanaged.passUnretained(event)
    }

    // MARK: - Off-Callback Worker Execution

    private nonisolated static func scheduleLookupOffCallback(
        buffer: String,
        generation: UInt64,
        autoEnglishEnabled: Bool,
        shared: TapSharedState,
        core: CoreBridge,
        workerQueue: DispatchQueue,
        controller: EventTapController
    ) {
        workerQueue.async { [weak controller] in
            // Drop stale work before calling Rust FFI / NSSpellChecker if newer keys arrived.
            shared.lock.lock()
            let stillCurrent = (shared.generation == generation && shared.buffer == buffer)
            shared.lock.unlock()
            guard stillCurrent else { return }

            var result = core.suggest(buffer, maxResults: 6)
            if !autoEnglishEnabled && result.isEnglish {
                let filtered = result.candidates.filter { $0.source != "english" }
                result = SuggestionResult(input: result.input, isEnglish: false, candidates: filtered)
            }

            shared.lock.lock()
            guard shared.generation == generation && shared.buffer == buffer else {
                shared.lock.unlock()
                return
            }
            shared.currentResult = result
            shared.selectedIndex = min(shared.selectedIndex, max(0, result.candidates.count - 1))
            let idx = shared.selectedIndex
            shared.lock.unlock()

            DispatchQueue.main.async { [weak controller] in
                controller?.candidatePanel.update(buffer: buffer, result: result, selectedIndex: idx)
            }
        }
    }

    private nonisolated static func executeCommitOffCallback(
        snapshot: CommitSnapshot,
        appendSpace: Bool,
        trailingText: String?,
        core: CoreBridge,
        workerQueue: DispatchQueue,
        injectQueue: DispatchQueue,
        shared: TapSharedState
    ) {
        if snapshot.resultMatchesBuffer {
            let textToInsert = snapshot.chosen?.text ?? snapshot.rawBuffer
            let finalString = textToInsert + (appendSpace ? " " : "") + (trailingText ?? "")
            injectQueue.async {
                Self.injectUnicodeText(finalString, shared: shared)
            }
            if let chosen = snapshot.chosen, chosen.source != "english" {
                workerQueue.async {
                    core.recordChoice(franco: snapshot.rawBuffer, arabic: chosen.text)
                }
            }
            return
        }

        // Fast-typer path: user hit Space/Enter before the last keystroke's async lookup finished.
        // Run the lookup on the serial worker queue and inject immediately once resolved.
        workerQueue.async {
            var result = core.suggest(snapshot.rawBuffer, maxResults: 6)
            if !snapshot.autoEnglishEnabled && result.isEnglish {
                let filtered = result.candidates.filter { $0.source != "english" }
                result = SuggestionResult(input: result.input, isEnglish: false, candidates: filtered)
            }
            let chosen = result.candidates.first
            let textToInsert = chosen?.text ?? snapshot.rawBuffer
            let finalString = textToInsert + (appendSpace ? " " : "") + (trailingText ?? "")

            injectQueue.async {
                Self.injectUnicodeText(finalString, shared: shared)
            }
            if let chosen, chosen.source != "english" {
                core.recordChoice(franco: snapshot.rawBuffer, arabic: chosen.text)
            }
        }
    }

    // MARK: - Character Helpers & Unicode Injection

    private nonisolated static let syntheticMarker: Int64 = 0x494D4854 // "IMHT"

    private nonisolated static func isFrancoBufferChar(_ ch: Character, bufferNotEmpty: Bool) -> Bool {
        if ch.isASCII && ch.isLetter { return true }
        if ch.isASCII && ch.isNumber { return true }
        if ch == "'" || ch == "_" || ch == "@" || ch == "/" || ch == ":" { return true }
        if ch == "." && bufferNotEmpty { return true }
        return false
    }

    private nonisolated static func mapPunctuation(_ ch: Character, arabic: Bool) -> String {
        guard arabic else { return String(ch) }
        switch ch {
        case ",": return "،"
        case "?": return "؟"
        case ";": return "؛"
        default: return String(ch)
        }
    }

    private nonisolated static func extractString(from event: CGEvent) -> String? {
        var length = 0
        var chars = [UniChar](repeating: 0, count: 4)
        event.keyboardGetUnicodeString(maxStringLength: 4, actualStringLength: &length, unicodeString: &chars)
        guard length > 0 else { return nil }
        return String(utf16CodeUnits: chars, count: length)
    }

    private nonisolated static func injectUnicodeText(_ text: String, shared: TapSharedState) {
        guard !text.isEmpty else { return }
        let utf16 = Array(text.utf16)
        let source = CGEventSource(stateID: .hidSystemState)

        shared.lock.lock()
        shared.isInjectingSyntheticEvent = true
        shared.lock.unlock()
        defer {
            shared.lock.lock()
            shared.isInjectingSyntheticEvent = false
            shared.lock.unlock()
        }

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
