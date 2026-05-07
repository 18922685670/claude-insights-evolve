#!/usr/bin/env bash
# Module 1 of 3: run /insights and capture report.html
#
# Usage: 01-run-insights.sh <output_html_path>
#
# Behavior:
#   - Runs `claude -p "/insights"` headless
#   - Anthropic's /insights writes ~/.claude/usage-data/report.html
#   - Copies that file to <output_html_path>
#
# Exit non-zero if /insights fails or report is missing.

set -e
OUT="$1"
[ -z "$OUT" ] && { echo "usage: $0 <output_html_path>" >&2; exit 2; }

REPORT="${INSIGHTS_USAGE_REPORT:-$HOME/.claude/usage-data/report.html}"
TIMEOUT_SEC="${INSIGHTS_RUN_TIMEOUT:-600}"

timeout "$TIMEOUT_SEC" claude -p "/insights" --output-format text < /dev/null

[ -f "$REPORT" ] || { echo "report not produced at $REPORT" >&2; exit 1; }
mkdir -p "$(dirname "$OUT")"
cp "$REPORT" "$OUT"
echo "report copied to $OUT"
