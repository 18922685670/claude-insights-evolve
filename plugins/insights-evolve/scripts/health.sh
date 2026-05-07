#!/usr/bin/env bash
# Quick health check for the insights-evolve plugin.

INSIGHTS_HOME="${INSIGHTS_HOME:-$HOME/.claude/insights-evolve}"
PLUGIN_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )/.." && pwd )"

ok() { printf "  \033[32m✓\033[0m %s\n" "$1"; }
bad() { printf "  \033[31m✗\033[0m %s\n" "$1"; }

echo "== insights-evolve health =="

[ -f "$PLUGIN_DIR/hooks/hooks.json" ]                 && ok "hooks.json present"               || bad "hooks.json missing"
[ -x "$PLUGIN_DIR/scripts/trigger.sh" ]               && ok "trigger.sh executable"            || bad "trigger.sh NOT executable"
[ -x "$PLUGIN_DIR/scripts/01-run-insights.sh" ]       && ok "01-run-insights.sh executable"    || bad "01-run-insights.sh NOT executable"
[ -x "$PLUGIN_DIR/scripts/02-analyze.sh" ]            && ok "02-analyze.sh executable"         || bad "02-analyze.sh NOT executable"
[ -x "$PLUGIN_DIR/scripts/03-evolve-skills.sh" ]      && ok "03-evolve-skills.sh executable"   || bad "03-evolve-skills.sh NOT executable"
[ -f "$PLUGIN_DIR/scripts/04-render-pdf.py" ]         && ok "04-render-pdf.py present"         || bad "04-render-pdf.py missing"
[ -x "$PLUGIN_DIR/scripts/notify.sh" ]                && ok "notify.sh executable"             || bad "notify.sh NOT executable"

command -v claude >/dev/null     && ok "claude CLI on PATH"      || bad "claude CLI NOT on PATH"
command -v python3 >/dev/null    && ok "python3 on PATH"         || bad "python3 missing"
python3 -c 'import playwright' 2>/dev/null && ok "playwright python module installed" \
    || bad "playwright not installed: pip install --user playwright && playwright install chromium"

mkdir -p "$INSIGHTS_HOME"
ok "state dir: $INSIGHTS_HOME"
[ -f "$INSIGHTS_HOME/counter" ] && ok "counter: $(cat $INSIGHTS_HOME/counter)/${INSIGHTS_THRESHOLD:-50}" \
    || ok "counter: 0/${INSIGHTS_THRESHOLD:-50} (will be created on first hook)"
[ -f "$INSIGHTS_HOME/running.lock" ] && bad "lock present (pipeline may be stuck)" || ok "no stale lock"

echo
echo "Trigger manually: INSIGHTS_THRESHOLD=1 bash \"$PLUGIN_DIR/scripts/trigger.sh\""
