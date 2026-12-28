from __future__ import annotations

from html import escape


def render_menubar_dropdown(
    bridge_status: str = "Waiting for Herdr",
    bridge_connected: bool = False,
    active_preview: str | None = None,
    hovered_item: str | None = None,
) -> str:
    dot_color = "#b8bb26" if bridge_connected else "#fabd2f"
    dot_svg = (
        f'<svg width="8" height="8" viewBox="0 0 8 8" xmlns="http://www.w3.org/2000/svg">'
        f'<circle cx="4" cy="4" r="3.5" fill="{dot_color}" />'
        f"</svg>"
    )

    preview_items = [
        ("blocked", "Preview Blocked"),
        ("done", "Preview Done"),
        ("working", "Preview Working"),
    ]

    rendered_previews = []
    for key, label in preview_items:
        cls = "menubar-item menubar-item--hover" if hovered_item == key else "menubar-item"
        check = "✓" if active_preview == key else ""
        rendered_previews.append(
            f'<div class="{cls}">'
            f'<span class="menubar-item-left"><span class="menubar-check">{check}</span><span>{escape(label)}</span></span>'
            f"</div>"
        )

    clear_disabled = active_preview is None
    if clear_disabled:
        clear_cls = "menubar-item menubar-item--disabled"
    elif hovered_item == "clear":
        clear_cls = "menubar-item menubar-item--hover"
    else:
        clear_cls = "menubar-item"

    quit_cls = "menubar-item menubar-item--hover" if hovered_item == "quit" else "menubar-item"

    return f"""
      <div class="menubar-popover">
        <div class="menubar-status-row">
          {dot_svg}
          <span>Bridge: {escape(bridge_status)}</span>
        </div>
        <div class="menubar-separator"></div>
        <div class="menubar-section-label">Expression Preview</div>
        {"".join(rendered_previews)}
        <div class="{clear_cls}">
          <span class="menubar-item-left"><span class="menubar-check"></span><span>Clear Preview (Hidden)</span></span>
        </div>
        <div class="menubar-separator"></div>
        <div class="{quit_cls}">
          <span class="menubar-item-left"><span class="menubar-check"></span><span>Quit Herdr Notch</span></span>
          <span class="menubar-shortcut">⌘Q</span>
        </div>
      </div>
    """
