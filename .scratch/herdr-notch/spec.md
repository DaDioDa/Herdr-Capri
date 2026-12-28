# Herdr Notch — macOS 系統級瀏海動態島提醒器

Status: ready-for-agent

## Problem Statement

使用 Herdr App 同時操作多個本機或遠端 AI coding **Agent** 時，使用者經常切換到瀏覽器、編輯器或其他全螢幕應用程式。當某個 **Agent** 進入 `blocked`（需要使用者介入回覆）或 `done`（任務在背景完成）狀態時，使用者無法第一時間察覺，容易讓 **Agent** 枯等數分鐘；反過來說，市面上許多瀏海工具把整套對話輸入框、工具批准與多餘的第三方整合塞進瀏海裡，不但視覺厚重、I/O 複雜，也與 Herdr 本體的操作介面重複。使用者需要一個極輕量、幾乎不搶焦點、在背景永遠看得到的系統級提醒器，只在真正需要時從瀏海探出有表現力的 **Avatar** 持續提醒，並能一鍵跳回 Herdr 對應的 **Agent**。

## Solution

打造一款原生 macOS 系統級常駐小程式 `herdr-notch`（搭配一個極輕量 Herdr Mod `notch-bridge`），將 MacBook 實體瀏海（及外接無瀏海螢幕頂端）變成 Herdr **Agent** 的專屬狀態表面：

- **零打擾收合（`Hidden`）**：所有 **Agent** 皆為 `idle` 或 Herdr 未開啟時，完全隱藏於實體瀏海內，不佔空間且接近 0% CPU。
- **高辨識度側耳常駐（`Compact`）**：只要有非 `idle` 的 **Agent**，瀏海左耳即浮現直接融於純黑瀏海面的 Capri 動態精靈圖 **Avatar**，右耳顯示狀態摘要與數量。`blocked` 狀態會強制常駐且附帶醒目紅色驚嘆號（`!`）直到處理或手動 `Dismissal`；`done` 維持側耳常駐提示（不自動展開大框，僅在滑鼠移入或點擊時展開）；`working` 則低調常駐不打擾。
- **一鍵跳轉概覽（`Expanded`）**：滑鼠移入瀏海或點擊側耳時向下展開清單，依緊急度平鋪列出所有非 `idle` 的 **Agent**（`blocked` → `done` → `working`，不分 machine 與群組）；點擊任一列即可喚醒 Herdr App 並直接 focus 到該 **Agent**，或點擊 `×` 進行本機 `Dismissal`。
- **即時且防打擾的狀態同步**：由 Herdr Mod `notch-bridge` 透過本機 HTTP 即時推送狀態快照；即使 Herdr 位於前景且 focus 在該 **Agent** 上，`blocked` 仍會持續顯示直到狀態解除或手動 `Dismissal`，而聚焦中的 **Agent** 完成時（`working` → `done` / `idle`）會於側耳短暫閃現 `done` 約 1 秒後自動收回；若使用者已在 Herdr 內處理完畢或查看完成，瀏海提醒同步自動解除。

## User Stories

