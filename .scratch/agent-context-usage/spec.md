# Agent Context Usage — 終端機狀態列解析與劉海警示指標

Status: ready-for-agent

## Problem Statement

使用者在 Herdr 中同時運作多個 **Agent**（涵蓋 `agy`、`claude`、`codex`，並橫跨本機與遠端機器）時，`herdr-notch` 目前僅呈現每個 **Agent** 的 **Agent Status** 與經過時間。當某個 **Agent** 的 **Context Usage** 悄悄升高至警戒區間（15% 以上或 20% 以上）時，使用者無法在動態劉海一眼察覺，必須逐一切回每個 **Space** 查看終端機底部狀態列，才能決定是否需要收斂任務、整理交接或開新對話。

## Solution

從 Herdr 終端機畫面讀取各 **Agent** 統一格式的底部狀態列（`Ctx [...] N%`），將每個 **Agent** 的 **Context Usage** 透過既有 bridge 同步到 `herdr-notch`，並在 **Expanded** 列表與 **Compact** 模式呈現分級視覺提示：

- **零設定跨 Agent 與跨機器擷取**：由 `notch-bridge` Mod 採用混合策略讀取終端機畫面（優先使用 attached terminal view 讀取，無 view 時 fallback 至 `hc read` 讀取背景 **Space** 與遠端機器），並由下往上解析 `Ctx [...] N%`，統一支援 `agy`、`claude`、`codex`。
- **Expanded 卡片即時百分比指標**：在 **Expanded** 卡片的每一列 **Agent** 中，於經過時間（例如 `8m`）左側顯示精簡百分比（例如 `6%`、`16%`、`24%`），並依 Gruvbox Dark 色盤分級著色（`0–14%` 柔和白灰、`15–19%` 黃色、`≥20%` 紅色）；讀不到時自動隱藏不佔位。
- **Compact 模式高佔用紅燈警示**：當有活躍且未 **Dismissal** 的 **Agent** 達到紅色門檻（`≥20%`）時，**Compact** 右耳在既有狀態計數旁額外顯示紅色 `▲ <數量>`（例如紅色 `▲ 1`），讓使用者不必展開劉海也能立即注意到高佔用風險。

## User Stories

1. As a Herdr user monitoring multiple **Agents**, I want `herdr-notch` to display each **Agent**'s **Context Usage** percentage next to its elapsed time in **Expanded** mode, so that I can gauge how full each **Agent** is without switching **Spaces**.
2. As a Herdr user running `agy`, `claude`, and `codex` side by side, I want **Context Usage** to be parsed from their shared `Ctx [...] N%` terminal status line without configuring per-agent hooks, so that all three **Agents** work out of the box.
3. As a Herdr user working across multiple **Spaces** and remote machines, I want background and remote **Agents** to still report their **Context Usage** via fallback screen reads when no terminal view is attached, so that off-screen **Agents** never go blind.
4. As a Herdr user glancing at an **Expanded** card, I want the **Context Usage** percentage placed immediately to the left of the elapsed time (`8m`), so that the right edge of every row stays aligned on the timer and dismiss button.
5. As a Herdr user scanning for early context bloat, I want **Context Usage** from `0%` to `14%` rendered in subtle muted gray-white, so that healthy **Agents** do not compete for visual attention.
6. As a Herdr user watching for rising context consumption, I want **Context Usage** from `15%` to `19%` highlighted in Gruvbox yellow, so that I get an early warning before it becomes critical.
7. As a Herdr user avoiding degraded **Agent** performance, I want **Context Usage** at or above `20%` highlighted in Gruvbox red, so that critical **Agents** stand out immediately.
8. As a Herdr user monitoring **Agents** across all active states, I want **Context Usage** shown on `working`, `blocked`, and `done` **Agents** alike (including **Dismissal** rows shown dimmed in **Expanded**), so that I can inspect occupancy regardless of **Agent Status**.
9. As a Herdr user with a freshly started `codex` or an unsupported **Agent** that has not rendered a `Ctx` status line yet, I want the **Context Usage** slot hidden completely rather than showing a placeholder, so that rows stay clean and uncluttered.
10. As a Herdr user whose **Agent** temporarily hides its status line while redrawing, opening a menu, or compacting, I want the last parsed **Context Usage** to remain cached until a new percentage appears or the **Agent** exits, so that the indicator does not flicker on and off.
11. As a Herdr user whose **Agent** finishes or disappears from Herdr, I want its cached **Context Usage** entry evicted, so that stale readings never leak into future terminals or accumulate in memory.
12. As a Herdr user keeping the notch in **Compact** mode while coding, I want a red `▲ <count>` cue shown beside the status counts in the right ear whenever any active, non-dismissed **Agent** reaches `≥20%` **Context Usage**, so that I notice critical occupancy without hovering to expand.
13. As a Herdr user who intentionally **Dismissal**-silenced a `blocked` or `done` **Agent**, I want that dismissed **Agent** excluded from the **Compact** red `▲` count, so that dismissing an alert truly silences its **Compact** cue.
14. As a Herdr user with only `idle` **Agents** (even if one is at `≥20%`), I want **Notch Mode** to stay **Hidden** and not surface a **Compact** red `▲` cue, so that idle **Agents** never interrupt me.
15. As a Herdr user with multiple remote SSH machines connected to Herdr, I want attached terminal views polled every 5 seconds and fallback `hc read` calls throttled to every 10 seconds without overlapping in-flight requests, so that **Context Usage** stays fresh without causing CPU or SSH spikes.
16. As a Herdr user whose **Agent**'s chat transcript happens to mention text resembling `Ctx [...] N%`, I want the parser to scan from the bottom of the terminal screen upward and take the first match, so that the real footer status line always wins over earlier output.
17. As a Herdr user upgrading `herdr-notch` or `notch-bridge` independently, I want the bridge snapshot's `contextUsage` field to be optional and backwards-compatible, so that older snapshots without `contextUsage` still decode cleanly without breaking live sync.

