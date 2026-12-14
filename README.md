<p align="center">
  <img src="assets/logo.png" alt="Imhotep FrancoArab Logo" width="150" />
</p>

<h1 align="center">Imhotep FrancoArab</h1>

<p align="center">
  <strong>100% offline, native, system-wide Franco-Arab (Arabizi) real-time transliteration</strong><br />
  Part of the <a href="https://imhotep-tech.com"><strong>Imhotep Tech</strong></a> open-source family • <a href="https://imhotep-francoarab.vercel.app"><strong>Try Live Interactive Demo ↗</strong></a>
</p>

<p align="center">
  <a href="https://github.com/imhotep-tech/ImhotepFrancoArab/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/imhotep-tech/ImhotepFrancoArab/ci.yml?branch=main&style=flat-square&label=CI&color=C9A65B" alt="CI Status" /></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-C9A65B.svg?style=flat-square" alt="MIT License" /></a>
  <img src="https://img.shields.io/badge/macOS-13%2B-253041.svg?style=flat-square&logo=apple&logoColor=F3EFE6" alt="macOS 13+" />
  <img src="https://img.shields.io/badge/Core-Rust-253041.svg?style=flat-square&logo=rust&logoColor=C9A65B" alt="Rust Core" />
  <img src="https://img.shields.io/badge/macOS%20UI-Swift-253041.svg?style=flat-square&logo=swift&logoColor=C9A65B" alt="Swift Native UI" />
  <a href="CONTRIBUTING.md"><img src="https://img.shields.io/badge/PRs-Welcome-C9A65B.svg?style=flat-square" alt="PRs Welcome" /></a>
</p>

---

**Imhotep FrancoArab** lets you press one custom shortcut anywhere on your computer, type naturally in **Franco-Arab** (`ezayak ya 7abibi`), see ranked Arabic suggestions directly under your writing cursor, and commit seamlessly with `Space` or `Enter` — completely **offline**, with **sub-2ms latency**, and **zero cloud tracking**.

## Key Features

* **Works Everywhere System-Wide (Zero Input Freeze):** Native macOS menu bar app (`LSUIElement = true`, no Dock clutter) that works across browsers, Notes, Slack, VS Code, terminals, and any text field. Uses a **`.listenOnly`** event tap with a narrowed shortcut-only mask when idle, and dispatches all transliteration, dictionary refinement, UI, and injection off the callback thread.
* **Floating Candidate HUD Under Your Cursor:** Styled in the Imhotep Tech Deep Slate Navy (`#253041`) & Egyptian Gold (`#C9A65B`) palette, anchored directly beneath your text caret.
* **Interactive Shortcut Recorder:** Supports both **key combinations** (e.g., `⌥ Space`, `⌃⇧A`) and **double-press** modifier triggers (default: `2× Right Shift`). The exact same shortcut starts and stops Franco-Arab mode.
* **Open-Vocabulary Egyptian Arabic + Built-in macOS Arabic Dictionary:** Generates ranked Arabic candidates for *any* word (including unseen names, slang, and conjugated Egyptian verbs) using K-best phonetic beam search (`2`→ء/أ/ق, `3`→ع, `5`→خ, `6`→ط, `7`→ح, `8`→غ, `9`→ص, `g`→ج), refined offline by macOS's built-in Arabic `NSSpellChecker` dictionary and boosted by local user learning.
* **Custom Character & Word Mappings:** Prefer `8 → ق` instead of the default `8 → غ`? Switch it in one click in Settings, or add any custom Franco → Arabic character/word mapping live.
* **Automatic English Detection:** Recognizes common English words, URLs, emails, `camelCase`, `snake_case`, and acronyms automatically—plus `Esc` always keeps raw English/Franco for the current word.
* **Local Personal Learning:** Learns which Arabic candidates you choose most often, stored 100% locally in `~/Library/Application Support/ImhotepFrancoArab/`.
* **Cross-Platform Rust Core (`imhotep-core`):** Written once in Rust with a clean C ABI ([`core/include/imhotep_core.h`](core/include/imhotep_core.h)) so Windows, Linux, and Android clients can reuse the exact same engine.

---

## Keyboard Controls

| Key | Behavior (when Franco-Arab is active) |
| :--- | :--- |
| **Toggle Shortcut** | Start / Stop Franco-Arab mode globally (default: `2× Right Shift`) |
| **`Space`** | Auto-commit the `#1` (or highlighted) Arabic word and insert a space |
| **`↑` / `↓`** or **`Tab`** | Move selection through alternative Arabic candidates |
| **`Enter`** | Commit the currently selected candidate (without adding a space) |
| **`Esc`** | Keep the raw English/Franco text for this word and continue normally |
| **`Backspace`** | Edit the current Franco buffer |

---

## Quick Start (macOS)

