from components.avatar import render_avatar_filmstrip
from components.doc import render_card, render_grid, render_page, render_section
from components.notch import render_agent_row, render_status_pill


def render_swatches() -> str:
    swatches = [
        ("Notch Surface", "#000000", "--notch-bg"),
        ("Row Hover (Gruvbox Hard)", "#1d2021", "--notch-row-hover"),
        ("Divider (Gruvbox bg1)", "#282828", "--notch-divider"),
        ("Primary Text (Gruvbox fg1)", "#ebdbb2", "--fg-primary"),
        ("Secondary Text (Gruvbox fg3)", "#bdae93", "--fg-secondary"),
        ("Muted Text (Elapsed)", "#928374", "--fg-muted"),
        ("Dimmed Text (Dismissed)", "#887b6f", "--fg-dimmed"),
        ("Blocked Accent (Red)", "#fb4934", "--status-blocked"),
        ("Blocked Highlight (Amber)", "#fabd2f", "--status-blocked-amber"),
        ("Done Accent (Green)", "#b8bb26", "--status-done"),
        ("Working Accent (Blue)", "#83a598", "--status-working"),
        ("Menu Surface (macOS Dark)", "#262628", "--menu-bg"),
    ]
    items = []
    for name, hex_val, token in swatches:
        items.append(
            f"""
            <div class="swatch-item">
              <div class="swatch-color" style="background: {hex_val};"></div>
              <div class="swatch-meta">
                <p class="swatch-name">{name}</p>
                <p class="swatch-value">{hex_val} · {token}</p>
              </div>
            </div>
            """
        )
    return f'<div class="swatch-grid">{"".join(items)}</div>'


def render_tokens_table() -> str:
    rows = [
        ("Compact 高度", "34 px", "與 MacBook 實體瀏海齊平，外接螢幕降為 32 px 圓角膠囊"),
        ("實體瀏海寬度", "176 px", "實際執行時改由 NSScreen auxiliaryTopLeftArea 與 auxiliaryTopRightArea 計算"),
        ("Compact 側耳寬度", "66 px", "左耳放 Avatar，右耳放狀態符號與數量"),
        ("Expanded 卡片寬度", "424 px", "左欄 108 px 放放大版 Avatar，右欄放平鋪 Agent 清單"),
        ("Avatar 動畫影格率", "8 fps", "每種表情為 24 格 sprite sheet（3 × 8，2048 × 576 px，3 秒循環），Hidden 時停在 0 fps"),
        ("字體", "SF Pro / SF Mono", "Space 與程式名稱用 SF Pro，經過時間與計數用 SF Mono"),
        ("文字對比度", ">= 4.5:1", "所有文字在 #000000 背景上皆符合 WCAG AA，含 Dismissed 狀態的 #887b6f"),
    ]
    tr_html = "".join(
        f"<tr><td>{name}</td><td><code>{val}</code></td><td>{desc}</td></tr>"
        for name, val, desc in rows
    )
    return f"""
      <table class="token-table">
        <thead>
          <tr>
            <th>項目</th>
            <th>數值</th>
            <th>用途與規則</th>
          </tr>
        </thead>
        <tbody>{tr_html}</tbody>
      </table>
    """


def render(css: str) -> str:
    colors_section = render_section(
        "色彩系統",
        "以純黑 #000000 銜接實體瀏海，文字與狀態色沿用 Herdr 的 gruvbox-dark-hard-contrast 主題。",
        render_swatches(),
    )

    tokens_section = render_section(
        "尺寸與字體規範",
        "所有共用元件與後續頁面直接引用 theme.css 內定義的數值。",
        render_tokens_table(),
    )

    avatar_cards = [
        render_card(
            "Blocked",
            "Gruvbox 紅長方形底框、琥珀色同心圓警戒眼、張開白色鋸齒嘴與紅色驚嘆號，24 格呈現警戒彈跳與焦點收束。",
            f'<div class="avatar-stage-dark">{render_avatar_filmstrip("blocked")}{render_status_pill("blocked")}</div>',
            "直接疊在純黑底面上，無頭部輪廓。Compact 與 Expanded 皆以 8 fps 播放。",
        ),
        render_card(
            "Done",
            "亮綠長方形底框、鈷藍同心圓雙眼與白色鋸齒大笑，24 格循環穿插彎月閉眼笑臉。",
            f'<div class="avatar-stage-dark">{render_avatar_filmstrip("done")}{render_status_pill("done")}</div>',
            "眼型、嘴型與配色與 Blocked 清楚分開，不靠顏色也能辨識完成狀態。",
        ),
        render_card(
            "Working",
            "藍綠長方形底框、皺眉半瞇專注眼與細線鋸齒嘴，24 格呈現疲倦思考掃視與緩慢眨眼。",
            f'<div class="avatar-stage-dark">{render_avatar_filmstrip("working")}{render_status_pill("working")}</div>',
            "背景執行時保持低干擾，不顯示驚嘆號，同樣以 8 fps 循環。",
        ),
    ]
    avatar_section = render_section(
        "Avatar 表情元件（Capri · 8 fps 3 × 8 Sprite Sheet）",
        "以 Cyberpunk: Edgerunners 2 的 Capri 臉部幾何為原型，每種表情為 24 格（256 × 192 px，共 2048 × 576 px）純黑底素材，依最高緊急度切換（blocked > done > working）。",
        render_grid(3, avatar_cards),
    )

    row_stage_active = f"""
      <div class="notch-expanded notch-expanded--external" style="width: 100%; margin-top: 0;">
        <div class="agent-list">
          {render_agent_row("blocked", "herdr-notch", "claude · spec review", "3m")}
          {render_agent_row("done", "api-gateway", "codex · migrate auth", "42s")}
          {render_agent_row("working", "web-console", "claude · fix layout", "1m")}
        </div>
      </div>
    """

    row_stage_states = f"""
      <div class="notch-expanded notch-expanded--external" style="width: 100%; margin-top: 0;">
        <div class="agent-list">
          {render_agent_row("blocked", "herdr-notch", "claude · spec review", "3m", hovered=True)}
          {render_agent_row("done", "api-gateway", "codex · migrate auth", "42s", hovered=True, dismiss_hovered=True)}
          {render_agent_row("blocked", "infra-ops", "claude · terraform plan", "9m", dismissed=True)}
        </div>
      </div>
    """

    rows_section = render_section(
        "Agent 列元件與狀態標記",
        "每列以形狀加顏色標記狀態（驚嘆號圓點、打勾圓點、雙圈點），依序顯示 Space 名稱、程式與分頁名稱、經過時間與 × 按鈕。",
        render_grid(
            2,
            [
                render_card(
                    "一般狀態（依緊急度排序）",
                    "blocked 與 done 列右側顯示 × 按鈕，working 列保留對齊間距但不顯示 ×。",
                    row_stage_active,
                    "清單採平鋪排列，不顯示 machine 或群組標題。",
                ),
                render_card(
                    "互動與 Dismissed 狀態",
                    "第 1 列為整列 hover，第 2 列為 × 按鈕 hover，第 3 列為本地 Dismissal 後的淡化樣式。",
                    row_stage_states,
                    "Dismissed 列保留在清單內並加上文字標記，避免只靠降透明度表達狀態。",
                ),
            ],
        ),
    )

    body = colors_section + tokens_section + avatar_section + rows_section
    return render_page(
        title="Herdr Notch 設計系統總覽",
        kicker="00 · Design System",
        subtitle="共用色彩、尺寸、Avatar 表情與清單列元件的單一規格來源。",
        body_html=body,
        css=css,
    )