## Implementation Decisions

### Bridge Mod (`notch-bridge`)

- **Parser**: Extract **Context Usage** from terminal lines by scanning bottom-up and matching the pattern `/Ctx\s+\[[^\]]+\]\s+(\d+)%/`, parsing the captured integer (clamped to `0...100`). Bottom-up scanning guarantees the live footer status line wins over any matching text in scrollback or conversation output.
- **Hybrid polling & throttling**:
  - For each non-`idle` **Agent**, attempt to read the bottom rows via Herdr's attached-view reader (`terminalRows`) at most once every **5 seconds** per **Agent**.
  - When `terminalRows` returns `null` (background **Space**/tab or unattached view), fall back to invoking `hc read <address>` (current screen only, no scrollback history) asynchronously at most once every **10 seconds** per **Agent**.
  - Guard fallback reads per **Agent** address with an in-flight flag so slow remote SSH responses never queue overlapping `hc read` processes.
- **Sticky cache**: Maintain an in-memory map keyed by **Agent** address storing the last parsed **Context Usage** integer and poll timestamps. If a read succeeds without finding a `Ctx` line, retain the previously cached value; evict entries whose **Agent** address is no longer present in `agents()`. When an async fallback read produces a newly changed **Context Usage**, trigger an observation/publish pass so the update reaches `herdr-notch` promptly without waiting for the next heartbeat.
- **Bridge contract**: Extend each serialized **Agent** object in the bridge snapshot with `contextUsage: number | null`. Changes to `contextUsage` are included in change detection so updates publish immediately while unchanged snapshots continue respecting the 10-second heartbeat.

### Core Domain Model & State Machine (`HerdrNotchCore`)

- **Snapshot & presentation models**:
  - Add `contextUsage: Int?` (defaulting to `nil`) to `AgentSnapshot` and `PresentedAgent`, preserving `withStatus(_:)` propagation and backwards-compatible JSON decoding when `contextUsage` is omitted or `null`.
  - Introduce a `ContextUsageLevel` classification helper derived from `Int`: `0...14` → `.normal`, `15...19` → `.warning`, `20...` → `.critical`.
