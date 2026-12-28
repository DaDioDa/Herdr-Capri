# 01: Notch UI shell, Capri sprite-sheet Avatar & Menu Bar expression preview

**What to build:** Launchable native macOS notch companion app with a borderless, non-activating panel pinned to the MacBook notch, a 1-to-1 Capri (*Cyberpunk: Edgerunners 2*) sprite-sheet **Avatar** rendered directly on the pure black notch surface (no head silhouette), `Hidden` / `Compact` / `Expanded` **Notch Mode** transitions, a flat **Expanded** **Agent** list layout, and a minimal Menu Bar menu with `blocked` / `done` / `working` expression preview toggles and Quit—so the entire visual experience can be launched, inspected, and hovered/clicked on the real notch immediately.

**Blocked by:** None (can start immediately)

Status: resolved

- [x] SwiftPM project builds cleanly with a pure-Swift core library and a thin macOS AppKit + SwiftUI executable, and the reference repository folder is excluded via `.gitignore`
- [x] Panel stays above the menu bar across all macOS Spaces and full-screen apps without stealing keyboard focus, draws with zero opacity when `Hidden` over a physical notch (no Space-swipe artifact), pauses animations at 0 fps when `Hidden`, and keeps transparent regions click-through via adaptive mouse tracking
- [x] Sprite-sheet **Avatar** renders the approved 24-frame (3 × 8, `256 × 192 px` per frame, `2048 × 576 px` total) Capri sprite sheets directly on pure black `#000000` (no head outline) for `blocked` (`blocked-sheet-2048x576.png`), `done` (`done-sheet-2048x576.png`), and `working` (`working-sheet-2048x576.png`)
- [x] `Compact` mode shows the **Avatar** on the left ear of the notch and active status summary counts on the right ear; hovering or clicking expands into the `Expanded` card showing a larger **Avatar** alongside a flat list of active **Agents** (status color dot, **Space** name, **Agent** program/tab name, elapsed time, and a `×` button on `blocked` / `done` rows)
- [x] Sprite-sheet animation plays at 8 fps (3-second loop across 24 frames) in both `Compact` and `Expanded`, and pauses at 0 fps when `Hidden`
- [x] Menu Bar icon opens a menu showing bridge status placeholder, preview toggles for `blocked` / `done` / `working` (plus clearing preview back to `Hidden`), and Quit

## Comments

- Debug and release builds passed. Both core geometry tests passed with the Command Line Tools Swift Testing framework and library search paths supplied explicitly.
- On the built-in notched display, an in-process smoke test exercised the three menu previews, rendered the sprite assets, observed all 24 frames in both visible modes, and confirmed frame updates stopped when hidden. It also exercised the hover and click handlers, dismissal, clear, pointer hit-testing, and foreground app retention.
- The user confirmed all manual checks passed on a physical MacBook, including Space switching, Mission Control, full-screen Spaces, keyboard focus retention, click-through, and the absence of visual artifacts while hidden.
