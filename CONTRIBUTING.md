# Contributing to Imhotep FrancoArab

Thank you for helping make offline Franco-Arab typing fast, native, and open to everyone!

---

## Ways to Contribute

### 1. Claim a Platform Support Issue (High Impact!)
We are actively looking for contributors to build and test native clients powered by our existing Rust core (`core/`):
* **Windows Support:** Native Windows IME (Text Services Framework / TSF) or system tray app + automated/manual test suite.
* **Linux Support:** IBus or Fcitx5 plugin wrapping `imhotep-core` (tested on Ubuntu/Fedora/Arch, X11 & Wayland).
* **Android Support:** `InputMethodService` keyboard app calling `imhotep-core` over JNI.

Browse open issues or create one with the **[Platform Support](.github/ISSUE_TEMPLATE/platform-support.md)** template before starting big work so we can coordinate cleanly.

### 2. Improve the Egyptian / MSA / Dialect Lexicons
No Rust or Swift experience needed!
* **`core/data/egyptian_franco.tsv`** — Curated Franco → Arabic mappings (`franco<TAB>arabic<TAB>weight`).
* **`core/data/arabic_freq.tsv`** — Arabic words with frequency scores (`arabic_word<TAB>frequency`).
* **`core/data/english_common.txt`** — Unambiguous English words (3+ letters) for auto-English detection.

### 3. Tune Phonology & Engine Accuracy
* Edit `core/src/phonology.rs` or `core/src/engine.rs` and add regression test cases in `core/src/lib.rs`.

### 4. Using AI Coding Agents
If you are contributing with an AI assistant (Antigravity, Claude Code, Cursor, etc.), point it to [`AGENTS.md`](AGENTS.md) first—it documents all build invariants, C FFI contracts, and macOS SDK notes.

---

## Local Development Workflow

```bash
# 1. Fork & clone the repository
git clone https://github.com/<your-username>/ImhotepFrancoArab.git
cd ImhotepFrancoArab

# 2. Run Rust core tests & build the release staticlib
cd core && cargo test && cargo build --release

# 3. Run Swift + FFI self-tests (on macOS)
cd ../macos && swift run ImhotepSelfTest

# 4. Build the full macOS .app bundle (on macOS)
cd .. && ./scripts/build_macos.sh
```

---

## Pull Request Checklist

* [ ] `cd core && cargo test` passes with zero failures.
* [ ] If touching `core/` or `macos/`, `cd macos && swift run ImhotepSelfTest` passes (on macOS).
* [ ] Any new Franco words or phonology rules include a unit test in `core/src/lib.rs`.
* [ ] Keep PRs focused and link the GitHub issue you are solving (e.g., `Closes #12`).

> **Note on CI & Releases:** GitHub Actions runs lightweight automated tests only (`.github/workflows/ci.yml`). Release binaries are built manually so we don't burn monthly Actions quota.