### Prerequisites
* macOS 13 (Ventura) or newer
* Apple Command Line Tools (`xcode-select --install`) — **full Xcode is not required**
* Rust & Cargo ([rustup.rs](https://rustup.rs))

### Build & Run
```bash
git clone https://github.com/Imhotep-Tech/ImhotepFrancoArab.git
cd ImhotepFrancoArab

# Build the .app bundle
./scripts/build_macos.sh
open dist/ImhotepFrancoArab.app

# Or build a drag-and-drop macOS .dmg installer (optionally signed & notarized)
./scripts/build_dmg.sh
# With an Apple Developer ID certificate + notarytool profile (zero Gatekeeper warning):
# DEVELOPER_ID="Developer ID Application: Your Name (TEAMID)" NOTARY_PROFILE="imhotep-notary" ./scripts/build_dmg.sh
```

### First-Time Accessibility Setup
1. On first launch, Settings opens automatically with a **Grant Access** button.
2. Enable **Imhotep FrancoArab** in **System Settings → Privacy & Security → Accessibility**.
3. The permission banner will disappear automatically within 1 second.
4. Look for the geometric **Imhotep `ع`** icon in your top menu bar and double-tap **Right Shift** to start typing!

> **Tip after local rebuilds:** Because local builds are ad-hoc signed, if macOS ever shows the Accessibility toggle as "ON" but stops intercepting keys after a rebuild, click **Reset** inside Settings (or run `tccutil reset Accessibility tech.imhotep.francoarab`) and re-enable it.

---

## Help Wanted — Open Issues & Cross-Platform Roadmap

We actively welcome contributors to **claim or open GitHub Issues** for the following milestones! Because the entire transliteration engine, lexicon, English detector, and local learning already live in [`core/`](core/) behind a C ABI, adding a new OS platform only requires building a thin native shell.

| Platform | Status | What's Needed (Open for Contributors!) |
| :--- | :--- | :--- |
| **macOS** | Available (v0.1) | Polish caret positioning across more apps, optional `InputMethodKit` mode, Apple Silicon / Intel universal builds |
| **Windows** | **Seeking Contributors** | Open/claim an issue to build and test a native **Windows Text Services Framework (TSF)** IME (or low-level hook + system tray app) linking `imhotep-core` |
| **Linux** | **Seeking Contributors** | Open/claim an issue to build and test an **IBus** and/or **Fcitx5** engine wrapping `imhotep-core` (X11 + Wayland) |
| **Android** | **Planned** | Standalone `InputMethodService` keyboard app linking `imhotep-core` via JNI (`cargo-ndk`) |
| **Lexicons & Dialects** | **Always Open** | Expand Egyptian + MSA vocabulary and add Levantine, Gulf, and Maghrebi dialect packs in [`core/data/`](core/data/) |

Want to take one of these? Check the **Issues** tab or open a new issue using our **[Platform Support Template](.github/ISSUE_TEMPLATE/platform-support.md)**!

---

## Project Structure

```text
ImhotepFrancoArab/
├── core/                      # Cross-platform Rust engine (imhotep-core) + C ABI
│   ├── include/imhotep_core.h # Stable C header for Swift, C++, Rust, JNI
│   ├── data/                  # Bundled Egyptian/MSA Franco & English lexicons
│   └── src/                   # Open-vocab phonetic beam search, Trie, English detector, learning, mappings
├── macos/                     # Native macOS app (Swift 6 + AppKit + SwiftUI)
│   ├── Sources/ImhotepFrancoArabKit/ # CoreBridge FFI, ShortcutDetector, ImhotepTheme
│   ├── Sources/ImhotepFrancoArab/    # EventTap, CaretLocator, Candidate HUD, Menu Bar, Settings
│   └── Sources/ImhotepSelfTest/      # Zero-dependency Swift + Rust FFI test runner
├── assets/                    # App logo (logo.png) and macOS Retina icon (AppIcon.icns)
├── web/                       # Marketing & interactive playground website (Next.js App Router)
├── scripts/build_macos.sh     # One-command release build & ad-hoc .app bundler
├── docs/ARCHITECTURE.md       # Deep dive into the engine & cross-platform architecture
├── CONTRIBUTING.md            # Human contributor guide
├── CODE_OF_CONDUCT.md         # Community code of conduct
├── SECURITY.md                # Offline-first privacy posture & vulnerability reporting
└── AGENTS.md                  # AI coding-agent contributor guide
```

---

## Running Tests Locally

```bash
# 1. Rust core tests (Egyptian/MSA accuracy, 8→غ & custom mappings, English detection, learning, <2ms latency, C FFI)
cd core && cargo test

# 2. Build Rust static library for Swift linking
cargo build --release

# 3. Swift shortcut state machine + live Rust FFI self-tests
cd ../macos && swift run ImhotepSelfTest
```

> **CI Policy:** Automated GitHub Actions tests run on pushes and pull requests (`.github/workflows/ci.yml`), while release bundles are built manually to keep CI fast and lightweight.

---

## Contributing (Humans & AI Agents)

* **Human Contributors:** See [CONTRIBUTING.md](CONTRIBUTING.md) and [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).
* **AI Coding Agents:** Read [AGENTS.md](AGENTS.md) first for exact build invariants, FFI contracts, and macOS SDK notes.

---

## Built With

Created by **Imhotep Tech** and built with **Google Antigravity AI (Gemini 4 Neon Medium Thinking)**.

## License

Licensed under the [MIT License](LICENSE).
