# Idle Hover Capri — Hidden 狀態滑入展開與無口版 Idle 動畫

Status: ready-for-agent

## Problem Statement

目前 `herdr-notch` 在沒有任何非 `idle` **Agent**（或全部提醒皆已 **Dismissal**、或尚未連上 Herdr）時會進入 **Hidden**（**Notch Mode**）並停用滑鼠偵測。使用者即使將游標移到動態劉海，也看不到 **Avatar**（Capri）或確認目前連線與 **Agent** 狀態。

## Solution

讓 **Hidden** 狀態支援滑鼠懸停直接展開 **Expanded** 卡片，並新增專屬的無口版 `idle` **Avatar** 動畫：

- **全 Hidden 狀態皆可滑入展開**：不論目前是已連線但所有 **Agent** 皆為 `idle`、非 `idle` **Agent** 全數被 **Dismissal**／抑制，或是尚未連上 Herdr（`disconnected`），將游標停留在劉海熱區 `0.14s` 即直接展開成 **Expanded** 卡片；移開後維持 `0.5s` grace period 收合回 **Hidden**（若期間有新的未處理提醒則收合至 **Compact**）。
- **實體劉海與無劉海螢幕一致體驗**：實體劉海螢幕以實體劉海區域（`notchWidth × topHeight`）為觸發熱區；無實體劉海的外接螢幕以上方選單列正中央（`200 × menuBarHeight`）為隱形觸發熱區，**Hidden** 期間視窗維持隱藏且完全點擊穿透。
- **專屬無口版 `idle` Avatar 動畫**：新增 `AvatarExpression.idle`，視覺為沒有嘴巴的 Capri 綠面罩造型，8 fps、56 幀（7 秒循環）：前 5 秒自然眨眼待機，接著流暢眨單眼（wink，參考 `.scratch/idle-hover-capri/reference-wink.png`）後回到睜眼無縫循環。若 `idle-sheet-2048x1344.png` 尚未就位，暫時 fallback 至 `done` sprite sheet。
- **Expanded 卡片空狀態與全 Dismiss 呈現**：
  - 無未處理提醒時（空狀態或全數 **Dismissal**），左側固定顯示 `idle` **Avatar** 與 `Idle` badge（Gruvbox 中性灰 `#a89984`）。
  - 右側若有已 **Dismissal** 的 **Agent** 則照常列出（半透明、可點擊聚焦）；若無任何非 `idle` **Agent** 則顯示純文字狀態（無按鈕）：已連線顯示 `No active agents`，未連線顯示 `Waiting for Herdr`。
- **選單列預覽**：選單列新增 `Preview Idle`，方便直接檢查 `idle` 動畫在 **Compact** 與 **Expanded** 下的表現。

## Implementation Decisions

### Core State Machine (`HerdrNotchCore`)

- **`AvatarExpression`**: 新增 `case idle`。
- **`NotchController`**:
  - `setHovering(_:at:)` 與 `tick(at:)`：當 `state.mode == .hidden` 且 `hovering == true` 時，啟動 `hoverEnterDelay`（`0.14s`）；到期後若仍在 hover，設 `isUserExpanded = true` 直接進入 `.expanded`。
  - `recomputeState(at:)`：允許 `isUserExpanded == true` 時即使 `presented.isEmpty` 或 `latestSnapshot == nil`（`disconnected`）仍維持 `.expanded`；此時若 `alertable.isEmpty`，`avatar` 設為 `.idle`（不再 fallback 到已 **Dismissal** 的 **Agent** 表情）。
  - `preview` 支援 `.idle`：選單列預覽 `idle` 時 `agents` 為空陣列，`avatar` 為 `.idle`，`mode` 依 `isUserExpanded` 在 `.compact` 與 `.expanded` 間切換。
  - `update(screens:pointer:mode:)`：在 `.hidden` 模式下計算非空 `hitRect`（實體劉海為 `notchWidth × topHeight`，無實體劉海為頂端正中央 `200 × menuBarHeight`），供 `NotchPanelController` 判斷是否滑入熱區與近距離輪詢。

