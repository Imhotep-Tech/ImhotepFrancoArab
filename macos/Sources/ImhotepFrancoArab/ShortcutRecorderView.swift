import AppKit
import ImhotepFrancoArabKit
import SwiftUI

@MainActor
final class ShortcutRecorderModel: ObservableObject {
    @Published var isRecording = false
    @Published var statusHint = "Press a key combo or double-tap a modifier"

    private var eventMonitor: Any?
    private var pendingModifier: ModifierTrigger?
    private var lastModifierReleaseTime: TimeInterval = 0
    private var modifierWasDown = false

    func startRecording(
        onRecordingChanged: @escaping (Bool) -> Void,
        onCaptured: @escaping (ToggleShortcut) -> Void
    ) {
        isRecording = true
        pendingModifier = nil
        modifierWasDown = false
        lastModifierReleaseTime = 0
        statusHint = "Press any key combo, or double-tap Shift / Option / Command..."
        onRecordingChanged(true)

        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
            self?.handleCaptureEvent(event, onRecordingChanged: onRecordingChanged, onCaptured: onCaptured)
            return nil
        }
    }

    func stopRecording(onRecordingChanged: @escaping (Bool) -> Void) {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
        isRecording = false
        pendingModifier = nil
        modifierWasDown = false
        onRecordingChanged(false)
    }

    private func handleCaptureEvent(
        _ event: NSEvent,
        onRecordingChanged: @escaping (Bool) -> Void,
        onCaptured: @escaping (ToggleShortcut) -> Void
    ) {
        let now = ProcessInfo.processInfo.systemUptime

        if event.type == .keyDown {
            // Escape cancels recording
            if event.keyCode == 53 && event.modifierFlags.intersection([.shift, .control, .option, .command]).isEmpty {
                stopRecording(onRecordingChanged: onRecordingChanged)
                return
            }

            let cgFlags = cgFlagsFromNSEvent(event.modifierFlags)
            if cgFlags.isEmpty {
                statusHint = "Include a modifier (⌘, ⌥, ⌃, ⇧) or double-tap a modifier key"
                return
            }

            onCaptured(.combo(keyCode: event.keyCode, modifiersRaw: cgFlags.rawValue))
            stopRecording(onRecordingChanged: onRecordingChanged)
            return
        }

        if event.type == .flagsChanged {
            guard let mod = ModifierTrigger.from(keyCode: event.keyCode) else { return }
            let cgFlags = cgFlagsFromNSEvent(event.modifierFlags)
            let isDown = cgFlags.contains(mod.cgFlag)

            if isDown {
                if pendingModifier == mod && (now - lastModifierReleaseTime) <= 0.45 {
                    onCaptured(.doublePress(modifier: mod, maxIntervalMs: 360))
                    stopRecording(onRecordingChanged: onRecordingChanged)
                    return
                }
                pendingModifier = mod
                modifierWasDown = true
                statusHint = "Tap \(mod.displayName) once more for double-press, or press a key for a combo..."
            } else if modifierWasDown && pendingModifier == mod {
                modifierWasDown = false
                lastModifierReleaseTime = now
            }
        }
    }

    private func cgFlagsFromNSEvent(_ flags: NSEvent.ModifierFlags) -> CGEventFlags {
        var out: CGEventFlags = []
        if flags.contains(.shift) { out.insert(.maskShift) }
        if flags.contains(.control) { out.insert(.maskControl) }
        if flags.contains(.option) { out.insert(.maskAlternate) }
        if flags.contains(.command) { out.insert(.maskCommand) }
        return out
    }
}

/// Interactive shortcut capture control supporting both key combinations (e.g. ⌥ Space)
/// and double-press modifier triggers (e.g. 2× Right Shift).
struct ShortcutRecorderView: View {
    @Binding var shortcut: ToggleShortcut
    @ObservedObject var recorder: ShortcutRecorderModel
    let onRecordingChanged: (Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Text(recorder.isRecording ? "Listening..." : shortcut.displayString)
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundColor(recorder.isRecording ? ImhotepTheme.navy : ImhotepTheme.goldBright)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .frame(minWidth: 170)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(recorder.isRecording ? ImhotepTheme.gold : ImhotepTheme.navyElevated)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(ImhotepTheme.gold.opacity(0.75), lineWidth: 1)
                    )

                Button(recorder.isRecording ? "Cancel" : "Record Shortcut") {
                    if recorder.isRecording {
                        recorder.stopRecording(onRecordingChanged: onRecordingChanged)
                    } else {
                        recorder.startRecording(onRecordingChanged: onRecordingChanged) { captured in
                            shortcut = captured
                        }
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(ImhotepTheme.gold)
                .foregroundColor(ImhotepTheme.navy)
            }

            Text(recorder.isRecording ? recorder.statusHint : "Supports combos (⌥Space, ⌃⇧A) or double-tap (2× Right Shift / ⌘ / ⌥)")
                .font(.system(size: 11))
                .foregroundColor(ImhotepTheme.sand)
        }
        .onDisappear {
            recorder.stopRecording(onRecordingChanged: onRecordingChanged)
        }
    }
}
