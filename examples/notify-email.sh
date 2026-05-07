#!/usr/bin/env bash
# Email notifier — sends the PDF as an attachment via local sendmail / msmtp.
#
# Setup:
#   1. Install msmtp (or any sendmail-compatible MTA) and configure
#      ~/.msmtprc with your SMTP creds.
#   2. Save recipient:
#        ~/.config/insights-evolve/email.env :
#          INSIGHTS_EMAIL_TO=you@example.com
#          INSIGHTS_EMAIL_FROM=insights-bot@example.com   (optional)
#   3. export INSIGHTS_NOTIFY=/path/to/notify-email.sh
#
# Requires `mutt` OR `mailx` with mime support. Below uses `mutt` for clarity.

set -e
PDF="$1"; ROUND_DIR="$2"; ROUND_N="$3"

SECRETS="${INSIGHTS_EMAIL_SECRETS:-$HOME/.config/insights-evolve/email.env}"
[ -f "$SECRETS" ] && . "$SECRETS"
: "${INSIGHTS_EMAIL_TO:?INSIGHTS_EMAIL_TO not set}"
FROM="${INSIGHTS_EMAIL_FROM:-insights-evolve@localhost}"

NAME=$(basename "$PDF")
SUBJECT="Claude Code insights-evolve · round #${ROUND_N}"
BODY="Round #${ROUND_N} ready. PDF attached.\nArchive: ${ROUND_DIR}"

if command -v mutt >/dev/null 2>&1; then
    printf "%b" "$BODY" | mutt -s "$SUBJECT" -e "set from=$FROM" -a "$PDF" -- "$INSIGHTS_EMAIL_TO"
elif command -v mailx >/dev/null 2>&1; then
    printf "%b" "$BODY" | mailx -s "$SUBJECT" -a "$PDF" -r "$FROM" "$INSIGHTS_EMAIL_TO"
else
    echo "[email] need 'mutt' or 'mailx' installed" >&2
    exit 1
fi

echo "[email] sent to $INSIGHTS_EMAIL_TO"
