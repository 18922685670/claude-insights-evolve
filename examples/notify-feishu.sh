#!/usr/bin/env bash
# Feishu (Lark) bot notifier — uploads the PDF and sends a file message.
#
# Setup:
#   1. Create a custom app in https://open.feishu.cn/, enable bot,
#      grant scopes: im:message, im:resource (file upload).
#   2. Note your app_id, app_secret, and the chat_id of the target group/DM.
#   3. Save them as a sourced env file. Example:
#        ~/.config/insights-evolve/feishu.env :
#          FEISHU_APP_ID=cli_xxx
#          FEISHU_APP_SECRET=xxx
#          FEISHU_CHAT_ID=oc_xxx
#   4. Activate this notifier:
#        export INSIGHTS_NOTIFY=/path/to/this/notify-feishu.sh
#      OR copy this file over plugins/insights-evolve/scripts/notify.sh

set -e
PDF="$1"; ROUND_DIR="$2"; ROUND_N="$3"

# Load credentials
SECRETS="${INSIGHTS_FEISHU_SECRETS:-$HOME/.config/insights-evolve/feishu.env}"
[ -f "$SECRETS" ] && . "$SECRETS"
: "${FEISHU_APP_ID:?FEISHU_APP_ID not set}"
: "${FEISHU_APP_SECRET:?FEISHU_APP_SECRET not set}"
: "${FEISHU_CHAT_ID:?FEISHU_CHAT_ID not set}"

# Optional: clear any local proxy that breaks open.feishu.cn TLS
NOPROXY=(env -u HTTP_PROXY -u HTTPS_PROXY -u http_proxy -u https_proxy -u ALL_PROXY -u all_proxy)

# Get tenant access token
TOKEN=$("${NOPROXY[@]}" curl -sS -X POST \
    "https://open.feishu.cn/open-apis/auth/v3/tenant_access_token/internal" \
    -H 'Content-Type: application/json' \
    -d "{\"app_id\":\"${FEISHU_APP_ID}\",\"app_secret\":\"${FEISHU_APP_SECRET}\"}" \
  | python3 -c "import json,sys;print(json.load(sys.stdin).get('tenant_access_token',''))")
[ -z "$TOKEN" ] && { echo "feishu token failed" >&2; exit 1; }

# Upload file
NAME=$(basename "$PDF")
EXT="${NAME##*.}"
TYPE="pdf"; [ "$EXT" != "pdf" ] && TYPE="stream"
UP=$("${NOPROXY[@]}" curl -sS -X POST \
    "https://open.feishu.cn/open-apis/im/v1/files" \
    -H "Authorization: Bearer ${TOKEN}" \
    -F "file_type=${TYPE}" -F "file_name=${NAME}" \
    -F "file=@${PDF};type=application/${TYPE}")
KEY=$(echo "$UP" | python3 -c "import json,sys;print(json.load(sys.stdin).get('data',{}).get('file_key',''))")
[ -z "$KEY" ] && { echo "feishu upload failed: $UP" >&2; exit 1; }

# Send file message
PAYLOAD=$(python3 -c "import json;print(json.dumps({'receive_id':'${FEISHU_CHAT_ID}','msg_type':'file','content':json.dumps({'file_key':'${KEY}'})}))")
"${NOPROXY[@]}" curl -sS -X POST \
    "https://open.feishu.cn/open-apis/im/v1/messages?receive_id_type=chat_id" \
    -H "Authorization: Bearer ${TOKEN}" -H 'Content-Type: application/json' \
    -d "$PAYLOAD" >/dev/null

echo "[feishu] sent round #${ROUND_N}: $NAME"
