# Security Policy

## Privacy & Offline-First Posture

**Imhotep FrancoArab** is engineered to be **100% offline and local**:

* The Rust transliteration engine (`core/`) and native OS clients (`macos/`, and future Windows/Linux/Android clients) make **zero network requests**, collect **zero telemetry**, and never transmit keystrokes or user dictionaries off-device.
* User preferences, custom mappings, and personal frequency learning are stored strictly on-device (on macOS: `~/Library/Application Support/ImhotepFrancoArab/`).
* Accessibility permissions on macOS are used solely to intercept keystrokes when Franco-Arab mode is toggled on and to query the focused text caret position.

## Supported Versions

| Version | Supported |
| :--- | :--- |
| `0.1.x` (current `main`) | Yes |

## Reporting a Vulnerability

If you discover a security or privacy vulnerability (for example, a memory safety issue across the C FFI boundary, an unintended keystroke leak, or a supply-chain issue):

1. **Please do NOT open a public GitHub Issue.**
2. Report it privately using **GitHub Security Advisories** (`Security` tab → **Report a vulnerability**) on this repository.
3. Include a clear description, affected component (`core/`, `macos/`, `web/`), steps to reproduce, and any suggested mitigation.

We will acknowledge reports within 72 hours and coordinate a fix before public disclosure.

