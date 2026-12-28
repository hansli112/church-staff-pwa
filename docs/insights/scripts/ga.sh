#!/usr/bin/env bash
# 唯讀查 GA4，四份報表同時跑，存到 RAW_DIR。
set -euo pipefail
: "${RAW_DIR:?}" "${GA_PROPERTY:?}" "${GA_IMPERSONATE:?}" "${GA_START:?}" "${END:?}"
export CLOUDSDK_ACTIVE_CONFIG_NAME="${MARTHA_GCLOUD_CONFIG:?}"
token="$(gcloud auth print-access-token --impersonate-service-account="$GA_IMPERSONATE" --scopes=https://www.googleapis.com/auth/analytics.readonly 2>/dev/null)" ||
  { echo "GA4 拿不到授權，gcloud 登入可能過期" >&2; exit 1; }

# 官網的 GA4（旗標 `SITE_ANALYTICS`，還沒開）和網頁版 App 共用串流，
# 算 App 使用情形的查詢要用網址篩掉官網訪客。
# 和週報（functions/src/weeklyReport.ts）同一份。
app_users="$(cat "$(dirname "$0")/../../../functions/src/gaAppUsers.json")"

report() { # 檔名 維度(逗號) 指標 [事件名稱 | app]
  local dims filter=''
  dims="$(printf '{"name":"%s"},' ${2//,/ })"
  case "${4:-}" in
    '') ;;
    app) filter=",\"dimensionFilter\":$app_users" ;;
    *) filter=",\"dimensionFilter\":{\"filter\":{\"fieldName\":\"eventName\",\"stringFilter\":{\"value\":\"$4\"}}}" ;;
  esac
  curl -sS --fail-with-body -K - -H 'Content-Type: application/json' \
    "https://analyticsdata.googleapis.com/v1beta/properties/$GA_PROPERTY:runReport" \
    -d "{\"dateRanges\":[{\"startDate\":\"$GA_START\",\"endDate\":\"$END\"}],\"dimensions\":[${dims%,}],\"metrics\":[{\"name\":\"$3\"}],\"limit\":250000$filter}" \
    -o "$RAW_DIR/$1.json" <<<"header = \"Authorization: Bearer $token\""
  python3 -I - "$RAW_DIR/$1.json" <<'P'
import json, sys
d = json.load(open(sys.argv[1]))
n = len(d.get('rows', []))
if n != d.get('rowCount', 0): sys.exit(f'{sys.argv[1]}: 只拿到 {n}/{d.get("rowCount")} 列')
P
}
cid=customUser:church_id
pids=()
report ga_events "$cid,eventName,date" eventCount app & pids+=($!)
report ga_screens "$cid,unifiedScreenName,date" screenPageViews app & pids+=($!)
report ga_platform "$cid,platform,deviceCategory" eventCount roster_edit & pids+=($!)
report ga_push "eventName,platform,date" eventCount & pids+=($!)
for p in "${pids[@]}"; do wait "$p"; done
