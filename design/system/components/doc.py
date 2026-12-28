from html import escape


def render_page(
    title: str,
    kicker: str,
    subtitle: str,
    body_html: str,
    css: str,
) -> str:
    return f"""<!DOCTYPE html>
<html lang="zh-Hant">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>{escape(title)}</title>
  <style>
{css}
  </style>
</head>
<body>
  <main class="doc-page">
    <header class="doc-header">
      <p class="doc-kicker">{escape(kicker)}</p>
      <h1 class="doc-title">{escape(title)}</h1>
      <p class="doc-subtitle">{escape(subtitle)}</p>
    </header>
    {body_html}
  </main>
</body>
</html>
"""


def render_section(title: str, description: str, content_html: str) -> str:
    return f"""
    <section class="doc-section">
      <div class="doc-section-head">
        <h2 class="doc-section-title">{escape(title)}</h2>
        <p class="doc-section-desc">{escape(description)}</p>
      </div>
      {content_html}
    </section>
    """


def render_grid(columns: int, cards: list[str]) -> str:
    return f"""
      <div class="doc-grid doc-grid-{columns}">
        {"".join(cards)}
      </div>
    """


def render_card(
    title: str,
    caption: str,
    stage_html: str,
    note: str = "",
) -> str:
    return f"""
      <article class="doc-card">
        <h3 class="doc-card-title">{escape(title)}</h3>
        <p class="doc-card-caption">{escape(caption)}</p>
        <div class="doc-card-stage">{stage_html}</div>
        <p class="doc-card-note">{escape(note)}</p>
      </article>
    """
