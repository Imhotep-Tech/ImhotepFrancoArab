import AppKit
import ApplicationServices
import Foundation
import ImhotepFrancoArabKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var core: CoreBridge!
    private var candidatePanel: CandidatePanelController!
    private var eventTap: EventTapController!
    private var menuBar: MenuBarController!
    private var accessibilityPollTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Resolve local Application Support directory for user learning persistence
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        let userDir = appSupport?.appendingPathComponent("ImhotepFrancoArab", isDirectory: true)
        if let userDir {
            try? FileManager.default.createDirectory(at: userDir, withIntermediateDirectories: true)
        }

        // Optional bundled data override directory inside .app/Contents/Resources/data
        let bundledDataDir = Bundle.main.resourceURL?.appendingPathComponent("data").path

        self.core = CoreBridge(dataDir: bundledDataDir, userDir: userDir?.path)
        self.candidatePanel = CandidatePanelController()

        let savedShortcut = ToggleShortcut.load()
        self.eventTap = EventTapController(
            core: core,
            candidatePanel: candidatePanel,
            shortcut: savedShortcut
        )

        if UserDefaults.standard.object(forKey: "ImhotepFrancoArab.AutoEnglish") != nil {
            self.eventTap.autoEnglishEnabled = UserDefaults.standard.bool(forKey: "ImhotepFrancoArab.AutoEnglish")
        }

        self.menuBar = MenuBarController(core: core, eventTap: eventTap)

        let started = AXIsProcessTrusted() && eventTap.start()
        if !started {
            // Prompt Accessibility permission & open Settings so user sees clear instructions
            menuBar.openSettings()
            accessibilityPollTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    guard let self else { return }
                    if AXIsProcessTrusted() {
                        _ = self.eventTap.start()
                        self.menuBar.refreshAccessibilityUI()
                        self.accessibilityPollTimer?.invalidate()
                        self.accessibilityPollTimer = nil
                    }
                }
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        accessibilityPollTimer?.invalidate()
        eventTap?.stop()
    }
}
