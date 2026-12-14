import Carbon.HIToolbox
import CoreGraphics
import Foundation
import ImhotepFrancoArabKit

var passed = 0
var failed = 0

@MainActor
func check(_ condition: Bool, _ name: String) {
    if condition {
        print("  [PASS] \(name)")
        passed += 1
    } else {
        print("  [FAIL] \(name)")
        failed += 1
    }
}

print("Running ImhotepFrancoArab Swift & FFI self-tests...")

// 1. Key combination toggle shortcut detection
do {
    let combo = ToggleShortcut.combo(
        keyCode: UInt16(kVK_Space),
        modifiersRaw: CGEventFlags.maskAlternate.rawValue
    )
    let detector = ShortcutDetector(shortcut: combo)
    check(!detector.handleKeyDown(keyCode: UInt16(kVK_Space), flags: .maskCommand, now: 1.0), "Combo ignores wrong modifier")
    check(detector.handleKeyDown(keyCode: UInt16(kVK_Space), flags: .maskAlternate, now: 2.0), "Combo matches exact modifier + key")
    check(!detector.handleKeyDown(keyCode: UInt16(kVK_Space), flags: [.maskAlternate, .maskShift], now: 3.0), "Combo ignores extra modifiers")
}

// 2. Double-press modifier detection (e.g. 2x Right Shift)
do {
    let doubleShift = ToggleShortcut.doublePress(modifier: .rightShift, maxIntervalMs: 360)
    let detector = ShortcutDetector(shortcut: doubleShift)
    let code = ModifierTrigger.rightShift.keyCode

    let s1 = detector.handleFlagsChanged(keyCode: code, flags: .maskShift, now: 10.00)
    let s2 = detector.handleFlagsChanged(keyCode: code, flags: [], now: 10.08)
    let s3 = detector.handleFlagsChanged(keyCode: code, flags: .maskShift, now: 10.22)
    let s4 = detector.handleFlagsChanged(keyCode: code, flags: [], now: 10.30)
    check(!s1 && !s2 && !s3 && s4, "Double-press Right Shift triggers within threshold")
}

// 3. Double-press cancelled by intervening key (typing Capital 'A')
do {
    let doubleShift = ToggleShortcut.doublePress(modifier: .rightShift, maxIntervalMs: 360)
    let detector = ShortcutDetector(shortcut: doubleShift)
    let code = ModifierTrigger.rightShift.keyCode

    _ = detector.handleFlagsChanged(keyCode: code, flags: .maskShift, now: 20.00)
    _ = detector.handleKeyDown(keyCode: UInt16(kVK_ANSI_A), flags: .maskShift, now: 20.05)
    _ = detector.handleFlagsChanged(keyCode: code, flags: [], now: 20.10)
    _ = detector.handleFlagsChanged(keyCode: code, flags: .maskShift, now: 20.20)
    let triggered = detector.handleFlagsChanged(keyCode: code, flags: [], now: 20.25)
    check(!triggered, "Double-press cancelled when regular key pressed in between")
}

// 4. Double-press cancelled by timeout
do {
    let doubleShift = ToggleShortcut.doublePress(modifier: .rightShift, maxIntervalMs: 300)
    let detector = ShortcutDetector(shortcut: doubleShift)
    let code = ModifierTrigger.rightShift.keyCode

    _ = detector.handleFlagsChanged(keyCode: code, flags: .maskShift, now: 30.00)
    _ = detector.handleFlagsChanged(keyCode: code, flags: [], now: 30.08)
    _ = detector.handleFlagsChanged(keyCode: code, flags: .maskShift, now: 30.60)
    let triggered = detector.handleFlagsChanged(keyCode: code, flags: [], now: 30.68)
    check(!triggered, "Double-press cancelled when gap exceeds maxIntervalMs")
}

