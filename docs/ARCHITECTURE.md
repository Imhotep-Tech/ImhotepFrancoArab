# Imhotep FrancoArab — Architecture & Cross-Platform Roadmap

## Overview

Imhotep FrancoArab separates **linguistic intelligence** from **OS input integration**:

* **`core/` (`imhotep-core`, Rust):** Zero-network, sub-2ms transliteration engine compiled as a static library (`libimhotep_core.a`) with a stable C ABI (`core/include/imhotep_core.h`).
* **`macos/` (Swift 6 + AppKit + SwiftUI):** Native menu bar application using `CGEventTap` for global keystroke interception, `AXUIElement` for caret positioning, and a non-activating `NSPanel` for the candidate HUD.

## Transliteration Pipeline (`imhotep-core`)

1. **Local User Learning (`learning.rs`):** Checks `user_learning.json` for previously chosen `(franco, arabic)` pairs and applies a strong rank boost.
2. **Curated Direct Mappings (`egyptian_franco.tsv`):** Instant high-confidence hits for colloquial Egyptian & MSA Franco spellings (`ezayak`, `3ashan`, `el7`, `mish`, `yalla`, `delwa2ti`).
3. **Phonetic Beam-Search Trie (`trie.rs` + `phonology.rs`):** Walks a frequency-weighted Arabic prefix Trie using Egyptian + MSA phonetic transitions (digits `2,3,5,6,7,8,9`, digraphs `sh,kh,gh,th`, Egyptian `g→ج` and `2→ء/ق`, and optional omitted short vowels).
4. **English Auto-Detection (`english.rs`):** Detects URLs, emails, file paths, `camelCase`, `snake_case`, ALL_CAPS acronyms, and unambiguous English dictionary words (while protecting common Franco words like `ana`, `men`, `bas`, `mesh`).
5. **Fallback Phonetic Transliterator (`phonology.rs`):** Guarantees sensible Arabic output even for unseen proper names or rare slang.

## Future Cross-Platform Clients

Because all ranking, phonology, English detection, and learning live in `imhotep-core`:

* **Windows:** Link `imhotep-core` directly into a Rust/C++ Windows Text Services Framework (TSF) IME + system tray settings UI.
* **Linux:** Wrap `imhotep-core` inside an IBus or Fcitx5 engine.
* **Android:** Compile `imhotep-core` for `aarch64-linux-android` via `cargo-ndk` and invoke it over JNI from an Android `InputMethodService` keyboard app.