1. As a Herdr user working in another app, I want a `blocked` **Agent** to immediately reveal the **Avatar** with a red exclamation mark (`!`) beside the notch and stay visible without auto-hiding, so that I never miss an **Agent** waiting for my input.
2. As a Herdr user, I want the **Avatar** to render as an animated Capri sprite-sheet expression directly on the pure black notch surface, so that the character feels lively and naturally embedded inside the MacBook notch.
3. As a Herdr user, I want the **Avatar** to display distinct eye expressions, mouth expressions, motion, and Gruvbox-aligned accent colors for `blocked`, `done`, and `working`, so that I can recognize urgency at a glance without reading text.
4. As a Herdr user, I want a `blocked` **Avatar** to show wide alert eyes in red/amber, a subtle vertical bounce, an open calling mouth, and a red exclamation mark (`!`), so that urgent interruptions stand out immediately.
5. As a Herdr user, I want a `done` **Avatar** to show bright green happy curved eyes and a wide sawtooth grin, so that completed work feels rewarding and visually distinct from `blocked`.
6. As a Herdr user, I want a `working` **Avatar** to show calm Gruvbox blue half-lidded focused eyes with subtle gaze movement and a calm mouth, so that I know work is progressing without distraction.
7. As a Herdr user, I want the **Notch Mode** to stay completely `Hidden` when all **Agents** are `idle` or when Herdr is closed, so that the notch remains invisible and consumes effectively zero CPU when nothing is active.
8. As a Herdr user, I want the **Compact** mode to place the **Avatar** on the left ear of the notch and the active status summary/counts on the right ear, so that the physical notch splits the visual cue and numeric summary cleanly.
9. As a Herdr user, when multiple **Agents** have different **Agent Status** values simultaneously, I want the **Avatar** expression to reflect the highest-urgency status (`blocked` > `done` > `working`), so that the most urgent state always wins.
10. As a Herdr user, when an **Agent** transitions to `done` while I am outside Herdr, I want the notch to stay in `Compact` mode with a green done indicator (expanding only on hover or click, never auto-expanding), so that I notice completion without interrupting my screen.
11. As a Herdr user, when an **Agent** transitions to `working`, I want the notch to quietly show `Compact` ears without forcibly expanding, so that background runs never interrupt my flow.
12. As a Herdr user, I want hovering over the notch or clicking the `Compact` ears to smoothly expand the `Expanded` card, so that I can inspect all active **Agents** on demand.
13. As a Herdr user, I want the `Expanded` card to display a larger version of the **Avatar** alongside a flat list of active **Agents** ordered by urgency (`blocked` → `done` → `working`) while omitting `idle` **Agents**, so that the most urgent items are always at the top.
14. As a Herdr user, I want each row in the `Expanded` list to show the status color dot, **Space** name, **Agent** program or tab name, and elapsed time in the current status—without grouping by machine or category—so that the list stays scannable and minimal.
15. As a Herdr user, I want clicking any **Agent** row in the `Expanded` list to bring Herdr App to the foreground and focus that exact **Agent**, so that I can jump straight into handling it with a single click.
16. As a Herdr user, I want clicking a `blocked` or `done` **Agent** from the notch to work reliably even when the notch panel is non-activating, so that macOS focus rules never swallow my jump-to-Herdr action.
17. As a Herdr user, I want the notch panel to never steal keyboard focus from my current app when popping out or hovering, so that typing in my editor or browser is never interrupted.
18. As a Herdr user, I want a `×` button on `blocked` and `done` rows to perform a local **Dismissal**, so that I can silence an insistent notch reminder during a meeting or focus block without altering Herdr's state.
19. As a Herdr user, after performing a **Dismissal** on a `blocked` **Agent**, I want its persistent alert hold to release (allowing the notch to step down to the next active status or `Hidden` if no other active reminders remain) while keeping the row visible in a dimmed state inside the `Expanded` list, so that I still have visibility when I choose to look.
20. As a Herdr user, if a dismissed **Agent** later changes state (for example back to `working`) and subsequently enters `blocked` or `done` again, I want the notch to alert me again, so that a past **Dismissal** never permanently mutes future alerts for that **Agent**.
21. As a Herdr user, when I resolve a `blocked` **Agent** or view a `done` **Agent** directly inside Herdr App, I want the notch reminder to clear immediately on its own, so that stale reminders never linger.
22. As a Herdr user, when Herdr App is already frontmost and focused on an **Agent**, I want `blocked` to remain visible until resolved or dismissed (so urgent prompts are never missed), and when that focused **Agent** finishes (`working` → `done` / `idle`), I want the notch to flash `done` briefly (~1 second) before retracting, so that I get clear completion feedback without lingering clutter.
23. As a Herdr user, when Herdr App is frontmost but I am viewing a different **Space** or tab, I want the notch to subtly update the `Compact` ears without forcibly expanding over the Herdr window, so that I stay aware without blocking my workspace.
24. As a Herdr user, I want `herdr-notch` to stay silent (no audio) by default and leave attention sounds to Herdr App, so that I never hear duplicate notification sounds.
25. As a Herdr user with multiple monitors, I want the notch UI to follow the display containing my mouse cursor (switching only while collapsed, never mid-interaction), so that alerts appear where I am actively working.
26. As a Herdr user on an external display without a physical notch, I want the UI to gracefully render as a centered pure-black rounded pill at the top edge of the screen without expanding its hover hit-area downward while collapsed, so that it never blocks app toolbars below the menu bar.
27. As a Herdr user switching macOS Spaces or working in full-screen apps, I want the notch panel to stay visible across all Spaces and full-screen windows, and draw with zero opacity when `Hidden` over a physical notch, so that no black rectangle artifact slides across the screen during Mission Control or Space swipes.
28. As a Herdr user, I want `herdr-notch` to run as a background accessory app without a Dock icon, so that it does not clutter my Dock or Cmd+Tab switcher.
29. As a Herdr user, I want a minimal Menu Bar icon (a custom monochrome Capri silhouette template image) showing the bridge connection status (`Connected` / `Waiting for Herdr`), preview toggles for `blocked` / `done` / `working` expressions, a Launch at Login toggle, and a Quit action, so that I can verify health, inspect expressions, and manage startup even when the notch is `Hidden`.
30. As a Herdr user, if Herdr App quits or stops sending heartbeats, I want `herdr-notch` to detect the disconnection after a short timeout and clear stale **Agent** state back to `Hidden`, so that dead reminders never get stuck on screen.
31. As a Herdr user, I want a straightforward build and install flow that packages `herdr-notch` as a standard macOS `.app` bundle and installs the `notch-bridge` mod into my Herdr configuration, so that I can run it daily with minimal setup.

