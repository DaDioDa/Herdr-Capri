from __future__ import annotations

import base64
from pathlib import Path

ASSETS_DIR = Path(__file__).resolve().parents[3] / "Sources" / "HerdrNotchApp" / "Resources"
SHEET_URI_CACHE: dict[str, str] = {}
SHEET_COLS = 8
SHEET_ROWS = 3

FILMSTRIP_KEYFRAMES: dict[str, tuple[int, int, int]] = {
    "blocked": (1, 3, 6),
    "done": (1, 6, 12),
    "working": (1, 14, 17),
}


def load_sheet_data_uri(status: str) -> str:
    cached = SHEET_URI_CACHE.get(status)
    if cached is not None:
        return cached
    asset_path = ASSETS_DIR / f"{status}-sheet-2048x576.png"
    raw = asset_path.read_bytes()
    encoded = base64.b64encode(raw).decode("ascii")
    uri = f"data:image/png;base64,{encoded}"
    SHEET_URI_CACHE[status] = uri
    return uri


def render_avatar(
    status: str,
    size: str = "compact",
    show_badge: bool = False,
    frame: int = 1,
) -> str:
    _ = show_badge
    dimensions = {
        "compact": (42, 31),
        "expanded": (88, 66),
        "frame": (96, 72),
        "showcase": (132, 99),
    }
    width, height = dimensions[size]
    index = max(0, min(SHEET_COLS * SHEET_ROWS - 1, frame - 1))
    col = index % SHEET_COLS
    row = index // SHEET_COLS
    src = load_sheet_data_uri(status)
    bg_w = width * SHEET_COLS
    bg_h = height * SHEET_ROWS
    pos_x = -(col * width)
    pos_y = -(row * height)
    style = (
        f"width: {width}px; height: {height}px; "
        f"background-image: url('{src}'); "
        f"background-size: {bg_w}px {bg_h}px; "
        f"background-position: {pos_x}px {pos_y}px;"
    )
    return (
        f'<span class="avatar-sprite" role="img" '
        f'aria-label="Capri Avatar {status} frame {frame}" '
        f'style="{style}"></span>'
    )


def render_avatar_filmstrip(status: str) -> str:
    frames = FILMSTRIP_KEYFRAMES.get(status, (1, 9, 17))
    cells = []
    for frame in frames:
        cells.append(
            f"""
            <div class="avatar-frame-cell">
              {render_avatar(status, size="frame", frame=frame)}
              <span class="avatar-frame-label">Frame {frame} / 24</span>
            </div>
            """
        )
    return f'<div class="avatar-filmstrip">{"".join(cells)}</div>'
