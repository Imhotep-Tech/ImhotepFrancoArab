---
name: Platform Support (Windows / Linux / Android)
about: Claim or propose a native client implementation & test plan for a new OS
title: "[Platform] Add <Windows / Linux / Android> support"
labels: enhancement, help wanted
assignees: ""
---

## Target Platform
- [ ] Windows (Text Services Framework / TSF IME or system tray app)
- [ ] Linux (IBus / Fcitx5 — X11 & Wayland)
- [ ] Android (`InputMethodService` via JNI)
- [ ] Other: ___

## Proposed Architecture
Describe how this client will integrate with `core/` (`imhotep-core` Rust crate or `core/include/imhotep_core.h`):
- Input capture mechanism:
- Caret/cursor positioning mechanism:
- Shortcut recorder (combo + double-press):
- Candidate HUD UI:

## Testing Plan
- [ ] Automated unit/FFI tests for the new platform bridge
- [ ] Manual verification checklist (apps tested, OS version, RTL/Arabic rendering, Space/Enter/Esc behavior)

## Are you volunteering to build this?
- [ ] Yes, I'd like to claim this issue!
- [ ] No, proposing it for the community to pick up.