## Implementation Decisions

### Architecture & Module Boundaries

- **Two-component architecture**:
  1. **Native macOS App (`herdr-notch`)**: Built with Swift 6 (SwiftPM), split into a pure-Swift core library (`HerdrNotchCore`, zero AppKit/SwiftUI UI coupling) and a thin macOS AppKit + SwiftUI executable shell (`HerdrNotchApp`).
  2. **Herdr Push Mod (`notch-bridge`)**: A minimal JavaScript GPUI mod mounted inside the user's cloned Herdr layout (`my-main`) as a zero-footprint block, pushing live snapshots to `herdr-notch` over localhost HTTP (per ADR `0002-herdr-mod-push-bridge`).
- **Scope boundary**: Strictly read status, expand overview, local `Dismissal`, and jump-to-focus in Herdr. No inline chat input, terminal keystroke injection, or tool approval controls (per ADR `0001-read-and-focus-only-no-inline-io`).
- **Domain vocabulary**: All core types and states use Herdr's canonical **Agent Status** (`blocked`, `done`, `working`, `idle`), **Agent**, **Space**, **Notch Mode** (`Hidden`, `Compact`, `Expanded`), **Avatar**, and **Dismissal** as defined in `GLOSSARY.md`. Machine names and machine groups are deliberately omitted from the notch presentation model.

### Bridge Protocol & Data Ingestion

- **Transport**: `herdr-notch` runs a lightweight localhost-only HTTP server (`Network.framework` `NWListener`, bound strictly to `127.0.0.1` on a configurable default port such as `47821`) accepting `POST /state` JSON snapshots and `GET /health`.
- **Snapshot payload contract**: Each `POST /state` carries:
  - `sentAt`: epoch milliseconds
  - `window`: `{ active: boolean, visible: boolean }`
  - `focused`: `{ agent: string | null, terminal: string | null, space: string | null }`
  - `agents`: array of `{ address: string, status: "blocked" | "done" | "working" | "idle", since: number | null, seq: number, spaceName: string, tabName: string, programName: string, title: string, focused: boolean }`
- **Push & heartbeat discipline**:
  - `notch-bridge` computes a canonical snapshot on every Herdr reactive render and posts only when the serialized state changes (deduplicated) plus a low-frequency heartbeat (e.g., every 10 seconds) while Herdr is running.
  - When `checking()` is `true` (during `herdr-app check`), `notch-bridge` skips network I/O and timers completely.
  - On `herdr-notch` side, if no snapshot or heartbeat arrives within a staleness window (e.g., 30 seconds), the bridge transitions to disconnected and clears all active **Agents**, collapsing the notch to `Hidden`.
  - If `herdr-notch` is not running, `notch-bridge` silently ignores fetch connection failures without surfacing errors or toasts in Herdr.

### Core State Machine (`NotchController`)

- **Urgency ranking**: Active **Agents** are filtered to exclude `idle` and sorted by urgency (`blocked` > `done` > `working`), breaking ties by most recent change (`seq` descending, then `since` descending).
- **Dismissal lifecycle**:
  - Local dismissals are keyed by `(agent.address, agent.status, agent.seq)` (or current status token).
  - Dismissing a `blocked` or `done` **Agent** removes it from the active-alert set (releasing `blocked` hard-pin if no other undismissed `blocked` **Agent** remains) while keeping the row in the `Expanded` list marked `isDismissed: true` (rendered dimmed).
  - As soon as the **Agent**'s status changes (or `seq` advances into a new `blocked`/`done` transition), the prior dismissal is automatically invalidated.
  - `[Open decision]` When all remaining active **Agents** are dismissed (so **Notch Mode** enters `Hidden`), dismissed rows remain in `state.agents` with `isDismissed: true`, but `Hidden` mode disables hover hit-testing—so dimmed rows are currently viewable only while already `Expanded` or while another non-dismissed/`working` **Agent** keeps the notch in `Compact`. Decide later whether `Hidden` should remain non-hoverable or allow hover-to-peek for dismissed rows.