- **Compact critical count**:
  - Expose `criticalContextCount: Int` on `NotchState` (or compute from the controller's `alertable` **Agents**), counting **Agents** that are non-`idle`, not suppressed (focused `done`), not **Dismissal**-silenced, and have `contextUsage >= 20`.
  - `Hidden` vs `Compact` mode transitions remain driven exclusively by `alertable` **Agents**; `idle` or **Dismissal**-silenced **Agents** with `≥20%` **Context Usage** never wake the notch from **Hidden** and never increment `criticalContextCount`.
  - Respect ADR 0001 (read-and-focus only, no inline I/O) and ADR 0002 (Herdr Mod push bridge), and record ADR 0003 explaining the terminal-screen parsing trade-off.

### macOS Presentation (`HerdrNotchApp`)

- **Color mapping (Gruvbox Dark)**:
  - `.normal` (`0–14%`): white at 56% opacity (matching the elapsed timer).
  - `.warning` (`15–19%`): Gruvbox yellow (`#fabd2f`).
  - `.critical` (`≥20%`): Gruvbox red (`#fb4934`, matching `blocked`).
- **Expanded `AgentRow`**:
  - Render `<N>%` in 11pt monospaced font directly to the left of the elapsed timer when `agent.contextUsage` is non-`nil`.
  - Omit the view completely when `agent.contextUsage` is `nil` so no empty space or placeholder is shown.
  - Provide clear accessibility labeling (e.g. `Context usage N percent`).
- **Compact right ear**:
  - When `state.criticalContextCount > 0`, render a red `▲ <count>` cue alongside the existing `AvatarExpression.summaryCases` counts in the right ear, keeping typography consistent (11pt semibold monospaced) and maintaining compact layout fit.

## Testing Decisions

### What Makes a Good Test

Tests must verify observable external behavior at module boundaries rather than internal helper functions or private state. Prefer existing top-level seams with injected clocks and transport/reader boundaries so refactors inside the parser, cache, or controller do not break tests.

### Modules & Seams to Test

1. **`notch-bridge` publisher (Node test runner)**:
   - **Seam**: Existing `createPublisher` factory, extended with optional injected `readRows` and `readFallback` readers alongside `post` and `now`.
   - **Prior art**: Existing publisher snapshot, deduplication, heartbeat, and retry tests in the `notch-bridge` test suite.
   - **Coverage**:
     - Parses `Ctx [...] N%` across `agy`, `claude`, and `codex` status line samples, scanning bottom-up so earlier transcript text is ignored.
     - Emits `contextUsage: null` when no `Ctx` line has ever been seen (e.g., fresh `codex`).
     - Throttles `readRows` to 5 seconds and fallback `readFallback` to 10 seconds when `readRows` returns `null`, without overlapping in-flight fallback calls.
     - Retains cached `contextUsage` when a subsequent read temporarily misses the `Ctx` line, updates when a new percentage appears, and evicts cache when the **Agent** leaves the list.
     - Publishes immediately when `contextUsage` changes while staying quiet when unchanged until the 10-second heartbeat.
2. **`HerdrNotchCore` bridge decoding & state machine (Swift Testing)**:
   - **Seam**: Existing `NotchBridgeServer` HTTP `/state` ingestion and `NotchController.receive(_:at:)` state transitions.
   - **Prior art**: Existing `NotchBridgeServerTests` and `NotchControllerTests` / `NotchStateMachineTests`.
   - **Coverage**:
     - Decodes `contextUsage` when present and decodes cleanly to `nil` when omitted or `null` in legacy payloads.
     - Classifies boundary values accurately (`0`, `14` → normal; `15`, `19` → warning; `20`, `100` → critical).
     - Computes `criticalContextCount` for active non-dismissed **Agents** at `≥20%`, excluding `idle`, suppressed focused `done`, and **Dismissal**-silenced **Agents**, and verifies `idle` / dismissed `≥20%` **Agents** do not wake **Notch Mode** from **Hidden**.
3. **App build & visual check**:
   - Run `make check` (`make lint` + `make test`) and `swift build`, plus manual visual verification of **Compact** (`▲ <count>`) and **Expanded** (`<N>%` left of timer) across all three threshold colors.

## Out of Scope

- Reading provider-specific session transcript files (e.g., `~/.claude/projects/*.jsonl`) or patching per-agent hooks / `hc label`.
- Displaying token counts, capacity limits (e.g., `120k/200k`), or provider rate-limit windows (`5h` / `7d`).
- User-configurable warning/critical percentage thresholds or custom regex settings in UI.
- Changing **Avatar** expression, playing sounds, or waking the notch from **Hidden** based solely on **Context Usage**.
- Interactive context actions from the notch (e.g., triggering compaction or handoff), which remain excluded per ADR 0001.

## Further Notes

- Live experiments on this machine confirmed all three target **Agents** emit the exact same `Ctx [<10-char bar>] <N>%` fragment in their footer status line, with `codex` omitting the fragment until the first turn completes.
- `GLOSSARY.md` has been updated with the **Context Usage** term, and ADR 0003 documents the rationale for terminal-screen parsing over per-agent hooks.
