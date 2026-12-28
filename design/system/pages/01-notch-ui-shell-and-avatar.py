from components.doc import render_card, render_grid, render_page, render_section
from components.menubar import render_menubar_dropdown
from components.notch import (
    render_agent_row,
    render_compact_notch,
    render_expanded_notch,
    render_hidden_notch,
    render_screen_frame,
)


def render(css: str) -> str:
    mode_top_cards = [
        render_card(
            "Hidden",
            "全部 Agent 為 idle 或未開啟預覽時，面板透明度為 0，動畫停止在 0 fps。",
            render_screen_frame(
                render_hidden_notch("macbook"),
                size_class="screen-frame--short",
            ),
            "切換 macOS Space 時不會出現黑色矩形殘影。",
        ),
        render_card(
            "Compact",
            "左耳顯示最高緊急度的 Avatar，右耳顯示各狀態符號與數量。",
            render_screen_frame(
                render_compact_notch(
                    "blocked",
                    [("blocked", 1), ("working", 2)],
                    variant="macbook",
                    show_badge=True,
                ),
                size_class="screen-frame--short",
            ),
            "blocked 狀態常駐不自動收合。Avatar 以 8 fps 循環播放。",
        ),
    ]
    mode_expanded_cards = [
        render_card(
            "Expanded（MacBook 實體瀏海）",
            "滑鼠移入或點擊側耳後向下展開卡片，左側為放大版 Avatar，右側為平鋪清單。",
            render_screen_frame(
                render_expanded_notch(
                    "blocked",
                    [
                        render_agent_row("blocked", "herdr-notch", "claude · notch panel", "2m"),
                        render_agent_row("done", "billing-api", "codex · webhook tests", "35s"),
                        render_agent_row("working", "docs-site", "claude · update guide", "4m"),
                    ],
                    variant="macbook",
                    show_badge=True,
                ),
                size_class="screen-frame--tall",
            ),
            "Avatar 以 8 fps 循環播放。不搶走目前應用程式的鍵盤焦點。",
        ),
        render_card(
            "Expanded（無瀏海外接螢幕）",
            "展開時維持四角圓角與微弱亮邊，與淺色或深色桌面保持清晰邊界。",
            render_screen_frame(
                render_expanded_notch(
                    "done",
                    [
                        render_agent_row("done", "herdr-notch", "claude · build app", "12s"),
                        render_agent_row("working", "herdr-core", "codex · unit tests", "3m"),
                    ],
                    variant="external",
                ),
                size_class="screen-frame--tall",
            ),
            "Follow Mouse 只在收合時切換螢幕，展開中固定在目前螢幕。",
        ),
    ]
    modes_section = render_section(
        "Notch Mode 三種狀態",
        "從完全隱藏到側耳常駐，再到展開卡片的完整視覺轉換。",
        render_grid(2, mode_top_cards) + render_grid(2, mode_expanded_cards),
    )

    compact_cards = [
        render_card(
            "Blocked 優先",
            "同時存在 blocked 與 working 時，Avatar 顯示紅琥珀警戒眼與紅色 !。",
            render_screen_frame(
                render_compact_notch(
                    "blocked",
                    [("blocked", 1), ("working", 2)],
                    variant="macbook",
                    show_badge=True,
                ),
                size_class="screen-frame--short",
            ),
            "右耳以 ! 與 • 區分狀態數量，不單靠顏色辨識。",
        ),
        render_card(
            "Done 提示",
            "無 blocked 且有 done 時，Avatar 切換為亮綠長方形、鈷藍雙眼與白色鋸齒大笑。",
            render_screen_frame(
                render_compact_notch(
                    "done",
                    [("done", 1), ("working", 1)],
                    variant="macbook",
                ),
                size_class="screen-frame--short",
            ),
            "剛進入 done 時短暫展開數秒，之後收回此側耳樣式。",
        ),
        render_card(
            "Working 常駐",
            "僅有 working 時，Avatar 呈現藍綠長方形與皺眉半瞇專注眼，不主動展開干擾操作。",
            render_screen_frame(
                render_compact_notch(
                    "working",
                    [("working", 3)],
                    variant="macbook",
                ),
                size_class="screen-frame--short",
            ),
            "右耳僅顯示進行中的數量。",
        ),
        render_card(
            "單一 Blocked（Menu Bar 預覽模式）",
            "從 Menu Bar 開啟 Preview Blocked 時，左耳顯示警戒表情與 !，右耳顯示單筆計數。",
            render_screen_frame(
                render_compact_notch(
                    "blocked",
                    [("blocked", 1)],
                    variant="macbook",
                    show_badge=True,
                ),
                size_class="screen-frame--short",
            ),
            "無須連接 Herdr 即可直接檢視表情與側耳比例。",
        ),
    ]
    compact_section = render_section(
        "Compact 側耳表情與計數",
        "多個 Agent 同時活動時，左耳 Avatar 固定呈現最高緊急度（blocked > done > working）。",
        render_grid(2, compact_cards),
    )

    expanded_cards = [
        render_card(
            "滑鼠懸停在列上（準備跳轉）",
            "整列亮起 #1d2021 底色，點擊後喚醒 Herdr 並聚焦該 Agent。",
            render_screen_frame(
                render_expanded_notch(
                    "blocked",
                    [
                        render_agent_row("blocked", "herdr-notch", "claude · notch panel", "2m", hovered=True),
                        render_agent_row("done", "billing-api", "codex · webhook tests", "35s"),
                        render_agent_row("working", "docs-site", "claude · update guide", "4m"),
                    ],
                    variant="macbook",
                    show_badge=True,
                ),
                size_class="screen-frame--tall",
            ),
            "非啟用面板（nonactivatingPanel）仍可直接觸發點擊事件。",
        ),
        render_card(
            "懸停在 × 與 Dismissal 後的淡化列",
            "第 1 列滑鼠停在 × 上，第 3 列已完成本地 Dismissal，保留於清單並以淡化與標籤呈現。",
            render_screen_frame(
                render_expanded_notch(
                    "done",
                    [
                        render_agent_row("done", "billing-api", "codex · webhook tests", "35s", hovered=True, dismiss_hovered=True),
                        render_agent_row("working", "docs-site", "claude · update guide", "4m"),
                        render_agent_row("blocked", "infra-ops", "claude · terraform plan", "9m", dismissed=True),
                    ],
                    variant="macbook",
                ),
                size_class="screen-frame--tall",
            ),
            "所有 blocked 都解除後，Avatar 自動降級為下一個最高緊急度（此處為 done）。",
        ),
    ]
    expanded_section = render_section(
        "Expanded 卡片互動狀態",
        "靜態對照列懸停、關閉按鈕懸停，以及本地 Dismissal 後的降級表現。",
        render_grid(2, expanded_cards),
    )

    display_cards = [
        render_card(
            "MacBook 實體瀏海（滑鼠命中區）",
            "藍色虛線框表示滑鼠命中區，透明區域完全 click-through。",
            render_screen_frame(
                render_compact_notch(
                    "working",
                    [("working", 2)],
                    variant="macbook",
                ),
                size_class="screen-frame--short",
                overlay_html='<div class="hit-rect-overlay"></div>',
            ),
            "左右耳貼齊實體瀏海兩側，總高度固定為 34 px。",
        ),
        render_card(
            "無瀏海外接螢幕（Compact 膠囊命中區）",
            "置中繪製純黑圓角膠囊，命中區嚴格留在選單列高度內，不往下擋住應用程式工具列。",
            render_screen_frame(
                render_compact_notch(
                    "working",
                    [("working", 2)],
                    variant="external",
                ),
                size_class="screen-frame--short",
                overlay_html='<div class="hit-rect-overlay hit-rect-overlay--external"></div>',
            ),
            "Hidden 時外接螢幕不繪製任何元素。",
        ),
    ]
    display_section = render_section(
        "滑鼠命中區與外接螢幕收合",
        "對照實體瀏海與外接無瀏海螢幕在收合時的點擊穿透範圍。",
        render_grid(2, display_cards),
    )

    edge_cards = [
        render_card(
            "單一 Agent 精簡高度",
            "只有 1 個活動 Agent 時，卡片高度隨內容收斂，不留多餘空白。",
            render_screen_frame(
                render_expanded_notch(
                    "working",
                    [
                        render_agent_row("working", "herdr-notch", "claude · swift build", "48s"),
                    ],
                    variant="macbook",
                ),
                size_class="screen-frame--tall",
            ),
            "無活動 Agent 時面板回到 Hidden，因此 Expanded 不會出現空清單。",
        ),
        render_card(
            "超長 Space 與程式名稱",
            "兩行文字各自單行截斷（ellipsis），右側經過時間與 × 按鈕維持固定寬度不擠壓。",
            render_screen_frame(
                render_expanded_notch(
                    "blocked",
                    [
                        render_agent_row(
                            "blocked",
                            "enterprise-payment-reconciliation-service",
                            "claude · refactor-idempotency-key-middleware-v2",
                            "1h 12m",
                        ),
                        render_agent_row(
                            "done",
                            "design-system-monorepo-workspace",
                            "codex · generate-static-accessibility-audit",
                            "18m",
                        ),
                    ],
                    variant="macbook",
                    show_badge=True,
                ),
                size_class="screen-frame--tall",
            ),
            "避免換行撐高列高或造成文字重疊。",
        ),
        render_card(
            "大量活動 Agent（6 筆以上）",
            "清單區域限定最大高度並於底部加上純黑漸層提示可捲動，左側 Avatar 保持垂直置中。",
            render_screen_frame(
                render_expanded_notch(
                    "blocked",
                    [
                        render_agent_row("blocked", "herdr-notch", "claude · panel focus", "2m"),
                        render_agent_row("blocked", "auth-service", "codex · token rotation", "6m"),
                        render_agent_row("done", "billing-api", "claude · stripe sync", "1m"),
                        render_agent_row("working", "web-console", "claude · table perf", "3m"),
                        render_agent_row("working", "docs-site", "codex · api reference", "5m"),
                        render_agent_row("working", "infra-ops", "claude · dns check", "11m"),
                    ],
                    variant="macbook",
                    show_badge=True,
                    scrollable=True,
                ),
                size_class="screen-frame--tall",
            ),
            "即使同時有多個 Agent，卡片仍不會遮擋螢幕中段的主要工作區。",
        ),
        render_card(
            "全部提醒已 Dismissed（剩餘 working）",
            "所有 blocked 與 done 都執行本地 Dismissal 後，Avatar 降級為 working，淡化列仍保留可查。",
            render_screen_frame(
                render_expanded_notch(
                    "working",
                    [
                        render_agent_row("working", "web-console", "claude · table perf", "3m"),
                        render_agent_row("blocked", "infra-ops", "claude · terraform plan", "9m", dismissed=True),
                        render_agent_row("done", "billing-api", "codex · webhook tests", "14m", dismissed=True),
                    ],
                    variant="macbook",
                ),
                size_class="screen-frame--tall",
            ),
            "日後若該 Agent 再次進入 blocked 或 done，舊 Dismissal 會自動失效並重新提醒。",
        ),
    ]
    edge_section = render_section(
        "內容邊界情況",
        "確認單筆精簡、長字串截斷、多筆捲動與全數 Dismissal 後的版面穩定度。",
        render_grid(2, edge_cards),
    )

    menu_cards = [
        render_card(
            "預設狀態（等待橋接）",
            "尚未啟動預覽時，顯示 Bridge 狀態佔位列，Clear Preview 為停用狀態，瀏海維持 Hidden。",
            render_screen_frame(
                render_hidden_notch("macbook"),
                size_class="screen-frame--menu",
                menubar_active=True,
                overlay_html=render_menubar_dropdown(
                    bridge_status="Waiting for Herdr",
                    bridge_connected=False,
                    active_preview=None,
                ),
            ),
            "無 Dock 圖示，所有測試與結束操作都從 Menu Bar 進入。",
        ),
        render_card(
            "開啟預覽與選單懸停",
            "Preview Blocked 已勾選，瀏海立即切為 Blocked 側耳，滑鼠正懸停在 Preview Done 上，Clear Preview 轉為可點選。",
            render_screen_frame(
                render_compact_notch(
                    "blocked",
                    [("blocked", 1)],
                    variant="macbook",
                    show_badge=True,
                ),
                size_class="screen-frame--menu",
                menubar_active=True,
                overlay_html=render_menubar_dropdown(
                    bridge_status="Waiting for Herdr",
                    bridge_connected=False,
                    active_preview="blocked",
                    hovered_item="done",
                ),
            ),
            "點選 Clear Preview (Hidden) 後立即清除合成預覽並收合瀏海。",
        ),
    ]
    menu_section = render_section(
        "Menu Bar 選單與表情預覽",
        "提供橋接狀態佔位、blocked / done / working 表情預覽切換、清除預覽與 Quit。",
        render_grid(2, menu_cards),
    )

    body = (
        modes_section
        + compact_section
        + expanded_section
        + display_section
        + edge_section
        + menu_section
    )
    return render_page(
        title="01 · Notch UI 外殼、Avatar 與 Menu Bar 預覽",
        kicker="Issue 01 · UI Design",
        subtitle="對應 .scratch/herdr-notch/issues/01-notch-ui-shell-and-avatar.md 的靜態視覺規格，涵蓋 Hidden / Compact / Expanded、三種表情、外接螢幕與 Menu Bar 選單。",
        body_html=body,
        css=css,
    )
