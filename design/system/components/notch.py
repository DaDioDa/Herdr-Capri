from html import escape
from components.avatar import render_avatar


def render_status_indicator(status: str) -> str:
    if status == "blocked":
        return """<span class="agent-status-indicator" aria-label="Blocked">
          <svg width="14" height="14" viewBox="0 0 14 14" fill="none" xmlns="http://www.w3.org/2000/svg">
            <circle cx="7" cy="7" r="6" fill="#fb4934" />
            <rect x="6.2" y="3.3" width="1.6" height="4.6" rx="0.8" fill="#000000" />
            <circle cx="7" cy="10.1" r="1" fill="#000000" />
          </svg>
        </span>"""
    if status == "done":
        return """<span class="agent-status-indicator" aria-label="Done">
          <svg width="14" height="14" viewBox="0 0 14 14" fill="none" xmlns="http://www.w3.org/2000/svg">
            <circle cx="7" cy="7" r="6" fill="#b8bb26" />
            <path d="M4.2 7.1 L6.1 9 L9.8 5" stroke="#000000" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" />
          </svg>
        </span>"""
    return """<span class="agent-status-indicator" aria-label="Working">
      <svg width="14" height="14" viewBox="0 0 14 14" fill="none" xmlns="http://www.w3.org/2000/svg">
        <circle cx="7" cy="7" r="5" stroke="#83a598" stroke-width="1.8" />
        <circle cx="7" cy="7" r="2.2" fill="#83a598" />
      </svg>
    </span>"""


def render_menubar_icon(active: bool = False) -> str:
    cls = "macos-menubar-icon macos-menubar-icon--active" if active else "macos-menubar-icon"
    return f"""<span class="{cls}">
      <svg width="16" height="12" viewBox="0 0 16 12" fill="none" xmlns="http://www.w3.org/2000/svg">
        <path d="M1 3.5 L6.5 4.8 L5.2 7.5 L2 6.8 Z" fill="currentColor" />
        <path d="M15 3.5 L9.5 4.8 L10.8 7.5 L14 6.8 Z" fill="currentColor" />
        <path d="M4.5 9.5 L6 11 L7.5 9.5 L9 11 L10.5 9.5 L11.5 10.5" stroke="currentColor" stroke-width="1.2" stroke-linecap="round" stroke-linejoin="round" />
      </svg>
    </span>"""


def render_screen_frame(
    notch_html: str,
    size_class: str = "screen-frame--short",
    menubar_active: bool = False,
    overlay_html: str = "",
) -> str:
    return f"""
      <div class="screen-frame {size_class}">
        <div class="macos-menubar">
          <div class="macos-menubar-left">
            <span class="macos-menubar-app">Cursor</span>
            <span>File</span>
            <span>Edit</span>
          </div>
          <div class="macos-menubar-right">
            {render_menubar_icon(active=menubar_active)}
            <span>17:25</span>
          </div>
        </div>
        <div class="notch-anchor">
          {notch_html}
        </div>
        {overlay_html}
      </div>
    """


def render_hidden_notch(variant: str = "macbook") -> str:
    if variant == "external":
        return ""
    return '<div class="notch-hardware-only"></div>'


def render_compact_counts(counts: list[tuple[str, int]]) -> str:
    symbols = {
        "blocked": "!",
        "done": "✓",
        "working": "•",
    }
    parts = []
    for status, count in counts:
        parts.append(
            f'<span class="compact-count compact-count--{status}">'
            f'<span>{symbols[status]}</span><span>{count}</span>'
            f"</span>"
        )
    return "".join(parts)


def render_compact_notch(
    status: str,
    counts: list[tuple[str, int]],
    variant: str = "macbook",
    show_badge: bool = False,
) -> str:
    avatar_html = render_avatar(status, size="compact", show_badge=show_badge)
    counts_html = render_compact_counts(counts)
    if variant == "external":
        return f"""
          <div class="notch-compact notch-compact--external">
            <div class="notch-ear-left">{avatar_html}</div>
            <div class="notch-ear-right">{counts_html}</div>
          </div>
        """
    return f"""
      <div class="notch-compact">
        <div class="notch-ear-left">{avatar_html}</div>
        <div class="notch-ear-center"></div>
        <div class="notch-ear-right">{counts_html}</div>
      </div>
    """


def render_agent_row(
    status: str,
    space: str,
    program: str,
    elapsed: str,
    hovered: bool = False,
    dismiss_hovered: bool = False,
    dismissed: bool = False,
) -> str:
    row_classes = ["agent-row"]
    if hovered:
        row_classes.append("agent-row--hover")
    if dismissed:
        row_classes.append("agent-row--dismissed")

    if dismissed:
        trailing_html = '<span class="agent-dismissed-tag">Dismissed</span>'
    elif status in ("blocked", "done"):
        btn_cls = "agent-dismiss-btn agent-dismiss-btn--hover" if dismiss_hovered else "agent-dismiss-btn"
        trailing_html = f'<span class="{btn_cls}" aria-label="Dismiss">×</span>'
    else:
        trailing_html = '<span class="agent-dismiss-spacer"></span>'

    return f"""
      <div class="{" ".join(row_classes)}">
        {render_status_indicator(status)}
        <div class="agent-text">
          <span class="agent-space">{escape(space)}</span>
          <span class="agent-program">{escape(program)}</span>
        </div>
        <span class="agent-elapsed">{escape(elapsed)}</span>
        {trailing_html}
      </div>
    """


def render_status_pill(status: str) -> str:
    labels = {
        "blocked": "Blocked",
        "done": "Done",
        "working": "Working",
    }
    return f'<span class="status-pill status-pill--{status}">{labels[status]}</span>'


def render_expanded_notch(
    avatar_status: str,
    rows_html: list[str],
    variant: str = "macbook",
    show_badge: bool = False,
    scrollable: bool = False,
) -> str:
    card_cls = "notch-expanded notch-expanded--external" if variant == "external" else "notch-expanded"
    list_cls = "agent-list agent-list--scrollable" if scrollable else "agent-list"
    avatar_html = render_avatar(avatar_status, size="expanded", show_badge=show_badge)
    pill_html = render_status_pill(avatar_status)
    return f"""
      <div class="{card_cls}">
        <div class="notch-expanded-body">
          <div class="notch-avatar-pane">
            {avatar_html}
            {pill_html}
          </div>
          <div class="{list_cls}">
            {"".join(rows_html)}
          </div>
        </div>
      </div>
    """