### macOS Panel, Polling & Sprite Rendering (`HerdrNotchApp`)

- **`NotchPanelController`**:
  - 在 `.hidden` 模式下（包含 `disconnected`），不顯示視窗（`orderOut`、`ignoresMouseEvents = true`），但透過 `controller.update(screens:pointer:mode:.hidden)` 取得目標螢幕與 `hitRect` 偵測滑鼠懸停並排程自適應輪詢（靠近頂端中央熱區 60 Hz、遠離時 8 Hz、休眠／鎖屏 0 Hz）。
  - 偵測到 `setHovering(true)` 觸發 `.expanded` 後，沿用既有 native spring 動畫展開，滑開超過 `0.5s` 後收合回 `.hidden`。
- **`CapriSprites` & `CapriAvatar`**:
  - 支援依 `AvatarExpression` 設定各自 sprite sheet 尺寸與幀數：`blocked` / `done` / `working` 維持 `2048×576`（8×3 = 24 幀，8 fps）；`idle` 為 `2048×1344`（8×7 = 56 幀，8 fps = 7.0 秒）。
  - 若 `idle-sheet-2048x1344.png` 尚未存在或載入失敗，`CapriSprites` 自動 fallback 回 `done` 的幀列，確保永不渲染空白。
- **`NotchView`**:
  - `expanded` 右側清單在 `state.agents.isEmpty` 時顯示置中純文字空狀態：`state.connection == .connected ? "No active agents" : "Waiting for Herdr"`。
  - `compact` 右耳數量列排除 `idle`（只統計 `blocked` / `done` / `working`）。

### Idle Sprite Sheet Specification (`Sources/HerdrNotchApp/Resources/idle-sheet-2048x1344.png`)

- **尺寸與格線**：`2048 × 1344` px PNG，8 欄 × 7 列 = 56 幀，每幀 `256 × 192` px，row-major 順序。
- **風格與色彩**：完全對齊 `done-sheet-2048x576.png` 的純黑 `#000000` 背景、幾何銳利向量風格、鮮綠面罩與藍白虹膜瞳孔，但**移除白色鋸齒嘴巴**（無口版 Capri），面罩垂直置中微調使構圖平衡。
- **時間軸（8 fps，共 56 幀 = 7.0 秒）**：
  - 幀 `0..39`（5.0 秒）：平靜待機睜眼，穿插 2 次自然雙眼眨眼（例如約 1.5s 與 3.6s 處各快速眨眼一次）。
  - 幀 `40..55`（2.0 秒）：右眼平滑閉合成單眼 wink（對齊 `.scratch/idle-hover-capri/reference-wink.png` 的弧線造型，左眼維持睜開看前方），保持 wink 約 1.25 秒後平滑張開回到幀 0 狀態，達成無縫循環。

## Testing Decisions

- **`NotchControllerTests`（`HerdrNotchCore`）**：
  - 測試從 `Hidden`（全 `idle`、全 **Dismissal**、`disconnected` 三種情境）hover `0.14s` 後直接進入 `Expanded`，`avatar == .idle`，移開 `0.5s` 後收合回 `Hidden`。
  - 測試未滿 `0.14s` 移開不展開。
  - 測試全 **Dismissal** 狀態下展開時 `avatar == .idle` 且 `agents` 仍包含已 **Dismissal** 的列。
  - 測試 `Hidden` 展開期間若有新 `working`/`blocked` **Agent** 到達，維持 `Expanded` 並即時切換 `avatar`，移開後收合至 `Compact`。
  - 測試 `Hidden` 模式下實體劉海與無實體劉海螢幕的 `hitRect` 幾何位置與尺寸。
  - 測試 `Preview Idle` 的狀態與切換。
- **驗證**：執行 `make check`（`make lint` + `make test`）與 `swift build`，並視覺檢視生成的 `idle-sheet-2048x1344.png`。
