#!/usr/bin/env bash
# Slack notifier — uploads the PDF to a channel via files.upload.
#
# Setup:
#   1. Create a Slack app, add bot scopes: files:write, chat:write
#   2. Install to your workspace, copy the Bot User OAuth Token (xoxb-...)
#   3. Invite the bot into your target channel; note the channel ID (Cxxxxx)
#   4. Save them:
#        ~/.config/insights-evolve/slack.env :
#          SLACK_BOT_TOKEN=xoxb-...
#          SLACK_CHANNEL_ID=Cxxxxx
#   5. export INSIGHTS_NOTIFY=/path/to/notify-slack.sh

set -e
PDF="$1"; ROUND_DIR="$2"; ROUND_N="$3"

SECRETS="${INSIGHTS_SLACK_SECRETS:-$HOME/.config/insights-evolve/slack.env}"
[ -f "$SECRETS" ] && . "$SECRETS"
: "${SLACK_BOT_TOKEN:?SLACK_BOT_TOKEN not set}"
: "${SLACK_CHANNEL_ID:?SLACK_CHANNEL_ID not set}"

NAME=$(basename "$PDF")
RES=$(curl -sS -X POST https://slack.com/api/files.upload \
    -H "Authorization: Bearer ${SLACK_BOT_TOKEN}" \
    -F "channels=${SLACK_CHANNEL_ID}" \
    -F "file=@${PDF}" \
    -F "filename=${NAME}" \
    -F "title=Insights round #${ROUND_N}" \
    -F "initial_comment=Claude Code insights-evolve round #${ROUND_N}")

OK=$(echo "$RES" | python3 -c "import json,sys;print(json.load(sys.stdin).get('ok'))" 2>/dev/null)
[ "$OK" = "True" ] && echo "[slack] sent round #${ROUND_N}: $NAME" || { echo "[slack] failed: $RES" >&2; exit 1; }
