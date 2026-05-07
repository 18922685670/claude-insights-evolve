#!/usr/bin/env bash
# Discord notifier — posts the PDF as a webhook attachment.
#
# Setup:
#   1. In your Discord server, Channel Settings -> Integrations -> Webhooks
#      -> New Webhook -> copy URL.
#   2. Save it:
#        ~/.config/insights-evolve/discord.env :
#          DISCORD_WEBHOOK_URL=https://discord.com/api/webhooks/.../...
#   3. export INSIGHTS_NOTIFY=/path/to/notify-discord.sh

set -e
PDF="$1"; ROUND_DIR="$2"; ROUND_N="$3"

SECRETS="${INSIGHTS_DISCORD_SECRETS:-$HOME/.config/insights-evolve/discord.env}"
[ -f "$SECRETS" ] && . "$SECRETS"
: "${DISCORD_WEBHOOK_URL:?DISCORD_WEBHOOK_URL not set}"

NAME=$(basename "$PDF")
PAYLOAD_JSON=$(printf '{"content":"Claude Code insights-evolve · round #%s"}' "$ROUND_N")

RES=$(curl -sS -X POST "$DISCORD_WEBHOOK_URL" \
    -F "payload_json=$PAYLOAD_JSON" \
    -F "file=@${PDF};filename=${NAME}")

# Webhook returns empty body on success (204) — nonzero curl is the only failure
echo "[discord] sent round #${ROUND_N}: $NAME"
