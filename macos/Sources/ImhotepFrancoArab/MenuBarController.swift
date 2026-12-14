import AppKit
import ApplicationServices
import ImhotepFrancoArabKit
import SwiftUI

@MainActor
final class MenuBarController: NSObject {
    private let statusItem: NSStatusItem
    private let eventTap: EventTapController
    private let core: CoreBridge
    private var settingsWindow: NSWindow?
    private var settingsVM: SettingsViewModel?

    private let toggleItem = NSMenuItem()
    private let shortcutInfoItem = NSMenuItem()
    private let autoEnglishItem = NSMenuItem()

    init(core: CoreBridge, eventTap: EventTapController) {
        self.core = core
        self.eventTap = eventTap
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()

        configureStatusButton(active: eventTap.isActive)
        buildMenu()

        eventTap.onActiveStateChanged = { [weak self] active in
            self?.configureStatusButton(active: active)
            self?.updateMenuLabels()
            self?.settingsVM?.isActive = active
        }

        eventTap.onAccessibilityRequired = { [weak self] in
            self?.openSettings()
        }
    }

    private func configureStatusButton(active: Bool) {
        if let button = statusItem.button {
            button.image = ImhotepTheme.menuBarIcon(active: active)
            button.toolTip = active
                ? "Imhotep FrancoArab — Active (\(eventTap.currentShortcut.displayString))"
                : "Imhotep FrancoArab — Paused (\(eventTap.currentShortcut.displayString))"
        }
    }

    private func buildMenu() {
        let menu = NSMenu()

        toggleItem.target = self
        toggleItem.action = #selector(toggleMode)
        menu.addItem(toggleItem)

        shortcutInfoItem.isEnabled = false
        menu.addItem(shortcutInfoItem)

        menu.addItem(.separator())

        autoEnglishItem.title = "Auto-Detect English Words"
        autoEnglishItem.target = self
        autoEnglishItem.action = #selector(toggleAutoEnglish)
        menu.addItem(autoEnglishItem)

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(title: "Settings & Shortcut...", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let updateItem = NSMenuItem(title: "Check for Updates...", action: #selector(checkForUpdatesFromMenu), keyEquivalent: "")
        updateItem.target = self
        menu.addItem(updateItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit Imhotep FrancoArab", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        updateMenuLabels()
    }

    private func updateMenuLabels() {
        toggleItem.title = eventTap.isActive
            ? "● Franco-Arab Active  (Click to Pause)"
            : "○ Franco-Arab Paused  (Click to Start)"
        shortcutInfoItem.title = "Shortcut: \(eventTap.currentShortcut.displayString)"
        autoEnglishItem.state = eventTap.autoEnglishEnabled ? .on : .off
    }

    @objc private func toggleMode() {
        eventTap.toggleActive()
    }

    @objc private func toggleAutoEnglish() {
        eventTap.autoEnglishEnabled.toggle()
        UserDefaults.standard.set(eventTap.autoEnglishEnabled, forKey: "ImhotepFrancoArab.AutoEnglish")
        settingsVM?.autoEnglishEnabled = eventTap.autoEnglishEnabled
        updateMenuLabels()
    }

    func refreshAccessibilityUI() {
        settingsVM?.refreshAccessibility()
    }

    @objc private func checkForUpdatesFromMenu() {
        openSettings()
        settingsVM?.checkForUpdates()
    }

    @objc func openSettings() {
        if let existing = settingsWindow {
            settingsVM?.refreshAccessibility()
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let vm = SettingsViewModel(
            shortcut: eventTap.currentShortcut,
            autoEnglishEnabled: eventTap.autoEnglishEnabled,
            isActive: eventTap.isActive,
            onShortcutChanged: { [weak self] newShortcut in
                self?.eventTap.updateShortcut(newShortcut)
                self?.updateMenuLabels()
                self?.configureStatusButton(active: self?.eventTap.isActive ?? false)
            },
            onRecordingChanged: { [weak self] recording in
                self?.eventTap.isRecordingShortcut = recording
            },
            onAutoEnglishChanged: { [weak self] enabled in
                self?.eventTap.autoEnglishEnabled = enabled
                UserDefaults.standard.set(enabled, forKey: "ImhotepFrancoArab.AutoEnglish")
                self?.updateMenuLabels()
            },
            onToggleActive: { [weak self] in
                self?.eventTap.toggleActive()
            },
            onClearLearning: { [weak self] in
                self?.core.clearLearning()
            },
            onRetryEventTap: { [weak self] in
                _ = self?.eventTap.start()
            },
            onSetMapping: { [weak self] franco, arabic in
                self?.core.setCustomMapping(franco: franco, arabic: arabic)
            },
            onRemoveMapping: { [weak self] franco in
                self?.core.removeCustomMapping(franco: franco)
            },
            onFetchMappings: { [weak self] in
                self?.core.getCustomMappings() ?? [:]
            }
        )
        self.settingsVM = vm

        let hosting = NSHostingController(rootView: SettingsView(vm: vm))
        let window = NSWindow(contentViewController: hosting)
        window.title = "Imhotep FrancoArab"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.titlebarAppearsTransparent = true
        window.backgroundColor = ImhotepTheme.nsNavy
        window.isReleasedWhenClosed = false
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.settingsWindow = window
    }

    @objc private func quitApp() {
        eventTap.stop()
        NSApp.terminate(nil)
    }
}
