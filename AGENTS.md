# AGENTS.md — AI Contributor Guide for Imhotep FrancoArab

This file gives AI coding agents (Antigravity, Claude Code, Codex, Cursor, etc.) the exact context, architecture invariants, build commands, and gotchas needed to contribute safely and efficiently to **Imhotep FrancoArab**.

---

## 1. Repository Map

| Path | Responsibility | Language |
| :--- | :--- | :--- |
| `core/` | Cross-platform offline Franco-Arab transliteration engine (`imhotep-core`), compiled as both `rlib` and `staticlib` (`libimhotep_core.a`). | Rust (2021) |
| `core/include/imhotep_core.h` | **Stable C ABI header** consumed by macOS Swift (and future Windows/Linux/Android clients). | C |
| `core/data/` | Embedded lexicons (`egyptian_franco.tsv`, `arabic_freq.tsv`, `english_common.txt`) loaded via `include_str!` with optional runtime `data_dir` override. | TSV / TXT |
| `macos/Sources/CImhotepCore/` | Swift system library modulemap pointing to `core/include/imhotep_core.h`. | Modulemap |
| `macos/Sources/ImhotepFrancoArabKit/` | Testable Swift library: `CoreBridge.swift`, `ArabicDictionaryRefiner.swift`, `UpdateChecker.swift`, `ShortcutModel.swift`, `ShortcutDetector.swift`, `Theme.swift`. | Swift 6 |
| `macos/Sources/ImhotepFrancoArab/` | Native macOS menu bar executable (`EventTapController`, `CaretLocator`, `CandidatePanel`, `ShortcutRecorderView`, `SettingsView`, `MenuBarController`, `AppDelegate`). | Swift 6 (AppKit + SwiftUI) |
| `macos/Sources/ImhotepSelfTest/` | Zero-dependency Swift + FFI test runner (`swift run ImhotepSelfTest`). | Swift 6 |
| `versions.json` | Independent per-platform semantic versions & build numbers (`macos`, `windows`, `linux`, `android`, `core`) with platform release tag prefixes (`macos-v`, `windows-v`, `linux-v`, `android-v`). | JSON |
| `scripts/bump_version.sh` | Auto-increments a single platform's version in `versions.json` (`./scripts/bump_version.sh <platform> [patch\|minor\|major]`). | Bash / Python |
| `scripts/build_macos.sh` | Builds `core` (release) + `macos` (release), reads `macos` version from `versions.json` (supports `--bump`), assembles `dist/ImhotepFrancoArab.app`, signs, and resets stale TCC entry. | Bash |
| `scripts/build_dmg.sh` | Packages `dist/ImhotepFrancoArab.app` + `/Applications` drag-and-drop link into `dist/ImhotepFrancoArab-macOS-v<ver>.dmg` (supports `--bump`), with optional Developer ID signing & `notarytool` notarization/stapling. | Bash |
| `web/` | Interactive marketing & download website (Next.js App Router, deployed to Vercel under the **Imhotep Tech** team). | TypeScript / Next.js |
| `assets/` | `logo.png` (1024×1024) and `AppIcon.icns` (Retina macOS iconset). | PNG / ICNS |

---

## 2. Architecture Invariants (Do Not Break)

1. **100% Offline & Local Core:** Never add network calls, telemetry, or cloud API dependencies to `core/`. OS shells may only perform an **explicitly user-initiated** GitHub Releases update check (`UpdateChecker.swift` on macOS), filtered strictly to that platform's tag prefix (`macos-v*`, `windows-v*`, `linux-v*`, `android-v*`).
2. **Independent Per-Platform Versioning:** Every platform (`macos`, `windows`, `linux`, `android`) versions and releases independently in `versions.json` (using `./scripts/bump_version.sh <platform> [patch|minor|major]` or `./scripts/build_dmg.sh --bump`). Never bump another platform's version when releasing only one OS.
2. **All Linguistic Logic Lives in `core/`:** Phonology rules, Trie search, English auto-detection, local user learning, and custom mappings must live in Rust (`core/src/`), **never** duplicated in Swift/Windows/Linux UI code.
3. **Sub-2ms Latency Budget:** `imhotep_engine_suggest()` runs on every keystroke. Keep `test_latency_under_2ms` passing.
4. **C FFI Memory Ownership:**
   * Every `char*` returned by `imhotep_engine_suggest` or `imhotep_engine_get_custom_mappings` MUST be freed via `imhotep_string_free`.
   * Any new FFI function added in `core/src/lib.rs` MUST be declared in `core/include/imhotep_core.h` and wrapped safely in `macos/Sources/ImhotepFrancoArabKit/CoreBridge.swift`.
5. **Default Franco Rules:**
   * `8` defaults to `غ` (majority Egyptian/Arabizi usage), with `ق` as a secondary option and one-click user override via `custom_mappings.json`.
   * Words containing Franco digits (`2, 3, 5, 6, 7, 8, 9`) mixed with letters must **never** be classified as English.
6. **Imhotep Tech Family Brand Tokens:**
   * Deep Slate Navy `#253041`, Elevated Slate `#2F3D52`, Egyptian Gold `#C9A65B`, Bright Gold `#DFBD72`, Ivory `#F3EFE6`, Sand `#9AA5B4`.

---

## 3. Critical macOS / Command Line Tools Gotchas

This project is designed to build with **Apple Command Line Tools alone** (no full `Xcode.app` required):