- **Notch Mode transitions**:
  - `Hidden`: Entered when there are no non-`idle` **Agents** (or all active reminders are dismissed and no `working` **Agents** exist) and the pointer is not hovering and no preview is active.
  - `Compact`: Default resting presentation whenever at least one `working`, undismissed `done`, or undismissed `blocked` **Agent** exists. `blocked` holds the notch persistently visible with the red `!` badge and never auto-hides.
  - `Expanded`: Entered only on pointer hover over the notch/ears (after a brief ~0.14s enter delay) or click on the `Compact` ears; `done` never auto-expands. Leaving the expanded region starts a short grace delay (~0.5s) before folding back to `Compact` (or `Hidden`).
- **Frontmost behavior**:
  - When `window.active == true` and an **Agent** is `focused`: `blocked` is not suppressed (stays visible until resolved in Herdr or locally dismissed); when a focused `working` **Agent** transitions to `done` or `idle`, the notch flashes `done` in `Compact` for ~1 second before retracting (steady-state focused `done` remains suppressed).
  - When `window.active == true` and the user is looking at a different **Space**/tab, update `Compact` ears quietly without expanding over Herdr.
- **Preview mode**: Menu Bar preview toggles inject a synthetic preview **Agent Status** (`blocked`, `done`, or `working`) through the same presentation pipeline so the user can inspect expressions and layout without live Herdr events.

### Native macOS Windowing, Mouse Tracking & Avatar Rendering

- **Panel configuration**: Borderless, non-activating `NSPanel` (`[.borderless, .nonactivatingPanel]`), transparent background, window level above menu bar (`mainMenuWindow + 3`), `collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]`, overriding `constrainFrameRect(_:to:)` to return `frameRect` verbatim so macOS does not push the panel below the menu bar.
- **Space-swipe & CPU discipline**:
  - When `Notch Mode == Hidden` over a physical notch, the surface draws with `opacity(0)` and pauses any `TimelineView` animation (0 fps, 0% CPU).
  - Dynamic mouse polling adapts frequency by proximity and state (60 Hz when expanded or near the island, 8 Hz when idle/far, 0 Hz when screen is asleep/locked) and toggles `ignoresMouseEvents` strictly against the live visible island rect so transparent areas are always click-through.
  - Animated **Avatar** (`CapriSprites` + `TimelineView`) plays bundled 24-frame Capri sprite sheets (`2048×576`, `256×192` per frame) at 8 fps, avoiding 120 Hz ProMotion CPU burn.
- **Native spring animations**:
  - Enter/exit (`reveal`) and expand/collapse (`expansion`) transitions are driven by native SwiftUI `.spring(...)` animations over an `Animatable` dual-axis view, synced to display refresh rate with smooth mid-flight reversal and a graceful exit animation before ordering the panel out.
- **Multi-monitor & non-notch fallback**:
  - Detect physical notch via `screen.safeAreaInsets.top > 0` and compute notch width from `auxiliaryTopLeftArea` / `auxiliaryTopRightArea`.
  - Follow Mouse switches the target screen only while collapsed (`Hidden` or `Compact`), never while `Expanded`.
  - On non-notched displays, render a centered top-edge rounded black pill and keep the collapsed hover hit-rect strictly within the menu-bar height so it never intercepts clicks on app toolbars below.
- **Jump-to-Herdr execution**:
  - Clicking an **Agent** row activates Herdr via `NSWorkspace.shared.openApplication` (avoiding `NSRunningApplication.activate()`, which macOS 14+ ignores from non-activating `LSUIElement` panels) and invokes `~/.local/bin/herdr-app do agent.focus --terminal <address>`.
- **Sprite-sheet Avatar visuals**:
  - Pure black `#000000` background matching the hardware notch; renders pre-rendered Capri sprite sheets (`blocked`, `done`, `working`, 24 frames each at `256×192`, bundled in app resources and played at 8 fps via `TimelineView`).
  - Distinct per-status expressions and Gruvbox-aligned palette cues: `blocked` (`#fb4934` / `#fabd2f`, red `!` cue), `done` (`#b8bb26`), and `working` (`#83a598`).
