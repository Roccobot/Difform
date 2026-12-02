"""Writes the release notes of a version as two small pages, English and Italian, for Sparkle.

    python3 Tools/release_notes.py <version> <notes.md> <folder>

The notes are the ones of the GitHub release: English, a line with `---`, Italian. They become
<folder>/<version>-en.html and <folder>/<version>-it.html, which go in Difform/notes/ of the site;
the appcast entry (Tools/appcast_item.py) points Sparkle's update window to them, one per
language. Until 1.6.2 it pointed to the GitHub release page, which Sparkle's window showed with
GitHub's footer and an Assets list that never finished loading.
Only what the notes use is understood: paragraphs, `- ` items, **bold** and `code`.
Author: Rocco Casadei, a.k.a. Roccobot
"""
import html
import re
import sys
from pathlib import Path

TITLES = {"en": "What's new in Difform {}", "it": "Le novità di Difform {}"}

PAGE = """<!doctype html>
<html lang="{lang}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="color-scheme" content="light dark">
<title>{title}</title>
<style>
  /* The download page's colors, light and dark, at the size of Sparkle's update window. */
  :root{{color-scheme:light dark;
    --bg:light-dark(#FCFBF8,#1E1E1E);--fg:light-dark(#1A1C1B,#F2F2F2);
    --muted:light-dark(#5B6360,#A8A8A8);--code:light-dark(#EEEDE9,#2C2C2C)}}
  html{{background:var(--bg);color:var(--fg)}}
  body{{margin:0 auto;max-width:42rem;padding:1rem 1.25rem 1.5rem;
    font:14px/1.5 system-ui,-apple-system,sans-serif}}
  h1{{font-size:1.15rem;margin:0 0 .75rem}}
  ul{{margin:0 0 1rem;padding-left:1.25rem}}
  li{{margin:.35rem 0;text-wrap:pretty}}
  p{{margin:.5rem 0;text-wrap:pretty}}
  p.small{{color:var(--muted);font-size:.9em}}
  code{{font:.92em ui-monospace,Menlo,monospace;background:var(--code);padding:0 .25em;border-radius:3px}}
</style>
</head>
<body>
<h1>{title}</h1>
{body}
</body>
</html>
"""


def inline(text: str) -> str:
    # No word of one or two letters ends a line, and a menu path's › never starts or ends one
    # (Roccobot.md, 'Caratteri'): both are tied to their neighbours with a no-break space.
    text = re.sub(r"(?<!\w)(\w{1,2}) (?=\S)", "\\1\u00a0", text)
    text = text.replace(" › ", "\u00a0›\u00a0")
    out = html.escape(text, quote=False)
    out = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", out)
    return re.sub(r"`([^`]+)`", r"<code>\1</code>", out)


def body(markdown: str) -> str:
    parts, items = [], []
    for line in markdown.strip().splitlines():
        line = line.strip()
        if line.startswith("- "):
            items.append(f"<li>{inline(line[2:])}</li>")
            continue
        if items:
            parts.append("<ul>\n" + "\n".join(items) + "\n</ul>")
            items = []
        if line:
            parts.append(f'<p class="small">{inline(line)}</p>')
    if items:
        parts.append("<ul>\n" + "\n".join(items) + "\n</ul>")
    return "\n".join(parts)


def pages(version: str, notes: str) -> dict:
    halves = re.split(r"\n-{3,}\n", notes.strip())
    if len(halves) != 2:
        raise SystemExit("The notes must be English, a line with ---, then Italian")
    return {lang: PAGE.format(lang=lang, title=TITLES[lang].format(version), body=body(text))
            for lang, text in zip(("en", "it"), halves)}


if __name__ == "__main__":
    if len(sys.argv) != 4:
        raise SystemExit(__doc__)
    version, notes, folder = sys.argv[1], Path(sys.argv[2]), Path(sys.argv[3])
    if not re.fullmatch(r"\d+\.\d+\.\d+", version):
        raise SystemExit(f"Not a three-number version: {version!r}")
    folder.mkdir(parents=True, exist_ok=True)
    for lang, page in pages(version, notes.read_text(encoding="utf-8")).items():
        (folder / f"{version}-{lang}.html").write_text(page, encoding="utf-8")
        print(folder / f"{version}-{lang}.html")
