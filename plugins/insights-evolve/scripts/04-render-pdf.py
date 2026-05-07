#!/usr/bin/env python3
"""Render markdown to PDF via headless Chromium (Playwright).

Usage: 04-render-pdf.py <input.md> <output.pdf> [title]

Requirements:
    pip install --user playwright
    playwright install chromium     (or rely on system Chromium)

Fonts: tries Noto Serif CJK SC for Chinese; falls back to system serif.
"""
import sys, asyncio, html, re
from pathlib import Path


def md_to_html(md: str) -> str:
    """Tiny subset markdown -> HTML. Handles: # ## ### - * **bold** *em* `code`."""
    lines = md.splitlines()
    out, in_list = [], False
    for ln in lines:
        if ln.startswith('## '):
            if in_list: out.append('</ul>'); in_list = False
            out.append(f'<h2>{html.escape(ln[3:])}</h2>')
        elif ln.startswith('### '):
            if in_list: out.append('</ul>'); in_list = False
            out.append(f'<h3>{html.escape(ln[4:])}</h3>')
        elif ln.startswith('# '):
            if in_list: out.append('</ul>'); in_list = False
            out.append(f'<h1>{html.escape(ln[2:])}</h1>')
        elif ln.startswith('- ') or ln.startswith('* '):
            if not in_list: out.append('<ul>'); in_list = True
            out.append(f'<li>{ln[2:]}</li>')
        elif ln.strip() == '---':
            if in_list: out.append('</ul>'); in_list = False
            out.append('<hr/>')
        elif ln.strip() == '':
            if in_list: out.append('</ul>'); in_list = False
            out.append('')
        else:
            if in_list: out.append('</ul>'); in_list = False
            out.append(f'<p>{ln}</p>')
    if in_list: out.append('</ul>')
    body = '\n'.join(out)
    body = re.sub(r'`([^`]+)`', r'<code>\1</code>', body)
    body = re.sub(r'\*\*([^*]+)\*\*', r'<strong>\1</strong>', body)
    body = re.sub(r'(?<!\*)\*([^*]+)\*(?!\*)', r'<em>\1</em>', body)
    return body


TITLE = sys.argv[3] if len(sys.argv) > 3 else "Claude Code Insights"
md_path, pdf_path = Path(sys.argv[1]), Path(sys.argv[2])
md_text = md_path.read_text(encoding='utf-8')
body_html = md_to_html(md_text)

HTML = f"""<!doctype html>
<html><head><meta charset="utf-8"><title>{html.escape(TITLE)}</title>
<style>
@page {{ size: A4; margin: 18mm 16mm; }}
body {{ font-family: "Noto Serif CJK SC", "Noto Sans CJK SC", "AR PL UMing CN", "DejaVu Serif", serif;
       font-size: 11pt; line-height: 1.55; color: #222; }}
h1 {{ font-size: 18pt; border-bottom: 2px solid #333; padding-bottom: 6px; }}
h2 {{ font-size: 14pt; margin-top: 1.4em; color: #1a4480; border-left: 4px solid #1a4480; padding-left: 8px; }}
h3 {{ font-size: 12pt; margin-top: 1em; color: #333; }}
ul {{ padding-left: 1.4em; }}
li {{ margin: 4px 0; }}
code {{ background: #f0f0f0; padding: 1px 4px; border-radius: 3px;
        font-family: "DejaVu Sans Mono", "Noto Sans Mono CJK SC", monospace; font-size: 0.92em; }}
strong {{ color: #1a4480; }}
.meta {{ color: #888; font-size: 9pt; margin-bottom: 1.5em; }}
hr {{ border: none; border-top: 1px solid #ddd; margin: 1.5em 0; }}
</style></head><body>
<div class="meta">{html.escape(md_path.stem)}</div>
{body_html}
</body></html>"""

tmp_html = pdf_path.with_suffix('.tmp.html')
tmp_html.write_text(HTML, encoding='utf-8')


async def render():
    from playwright.async_api import async_playwright
    async with async_playwright() as p:
        browser = await p.chromium.launch()
        page = await browser.new_page()
        await page.goto(f'file://{tmp_html.absolute()}')
        await page.pdf(path=str(pdf_path), format='A4',
                       margin={'top': '18mm', 'right': '16mm', 'bottom': '18mm', 'left': '16mm'},
                       print_background=True)
        await browser.close()


asyncio.run(render())
tmp_html.unlink()
print(str(pdf_path))