- **Packaging & Menu Bar**:
  - `LSUIElement = true` (no Dock icon), native `NSStatusItem` rendered with a custom CoreGraphics monochrome Capri silhouette template icon (auto-adapting to light/dark menu bars), showing bridge connection status (including startup errors), expression preview toggles, Launch at Login (`SMAppService.mainApp`), muted audio status, and Quit.
  - Audio is muted by default (settings toggle reserved for future opt-in).
  - Build script bundles the SwiftPM release binary into a standard `.app` bundle and provides a one-step setup to install `notch-bridge` into `~/.config/herdr-app/`.

## Testing Decisions

### What Makes a Good Test

- Tests verify **external observable behavior** (given bridge snapshots, user interactions, and elapsed time, what `NotchPresentation` state and focus commands are produced), never internal private helpers or SwiftUI view internals.
- Tests are deterministic and fast: time-dependent behaviors (focused `done` 1-second flash, hover enter/leave delays, bridge disconnect staleness) are driven by an injected virtual clock rather than real `sleep` calls.
- Side effects that cross OS boundaries (launching/activating Herdr App and running `herdr-app do agent.focus`) are injected at the single top-level boundary and asserted via recorded calls.

### Testing Seams & Modules Covered

1. **Primary Seam — `NotchController` (`HerdrNotchCore` via `swift test`)**:
   - Feeds bridge snapshots, pointer/click/dismiss/preview events, and virtual clock ticks into `NotchController` and asserts on the resulting `NotchPresentation` and recorded focus actions.
   - Covers: urgency sorting (`blocked` > `done` > `working`, `idle` excluded), `blocked` persistent hold + red `!` flag, `done` staying in `Compact` until hovered/clicked, `working` quiet `Compact` display, frontmost Herdr behavior (focused `blocked` staying visible until resolved, focused `done` flashing ~1 second before retracting, different-space quiet `Compact` update), `Dismissal` silencing + dimmed row retention + re-alert on subsequent status change, automatic clear on Herdr-side resolution, heartbeat disconnect timeout, and screen geometry / Follow Mouse switching rules (notched vs non-notched display).
2. **Loopback HTTP Integration Seam (`HerdrNotchCore` via `swift test`)**:
   - Sends real `POST /state` and `GET /health` HTTP requests over `127.0.0.1` to the embedded server and verifies valid snapshots update `NotchController` while malformed payloads are safely rejected without crashing or corrupting state.
3. **Herdr Mod Seam (`herdr-app check`)**:
   - Runs `herdr-app check` against `notch-bridge` to confirm clean load, valid initial render, and zero side effects when `checking()` is `true`.
4. **Thin AppKit / SwiftUI Shell**:
   - Verified via `swift build` and manual visual inspection using the Menu Bar's built-in `blocked` / `done` / `working` preview toggles on notched and external displays.

### Prior Art

- Greenfield repository (no existing test suite yet). Follows the pure state-machine and screen-geometry testing separation observed in the `reff/coucou` reference architecture while keeping the test surface consolidated to one primary controller seam.

## Out of Scope

- Inline chat input, prompt boxes, or sending arbitrary text/keystrokes to **Agent** terminals from the notch.
- Inline tool permission approval (`Allow` / `Deny` / `Always`) or interactive multiple-choice question cards inside the notch.
- Machine or **Machine Group** (`工作` / `私人`) grouping, filtering, or badges inside the notch UI.
- Direct patching of Claude Code, Codex, or other agent CLI hook configuration files (all status ingestion goes exclusively through Herdr).
- Built-in audio playback enabled by default (Herdr App owns notification sounds).
- Desktop floating pet/window modes, voice/dictation, file drag-and-drop, or third-party integrations (mail, chat, music, CI pollers).
- iOS companion app, Windows/Linux ports, or Mac App Store sandboxing.

## Further Notes

- Reference repository `reff/coucou` was scouted for proven macOS notch `NSPanel` recipes (`constrainFrameRect`, `mainMenuWindow + 3`, `NSWorkspace.shared.openApplication`, Space-swipe `opacity(0)`, adaptive mouse polling, 30 fps compact animation cap) and anti-patterns to avoid. `reff/` should be added to `.gitignore` so the reference clone stays untracked.
- The **Avatar** uses bundled animated Capri sprite sheets (`blocked`, `done`, `working`) rather than procedural vectors, and can be inspected anytime via the Menu Bar expression preview toggles.