// 5. CoreBridge Rust FFI integration
do {
    let bridge = CoreBridge()

    let egyptian = bridge.suggest("ezayak", maxResults: 5)
    check(!egyptian.isEnglish && egyptian.candidates.first?.text == "إزيك", "FFI Egyptian: ezayak -> إزيك")

    let arabizi = bridge.suggest("7abibi", maxResults: 5)
    check(!arabizi.isEnglish && arabizi.candidates.first?.text == "حبيبي", "FFI Arabizi: 7abibi -> حبيبي")

    let english = bridge.suggest("keyboard", maxResults: 5)
    check(english.isEnglish && english.candidates.first?.text == "keyboard", "FFI Auto-English: keyboard -> keyboard")

    // 8 defaults to غ (majority usage)
    let default8 = bridge.suggest("8alat", maxResults: 5)
    check(default8.candidates.first?.text == "غلط", "FFI Default 8 -> غ: 8alat -> غلط")

    // Custom mapping override 8 -> ق
    bridge.setCustomMapping(franco: "8", arabic: "ق")
    let custom8 = bridge.suggest("8ahwa", maxResults: 5)
    check(custom8.candidates.first?.text == "قهوة", "FFI Custom 8 -> ق: 8ahwa -> قهوة")
    check(bridge.getCustomMappings()["8"] == "ق", "FFI getCustomMappings returns 8 -> ق")
    bridge.removeCustomMapping(franco: "8")

    // Open-vocabulary unseen Egyptian conjugated verb (not in any static list)
    let unseen = bridge.suggest("mabtklmsh", maxResults: 6)
    check(!unseen.isEnglish && unseen.candidates.count >= 2 && unseen.candidates.contains(where: { $0.text == "مبتكلمش" }), "FFI Open-Vocab: mabtklmsh includes مبتكلمش")

    // Built-in macOS NSSpellChecker Arabic dictionary refinement on unseen MSA word
    let msaUnseen = bridge.suggest("el7okoma", maxResults: 6)
    check(!msaUnseen.isEnglish && msaUnseen.candidates.contains(where: { $0.text == "الحكومة" || $0.text == "الحكومه" }), "macOS Arabic Dictionary: el7okoma includes الحكومة/الحكومه (got: \(msaUnseen.candidates.map(\.text)))")

    let mostafa = bridge.suggest("mostafa", maxResults: 6)
    check(!mostafa.isEnglish && mostafa.candidates.contains(where: { $0.text == "مصطفى" }), "macOS Arabic Dictionary: mostafa includes مصطفى (got: \(mostafa.candidates.map(\.text)))")
}

// 6. Per-platform GitHub Releases UpdateChecker (macOS ignores Windows/Linux releases)
do {
    let releases = [
        GitHubRelease(
            tagName: "windows-v9.9.9",
            name: "Windows v9.9.9",
            htmlUrl: "https://github.com/Imhotep-Tech/ImhotepFrancoArab/releases/tag/windows-v9.9.9",
            assets: [GitHubReleaseAsset(name: "ImhotepFrancoArab-Windows.exe", browserDownloadUrl: "https://example.com/win.exe")]
        ),
        GitHubRelease(
            tagName: "linux-v5.0.0",
            name: "Linux v5.0.0",
            htmlUrl: "https://github.com/Imhotep-Tech/ImhotepFrancoArab/releases/tag/linux-v5.0.0"
        ),
        GitHubRelease(
            tagName: "macos-v0.1.2",
            name: "macOS v0.1.2",
            htmlUrl: "https://github.com/Imhotep-Tech/ImhotepFrancoArab/releases/tag/macos-v0.1.2",
            assets: [GitHubReleaseAsset(name: "ImhotepFrancoArab-macOS-v0.1.2.dmg", browserDownloadUrl: "https://example.com/mac.dmg")]
        ),
        GitHubRelease(
            tagName: "v0.1.0",
            name: "v0.1.0",
            htmlUrl: "https://github.com/Imhotep-Tech/ImhotepFrancoArab/releases/tag/v0.1.0"
        ),
    ]

    let latestMac = UpdateChecker.latestRelease(in: releases, platformPrefix: "macos-v")
    check(latestMac?.version == "0.1.2", "UpdateChecker picks macos-v0.1.2 and ignores windows-v9.9.9 / linux-v5.0.0")
    check(latestMac?.downloadURL.absoluteString == "https://example.com/mac.dmg", "UpdateChecker prefers .dmg asset URL")
    check(UpdateChecker.isNewer("0.1.2", than: "0.1.0"), "UpdateChecker semver: 0.1.2 > 0.1.0")
    check(!UpdateChecker.isNewer("0.1.0", than: "0.1.2"), "UpdateChecker semver: 0.1.0 !> 0.1.2")

    let latestWin = UpdateChecker.latestRelease(in: releases, platformPrefix: "windows-v", allowLegacyBareV: false)
    check(latestWin?.version == "9.9.9", "UpdateChecker independently resolves windows-v9.9.9 for Windows")
}

print("Summary: \(passed) passed, \(failed) failed")
exit(failed == 0 ? 0 : 1)
