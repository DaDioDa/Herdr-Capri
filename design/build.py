import importlib.util
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
SYSTEM_DIR = ROOT / "system"
PAGES_SRC_DIR = SYSTEM_DIR / "pages"
PAGES_OUT_DIR = ROOT / "pages"

JS_PATTERNS = [
    re.compile(r"<\s*script\b", re.IGNORECASE),
    re.compile(r"javascript\s*:", re.IGNORECASE),
    re.compile(r"\son[a-z]+\s*=", re.IGNORECASE),
]


def load_css() -> str:
    theme_css = (SYSTEM_DIR / "theme.css").read_text(encoding="utf-8")
    layout_css = (SYSTEM_DIR / "layout.css").read_text(encoding="utf-8")
    return f"{theme_css}\n{layout_css}"


def assert_no_javascript(html: str, page_name: str) -> None:
    for pattern in JS_PATTERNS:
        match = pattern.search(html)
        if match:
            raise ValueError(
                f"JavaScript detected in {page_name}: matched {match.group(0)!r}"
            )


def build_page(page_path: Path, css: str) -> Path:
    spec = importlib.util.spec_from_file_location(page_path.stem, page_path)
    if spec is None or spec.loader is None:
        raise RuntimeError(f"Could not load page module: {page_path}")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    html = module.render(css)
    assert_no_javascript(html, page_path.name)
    PAGES_OUT_DIR.mkdir(parents=True, exist_ok=True)
    out_path = PAGES_OUT_DIR / f"{page_path.stem}.html"
    out_path.write_text(html, encoding="utf-8")
    return out_path


def main() -> int:
    sys.path.insert(0, str(SYSTEM_DIR))
    css = load_css()
    page_files = sorted(PAGES_SRC_DIR.glob("*.py"))
    if not page_files:
        print("No page sources found in design/system/pages/", file=sys.stderr)
        return 1
    for page_file in page_files:
        if page_file.name.startswith("_"):
            continue
        out_path = build_page(page_file, css)
        print(f"Built {out_path.relative_to(ROOT.parent)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
