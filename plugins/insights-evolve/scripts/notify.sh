#!/usr/bin/env bash
# Default notifier — saves the PDF to a "latest" path and tries a desktop
# notification. Override by setting INSIGHTS_NOTIFY=/path/to/your/notify.sh
# in the plugin env or shell, OR by editing this file.
#
# Args:
#   $1  PDF path (or markdown fallback)
#   $2  round directory
#   $3  round number (integer)
#
# See examples/ for ready-made notifiers (Feishu, Slack, Discord, email).

set -e
PDF="$1"
ROUND_DIR="$2"
ROUND_N="$3"

INSIGHTS_HOME="${INSIGHTS_HOME:-$HOME/.claude/insights-evolve}"
LATEST="$INSIGHTS_HOME/public/latest$(echo "$PDF" | grep -oE '\.[a-z]+$' || echo .pdf)"

cp -f "$PDF" "$LATEST" 2>/dev/null && echo "saved latest -> $LATEST"

# Best-effort desktop notification (Linux notify-send / macOS osascript)
MSG="Insights round #${ROUND_N} ready: $(basename "$PDF")"
if command -v notify-send >/dev/null 2>&1; then
    notify-send "Claude Code · insights-evolve" "$MSG" || true
elif command -v osascript >/dev/null 2>&1; then
    osascript -e "display notification \"$MSG\" with title \"insights-evolve\"" || true
fi

echo "[notify] round=$ROUND_N pdf=$PDF"
echo "[notify] archive=$ROUND_DIR"
