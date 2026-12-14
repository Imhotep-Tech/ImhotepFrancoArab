import AppKit
import ApplicationServices
import ImhotepFrancoArabKit
import ServiceManagement
import SwiftUI

struct CustomMappingItem: Identifiable, Equatable {
    let franco: String
    let arabic: String
    var id: String { franco }
}

@MainActor
final class SettingsViewModel: ObservableObject {
    @Published var shortcut: ToggleShortcut
    @Published var autoEnglishEnabled: Bool
    @Published var isActive: Bool
    @Published var hasAccessibility: Bool
    @Published var launchAtLogin: Bool
    @Published var clearedBanner: Bool = false

    // GitHub Releases Update Check (user-initiated, macOS-scoped `macos-v*`)
    @Published var isCheckingUpdate: Bool = false
    @Published var updateStatusText: String? = nil
    @Published var availableRelease: ReleaseInfo? = nil

    // Custom Mappings state
    @Published var customMappings: [CustomMappingItem] = []
    @Published var digit8UsesQaf: Bool = false
    @Published var newFrancoInput: String = ""
    @Published var newArabicInput: String = ""

    let recorder = ShortcutRecorderModel()
    private var pollTimer: Timer?

    let onShortcutChanged: (ToggleShortcut) -> Void
    let onRecordingChanged: (Bool) -> Void
    let onAutoEnglishChanged: (Bool) -> Void
    let onToggleActive: () -> Void
    let onClearLearning: () -> Void
    let onRetryEventTap: () -> Void
    let onSetMapping: (String, String) -> Void
    let onRemoveMapping: (String) -> Void
    let onFetchMappings: () -> [String: String]

    init(
        shortcut: ToggleShortcut,
        autoEnglishEnabled: Bool,
        isActive: Bool,
        onShortcutChanged: @escaping (ToggleShortcut) -> Void,
        onRecordingChanged: @escaping (Bool) -> Void,
        onAutoEnglishChanged: @escaping (Bool) -> Void,
        onToggleActive: @escaping () -> Void,
        onClearLearning: @escaping () -> Void,
        onRetryEventTap: @escaping () -> Void,
        onSetMapping: @escaping (String, String) -> Void,
        onRemoveMapping: @escaping (String) -> Void,
        onFetchMappings: @escaping () -> [String: String]
    ) {
        self.shortcut = shortcut
        self.autoEnglishEnabled = autoEnglishEnabled
        self.isActive = isActive
        self.hasAccessibility = AXIsProcessTrusted()
        self.launchAtLogin = SMAppService.mainApp.status == .enabled
        self.onShortcutChanged = onShortcutChanged
        self.onRecordingChanged = onRecordingChanged
        self.onAutoEnglishChanged = onAutoEnglishChanged
        self.onToggleActive = onToggleActive
        self.onClearLearning = onClearLearning
        self.onRetryEventTap = onRetryEventTap
        self.onSetMapping = onSetMapping
        self.onRemoveMapping = onRemoveMapping
        self.onFetchMappings = onFetchMappings
        reloadMappings()
        startPollingIfNeeded()
    }

