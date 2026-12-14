# Imhotep FrancoArab — Architecture & Cross-Platform Roadmap

## Overview

Imhotep FrancoArab separates **linguistic intelligence** from **OS input integration**:

* **`core/` (`imhotep-core`, Rust):** Zero-network, sub-2ms transliteration engine compiled as a static library (`libimhotep_core.a`) with a stable C ABI (`core/include/imhotep_core.h`).
* **`macos/` (Swift 6 + AppKit + SwiftUI):** Native menu bar application using a two-tier off-main-thread `CGEventTap` (`.listenOnly` with narrowed shortcut-only mask when idle/background so WindowServer never blocks, upgrading to a narrowed keyboard-only `.defaultTap` only while actively composing, with all transliteration, `NSSpellChecker`, `AXUIElement` caret positioning, disk I/O, and Unicode injection dispatched off the callback thread), `NSEvent` listen-only global mouse monitor for click-outside commits, and a non-activating `NSPanel` for the candidate HUD.

## Transliteration Pipeline (`imhotep-core`)

1. **Custom Mappings & Local User Learning (`mappings.rs`, `learning.rs`):** Checks `custom_mappings.json` and `user_learning.json` for user overrides and previously chosen `(franco, arabic)` pairs.
2. **Curated Direct Overrides (`egyptian_franco.tsv`):** Instant high-confidence hits for irregular Egyptian slang, abbreviations, and multi-word phrases (`ezayak`, `3ashan`, `el7`, `el7amdulillah`, `inshallah`).
3. **Phonetic Beam-Search Trie (`trie.rs` + `phonology.rs`):** Walks a frequency-weighted Arabic prefix Trie using Egyptian + MSA phonetic transitions (digits `2,3,5,6,7,8,9`, digraphs `sh,kh,gh,th`, Egyptian `g→ج` and `2→ء/ق`, and optional omitted short vowels) to boost common known words.
4. **Open-Vocabulary K-Best Phonetic Beam Search (`phonology.rs`):** Runs beam search directly over weighted Franco→Arabic phonetic transitions for **every** input—generating multiple plausible Arabic candidates for *any* word (unseen names, conjugated Egyptian verbs, rare slang) without requiring a static dictionary.
5. **macOS Built-in Arabic Dictionary Refinement (`ArabicDictionaryRefiner.swift`):** On macOS, `CoreBridge` validates open-vocabulary candidates against Apple's built-in offline `NSSpellChecker` (`language: "ar"`), boosting real Arabic words to the top and merging native Arabic dictionary guesses (e.g., `mostafa` → `مصطفى`, `el7okoma` → `الحكومة`) directly into the candidate HUD while preserving Egyptian slang and user-learned words untouched.
6. **English Auto-Detection (`english.rs`):** Detects URLs, emails, file paths, `camelCase`, `snake_case`, ALL_CAPS acronyms, and unambiguous English dictionary words (while protecting common Franco words like `ana`, `men`, `bas`, `mesh` and any word containing Franco digits).

## Future Cross-Platform Clients

Because all ranking, phonology, English detection, and learning live in `imhotep-core`:

* **Windows:** Link `imhotep-core` directly into a Rust/C++ Windows Text Services Framework (TSF) IME + system tray settings UI.
* **Linux:** Wrap `imhotep-core` inside an IBus or Fcitx5 engine.
* **Android:** Compile `imhotep-core` for `aarch64-linux-android` via `cargo-ndk` and invoke it over JNI from an Android `InputMethodService` keyboard app.