* **Do NOT use SwiftUI `@State` in `macos/`:** On Command Line Tools-only macOS SDKs (e.g., macOS 27.2 SDK without Xcode), `SwiftUIMacros.StateMacro` is not bundled and will fail compilation. Always use `ObservableObject` + `@Published` + `@ObservedObject` instead.
* **Do NOT rely on `XCTest` or `Swift Testing` (`@Test`) for `macos/`:** Command Line Tools does not ship `XCTest.framework` or `TestingMacros`. Add Swift tests to `macos/Sources/ImhotepSelfTest/main.swift` and run `swift run ImhotepSelfTest`.
* **Build Order Matters:** Always run `cd core && cargo build --release` **before** building or testing `macos/`, because `Package.swift` links `../core/target/release/libimhotep_core.a`.
* **BiDi (RTL/LTR) Safety in UI:** Never concatenate multiple Arabic letters and Latin digits with arrows in a single `Text(...)` string—Unicode BiDi will scramble their order. Render each pair in its own `HStack` / `RuleChip`.
* **Accessibility & Input Monitoring TCC (`tccutil`):** Ad-hoc `codesign --sign -` changes the binary's CDHash on each rebuild. `scripts/build_macos.sh` automatically runs `tccutil reset Accessibility tech.imhotep.francoarab` **and** `tccutil reset ListenEvent tech.imhotep.francoarab`. Never leave a stale `ListenEvent` (Input Monitoring) entry or macOS will deliver `flagsChanged` while silently withholding `keyDown`.
* **Zero-Freeze `CGEventTap` Rules (CRITICAL — Do Not Break):**
  * **NEVER leave a `.defaultTap` `CGEventTap` enabled while paused/idle (`isActive == false`):** Leaving a blocking `.defaultTap` enabled in the background causes macOS App Nap / WindowServer to freeze system-wide keyboard & mouse input after a while. Always call `CGEvent.tapEnable(tap: tap, enable: false)` when paused and use **passive, non-blocking `NSEvent.addGlobalMonitorForEvents` / `addLocalMonitorForEvents`** to detect the toggle shortcut (`2× Right Shift` or custom combo) while idle.
  * **NEVER use `CGEventTapOptions.listenOnly`:** Calling `CGEvent.tapCreate(options: .listenOnly)` registers the app in macOS's `ListenEvent` (Input Monitoring) TCC database, which silently blocks `keyDown` on Accessibility-only setups.
  * **NEVER include `leftMouseDown` in `CGEventTap`'s event mask:** Keep `CGEventTap` strictly keyboard-only (`keyDown | flagsChanged`).
  * **NEVER run heavy work synchronously inside `handleTapCallback`:** Keep the callback `<0.05 ms`. Dispatch Rust FFI (`core.suggestRaw`) and disk writes (`recordChoice`) to `workerQueue`, synthetic `CGEvent.post` to `injectQueue`, and AppKit `NSSpellChecker` (`ArabicDictionaryRefiner`) + `AXUIElement`/`CandidatePanel` UI updates to `DispatchQueue.main.async`.
  * **Hold a `.latencyCritical` `ProcessInfo.beginActivity` assertion ONLY while `isActive == true`** (preventing App Nap during active typing) and end it immediately when paused.
  * **Always call `NSSpellChecker.shared` on the Main Thread** (never from a background `DispatchQueue`).

---

## 4. Exact Verification Commands

Always run these after making changes and before opening a PR:

```bash
# 1. Rust unit, accuracy, learning, latency, and C FFI tests
cd core && cargo test

# 2. Release Rust staticlib (required before Swift build/test)
cargo build --release

# 3. Swift ShortcutDetector + live Rust FFI self-tests
cd ../macos && swift run ImhotepSelfTest

# 4. Full macOS .app bundle build + code signature check (on macOS)
cd .. && ./scripts/build_macos.sh && codesign --verify --deep --strict dist/ImhotepFrancoArab.app
```

---

## 5. Guide for Adding New Platforms (Windows / Linux / Android)

When implementing a new platform client (see open GitHub Issues):

* **Windows (`windows/`):** Use Rust (`windows` crate) or C++ to implement a **Text Services Framework (TSF)** IME or low-level hook (`SetWindowsHookEx`) + system tray app. Link directly against `core/` (as a Rust dependency or via `imhotep_core.h`).
* **Linux (`linux/`):** Implement an **IBus** or **Fcitx5** engine wrapping `imhotep-core` (Rust crate or C FFI). Support both X11 and Wayland where possible.
* **Android (`android/`):** Compile `core/` via `cargo-ndk` and expose a thin JNI bridge for an Android `InputMethodService` keyboard.

## 6. MANDATORY Documentation & Website Sync Policy (Enforced for All AI Agents)

**NEVER finish a task or open a PR with stale documentation.** Whenever you add, change, or remove any feature, keyboard control, mapping rule, platform status, build step, or architecture detail, you **MUST** inspect and update all affected docs in the same change:

1. **`README.md`:** Update features, keyboard controls, quick start, troubleshooting tips, and the cross-platform status table if anything user-facing changed.
2. **`AGENTS.md`:** Update the Repository Map, Architecture Invariants, Gotchas, and Verification Commands if you introduced new modules, FFI functions, build steps, or platform directories.
3. **`docs/ARCHITECTURE.md`:** Update if you changed the transliteration pipeline, FFI boundary, macOS input strategy, or platform roadmap.
4. **`web/` (Website):** Keep the website strictly honest—only list **shipped features** as available and **unshipped platforms/features** as Upcoming / Seeking Contributors. Whenever a feature or platform ships (e.g., Windows or Linux support), update the website's feature list, roadmap, and interactive playground accordingly.

Before claiming any task is complete, verify your diff includes the required documentation updates.