    func startPollingIfNeeded() {
        guard !hasAccessibility, pollTimer == nil else { return }
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                let trusted = AXIsProcessTrusted()
                if trusted {
                    self.hasAccessibility = true
                    self.onRetryEventTap()
                    self.pollTimer?.invalidate()
                    self.pollTimer = nil
                }
            }
        }
    }

    func stopPolling() {
        pollTimer?.invalidate()
        pollTimer = nil
    }

    func checkForUpdates() {
        guard !isCheckingUpdate else { return }
        isCheckingUpdate = true
        updateStatusText = "Checking GitHub Releases..."
        availableRelease = nil

        Task { @MainActor [weak self] in
            let outcome = await UpdateChecker.checkForUpdates()
            guard let self else { return }
            self.isCheckingUpdate = false
            switch outcome {
            case let .updateAvailable(info):
                self.availableRelease = info
                self.updateStatusText = "New macOS version v\(info.version) is available!"
            case let .upToDate(currentVersion):
                self.availableRelease = nil
                self.updateStatusText = "You're up to date (v\(currentVersion))."
            case let .failed(message):
                self.availableRelease = nil
                self.updateStatusText = message
            }
        }
    }

    func openAvailableReleaseDownload() {
        guard let url = availableRelease?.downloadURL else { return }
        NSWorkspace.shared.open(url)
    }

    func reloadMappings() {
        let dict = onFetchMappings()
        self.digit8UsesQaf = (dict["8"] == "ق")
        self.customMappings = dict
            .map { CustomMappingItem(franco: $0.key, arabic: $0.value) }
            .sorted { $0.franco < $1.franco }
    }

    func setDigit8Mapping(useQaf: Bool) {
        if useQaf {
            onSetMapping("8", "ق")
        } else {
            onRemoveMapping("8") // Restores default 8 -> غ
        }
        reloadMappings()
    }

    func addCustomMapping() {
        let f = newFrancoInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let a = newArabicInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !f.isEmpty, !a.isEmpty else { return }
        onSetMapping(f, a)
        newFrancoInput = ""
        newArabicInput = ""
        reloadMappings()
    }

    func removeCustomMapping(_ franco: String) {
        onRemoveMapping(franco)
        reloadMappings()
    }

    func refreshAccessibility() {
        hasAccessibility = AXIsProcessTrusted()
        if hasAccessibility {
            onRetryEventTap()
            stopPolling()
        } else {
            startPollingIfNeeded()
        }
    }

    func resetStalePermissionAndOpenSettings() {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/tccutil")
        task.arguments = ["reset", "Accessibility", "tech.imhotep.francoarab"]
        try? task.run()
        task.waitUntilExit()
        requestAccessibility()
        startPollingIfNeeded()
    }

    func requestAccessibility() {
        let promptKey = "AXTrustedCheckOptionPrompt" as CFString
        let opts = [promptKey: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(opts)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            launchAtLogin = SMAppService.mainApp.status == .enabled
        } catch {
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}

private struct RuleChip: View {
    let franco: String
    let arabic: String

    var body: some View {
        HStack(spacing: 4) {
            Text(franco)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundColor(ImhotepTheme.goldBright)
            Text("→")
                .font(.system(size: 10))
                .foregroundColor(ImhotepTheme.sand.opacity(0.7))
            Text(arabic)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(ImhotepTheme.ivory)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(ImhotepTheme.navy)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .stroke(ImhotepTheme.gold.opacity(0.25), lineWidth: 1)
        )
    }
}

private struct Digit8OptionButton: View {
    let arabic: String
    let subtitle: String?
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(arabic)
                    .font(.system(size: 13, weight: .bold))
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 10, weight: .medium))
                        .opacity(selected ? 0.85 : 0.7)
                }
            }
            .foregroundColor(selected ? ImhotepTheme.navy : ImhotepTheme.ivory)
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(selected ? ImhotepTheme.gold : ImhotepTheme.navy)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(selected ? ImhotepTheme.gold : ImhotepTheme.gold.opacity(0.3), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

struct SettingsView: View {
    @ObservedObject var vm: SettingsViewModel

    var body: some View {
        VStack(spacing: 0) {
            // Scrollable main content
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // Branded Header
                    HStack(spacing: 12) {
                        if let logoURL = Bundle.main.url(forResource: "logo", withExtension: "png"),
                           let nsImage = NSImage(contentsOf: logoURL) {
                            Image(nsImage: nsImage)
                                .resizable()
                                .interpolation(.high)
                                .aspectRatio(contentMode: .fit)
                                .frame(width: 48, height: 48)
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .stroke(ImhotepTheme.gold.opacity(0.6), lineWidth: 1)
                                )
                        } else {
                            ZStack {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(ImhotepTheme.navyElevated)
                                    .frame(width: 48, height: 48)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .stroke(ImhotepTheme.gold, lineWidth: 1.2)
                                    )
                                Text("ع")
                                    .font(.system(size: 22, weight: .bold))
                                    .foregroundColor(ImhotepTheme.gold)
                            }
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text("IMHOTEP FRANCOARAB")
                                .font(.system(size: 16, weight: .bold))
                                .tracking(1.6)
                                .foregroundColor(ImhotepTheme.goldBright)
                            Text("Offline Egyptian & MSA Transliteration • Imhotep Tech Family")
                                .font(.system(size: 11))
                                .foregroundColor(ImhotepTheme.sand)
                        }

                        Spacer()

                        Button {
                            vm.onToggleActive()
                        } label: {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(vm.isActive ? ImhotepTheme.navy : ImhotepTheme.sand)
                                    .frame(width: 7, height: 7)
                                Text(vm.isActive ? "Active" : "Paused")
                                    .font(.system(size: 12, weight: .semibold))
                            }
                            .foregroundColor(vm.isActive ? ImhotepTheme.navy : ImhotepTheme.ivory)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(
                                Capsule()
                                    .fill(vm.isActive ? ImhotepTheme.gold : ImhotepTheme.navyElevated)
                            )
                            .overlay(
                                Capsule()
                                    .stroke(ImhotepTheme.gold.opacity(0.5), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    // Accessibility Status Banner
                    if !vm.hasAccessibility {
                        HStack(spacing: 10) {
                            Image(systemName: "exclamationmark.shield.fill")
                                .font(.system(size: 18))
                                .foregroundColor(ImhotepTheme.gold)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Accessibility Permission Required")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(ImhotepTheme.ivory)
                                Text("Enable Imhotep FrancoArab in Privacy & Security → Accessibility. If it already looks ON after a rebuild, click Reset.")
                                    .font(.system(size: 11))
                                    .foregroundColor(ImhotepTheme.sand)
                            }
                            Spacer()
                            HStack(spacing: 6) {
                                Button("Reset") {
                                    vm.resetStalePermissionAndOpenSettings()
                                }
                                .buttonStyle(.bordered)
                                .tint(ImhotepTheme.sand)

                                Button("Grant Access") {
                                    vm.requestAccessibility()
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(ImhotepTheme.gold)
                                .foregroundColor(ImhotepTheme.navy)
                            }
                        }
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(ImhotepTheme.navyElevated)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(ImhotepTheme.gold.opacity(0.65), lineWidth: 1)
                        )
                    }

                    // Card 1: Shortcut Recorder
                    VStack(alignment: .leading, spacing: 10) {
                        Text("TOGGLE SHORTCUT (START / STOP)")
                            .font(.system(size: 10.5, weight: .bold))
                            .tracking(1.3)
                            .foregroundColor(ImhotepTheme.gold)

                        ShortcutRecorderView(
                            shortcut: Binding(
                                get: { vm.shortcut },
                                set: { newValue in
                                    vm.shortcut = newValue
                                    vm.onShortcutChanged(newValue)
                                }
                            ),
                            recorder: vm.recorder,
                            onRecordingChanged: vm.onRecordingChanged
                        )
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(ImhotepTheme.navyElevated.opacity(0.55))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(ImhotepTheme.gold.opacity(0.22), lineWidth: 1)
                    )

                    // Card 2: Custom Franco-Arab Mappings
                    VStack(alignment: .leading, spacing: 11) {
                        Text("CUSTOM FRANCO MAPPINGS")
                            .font(.system(size: 10.5, weight: .bold))
                            .tracking(1.3)
                            .foregroundColor(ImhotepTheme.gold)

                        // Clean custom BiDi-safe toggle for '8' (غ vs ق)
                        HStack {
                            Text("Number \"8\" maps to:")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundColor(ImhotepTheme.ivory)
                            Spacer()
                            HStack(spacing: 6) {
                                Digit8OptionButton(
                                    arabic: "غ",
                                    subtitle: "Default",
                                    selected: !vm.digit8UsesQaf
                                ) {
                                    vm.setDigit8Mapping(useQaf: false)
                                }
                                Digit8OptionButton(
                                    arabic: "ق",
                                    subtitle: nil,
                                    selected: vm.digit8UsesQaf
                                ) {
                                    vm.setDigit8Mapping(useQaf: true)
                                }
                            }
                        }

                        // Interactive add custom char or word mapping
                        HStack(spacing: 8) {
                            TextField("Franco (e.g. 9, 2, imh)", text: $vm.newFrancoInput)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 170)

                            Text("→")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(ImhotepTheme.gold)

                            TextField("Arabic letter or word", text: $vm.newArabicInput)
                                .textFieldStyle(.roundedBorder)

                            Button("Add") {
                                vm.addCustomMapping()
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(ImhotepTheme.gold)
                            .foregroundColor(ImhotepTheme.navy)
                            .disabled(vm.newFrancoInput.trimmingCharacters(in: .whitespaces).isEmpty ||
                                      vm.newArabicInput.trimmingCharacters(in: .whitespaces).isEmpty)
                        }

                        if !vm.customMappings.isEmpty {
                            VStack(spacing: 4) {
                                ForEach(vm.customMappings) { item in
                                    HStack(spacing: 8) {
                                        Text(item.franco)
                                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                            .foregroundColor(ImhotepTheme.goldBright)
                                        Text("→")
                                            .foregroundColor(ImhotepTheme.sand)
                                        Text(item.arabic)
                                            .font(.system(size: 13, weight: .medium))
                                            .foregroundColor(ImhotepTheme.ivory)
                                        Spacer()
                                        Button {
                                            vm.removeCustomMapping(item.franco)
                                        } label: {
                                            Image(systemName: "xmark.circle.fill")
                                                .foregroundColor(ImhotepTheme.sand.opacity(0.8))
                                        }
                                        .buttonStyle(.plain)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(ImhotepTheme.navy)
                                    )
                                }
                            }
                        } else {
                            // BiDi-safe individual keycap chips for default rules
                            HStack(spacing: 6) {
                                RuleChip(franco: "2", arabic: "ء/ق")
                                RuleChip(franco: "3", arabic: "ع")
                                RuleChip(franco: "5", arabic: "خ")
                                RuleChip(franco: "6", arabic: "ط")
                                RuleChip(franco: "7", arabic: "ح")
                                RuleChip(franco: "8", arabic: "غ")
                                RuleChip(franco: "9", arabic: "ص")
                            }
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(ImhotepTheme.navyElevated.opacity(0.55))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(ImhotepTheme.gold.opacity(0.22), lineWidth: 1)
                    )

                    // Card 3: Behavior & Maintenance
                    VStack(alignment: .leading, spacing: 10) {
                        Text("BEHAVIOR")
                            .font(.system(size: 10.5, weight: .bold))
                            .tracking(1.3)
                            .foregroundColor(ImhotepTheme.gold)

                        Toggle("Automatic English & URL/Code Detection", isOn: Binding(
                            get: { vm.autoEnglishEnabled },
                            set: { val in
                                vm.autoEnglishEnabled = val
                                vm.onAutoEnglishChanged(val)
                            }
                        ))
                        .toggleStyle(.switch)
                        .tint(ImhotepTheme.gold)
                        .foregroundColor(ImhotepTheme.ivory)

                        Toggle("Launch at Login", isOn: Binding(
                            get: { vm.launchAtLogin },
                            set: { vm.setLaunchAtLogin($0) }
                        ))
                        .toggleStyle(.switch)
                        .tint(ImhotepTheme.gold)
                        .foregroundColor(ImhotepTheme.ivory)

                        Divider()
                            .background(ImhotepTheme.gold.opacity(0.2))
                            .padding(.vertical, 2)

                        HStack {
                            Button("Reset Learned Words") {
                                vm.onClearLearning()
                                vm.clearedBanner = true
                                DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                                    vm.clearedBanner = false
                                }
                            }
                            .buttonStyle(.bordered)
                            .tint(ImhotepTheme.sand)

                            if vm.clearedBanner {
                                Text("Cleared!")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(ImhotepTheme.gold)
                            }

                            Spacer()

                            Button("Re-check Permission") {
                                vm.refreshAccessibility()
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 11.5))
                            .foregroundColor(ImhotepTheme.sand)
                        }

                        Rectangle()
                            .frame(height: 1)
                            .foregroundColor(.clear)
                            .background(ImhotepTheme.gold.opacity(0.2))
                            .padding(.vertical, 2)

                        HStack(spacing: 10) {
                            Button(vm.isCheckingUpdate ? "Checking..." : "Check for Updates") {
                                vm.checkForUpdates()
                            }
                            .buttonStyle(.bordered)
                            .tint(ImhotepTheme.gold)
                            .disabled(vm.isCheckingUpdate)

                            if let status = vm.updateStatusText {
                                Text(status)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundColor(vm.availableRelease != nil ? ImhotepTheme.goldBright : ImhotepTheme.sand)
                                    .lineLimit(2)
                            }

                            Spacer()

                            if vm.availableRelease != nil {
                                Button("Download") {
                                    vm.openAvailableReleaseDownload()
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(ImhotepTheme.gold)
                            }
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(ImhotepTheme.navyElevated.opacity(0.55))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(ImhotepTheme.gold.opacity(0.22), lineWidth: 1)
                    )
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 16)
            }

            // Pinned Footer Bar (never clipped!)
            Rectangle()
                .fill(ImhotepTheme.gold.opacity(0.28))
                .frame(height: 1)

            HStack {
                Text("Space: Commit #1 + Space  •  Enter: Commit  •  ↑↓: Choose  •  Esc: Keep EN")
                    .font(.system(size: 10.5))
                    .foregroundColor(ImhotepTheme.sand)
                Spacer()
                Text("v\(UpdateChecker.currentAppVersion) • MIT")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(ImhotepTheme.gold.opacity(0.85))
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(ImhotepTheme.navy)
        }
        .frame(width: 560, height: 610)
        .background(ImhotepTheme.navy)
        .preferredColorScheme(.dark)
    }
}
