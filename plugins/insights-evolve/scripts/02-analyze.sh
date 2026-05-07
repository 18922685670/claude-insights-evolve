#!/usr/bin/env bash
# Module 2 of 3: turn the /insights HTML report into a structured summary.
#
# Usage: 02-analyze.sh <report.html> <summary.md>
#
# Env:
#   INSIGHTS_LANG     en (default) | zh-CN
#   INSIGHTS_ANALYZE_TIMEOUT  seconds, default 600
#   INSIGHTS_ANALYZE_PROMPT_FILE  override prompt entirely (file path)
#
# The default prompt yields a 4-5 section "report-of-the-report":
#   - Recent activity
#   - Recurring pitfalls
#   - Underused built-ins
#   - Patterns that could become skills
#   - Next-step recommendations
# The "patterns -> skills" and "recommendations" sections are what
# Module 3 (evolve-skills) will mine for actionable changes.

set -e
REPORT_HTML="$1"
SUMMARY_MD="$2"
[ -z "$REPORT_HTML" ] || [ -z "$SUMMARY_MD" ] && { echo "usage: $0 <report.html> <summary.md>" >&2; exit 2; }
[ -f "$REPORT_HTML" ] || { echo "report not found: $REPORT_HTML" >&2; exit 1; }

LANG_TAG="${INSIGHTS_LANG:-en}"
TIMEOUT_SEC="${INSIGHTS_ANALYZE_TIMEOUT:-600}"

# Strip HTML to plaintext-ish markdown
PLAINTEXT=$(python3 - "$REPORT_HTML" <<'PY'
import sys, re, html
from pathlib import Path
t = Path(sys.argv[1]).read_text(encoding='utf-8', errors='ignore')
t = re.sub(r'<script.*?</script>', '', t, flags=re.S | re.I)
t = re.sub(r'<style.*?</style>', '', t, flags=re.S | re.I)
t = re.sub(r'<h1[^>]*>', '\n# ', t, flags=re.I)
t = re.sub(r'<h2[^>]*>', '\n## ', t, flags=re.I)
t = re.sub(r'<h3[^>]*>', '\n### ', t, flags=re.I)
t = re.sub(r'<li[^>]*>', '\n- ', t, flags=re.I)
t = re.sub(r'<br\s*/?>', '\n', t, flags=re.I)
t = re.sub(r'<[^>]+>', '', t)
t = html.unescape(t)
print(re.sub(r'\n{3,}', '\n\n', t).strip())
PY
)

if [ -n "${INSIGHTS_ANALYZE_PROMPT_FILE:-}" ] && [ -f "$INSIGHTS_ANALYZE_PROMPT_FILE" ]; then
    PROMPT="$(cat "$INSIGHTS_ANALYZE_PROMPT_FILE")

----- /insights report (plaintext) -----

${PLAINTEXT}"
elif [ "$LANG_TAG" = "zh-CN" ]; then
    PROMPT="下面是 Claude Code /insights 自动生成的英文使用报告（已转成纯文本）。请用中文写一份「报告的报告」，让我不用读原文就能掌握要点。要求：

- 不逐节翻译，要提炼总结
- 用 ## 二级标题分 4-5 节，建议：最近在做什么 / 我反复踩的坑 / 我没用上的现成功能 / 可以做成 skill 的新模式 / 下一步建议
- 每节 3-5 条要点，每条 1-2 行，要带具体例子（提到具体工具 / skill / 项目名 / 命令）
- 总长 800-1500 字
- 直接输出 markdown 内容，不要客套开头
- 不要写「报告说…」这种废话，直接给结论

英文报告原文：

${PLAINTEXT}"
else
    PROMPT="Below is a plaintext rendering of a Claude Code /insights HTML report. Write a structured 'report-of-the-report' summary so the reader does not need to open the original. Requirements:

- Do NOT translate section-by-section. Distill.
- Use ## headings, 4-5 sections in this order: 'Recent activity', 'Recurring pitfalls', 'Underused built-ins', 'Patterns that could become skills', 'Next-step recommendations'.
- 3-5 bullets per section, each 1-2 lines, with concrete examples (cite tool / skill / project / command names).
- 800-1500 words total.
- Output markdown directly, no preamble.
- Be specific. Avoid 'the report says…' filler.

The 'Patterns that could become skills' and 'Next-step recommendations' sections will be consumed by an automated evolution step that mutates ~/.claude/skills/ — make those sections actionable.

----- /insights report (plaintext) -----

${PLAINTEXT}"
fi

mkdir -p "$(dirname "$SUMMARY_MD")"
timeout "$TIMEOUT_SEC" claude -p "$PROMPT" --output-format text < /dev/null > "$SUMMARY_MD"

[ -s "$SUMMARY_MD" ] || { echo "summary empty" >&2; exit 1; }
echo "summary written ($(wc -c < "$SUMMARY_MD") bytes)"
