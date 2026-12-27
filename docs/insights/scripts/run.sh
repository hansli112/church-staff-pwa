#!/usr/bin/env bash
# 用法：./run.sh [YYYY-MM-DD] [--detail]
# 統計到那天（含，UTC+8；預設昨天），在 ../metrics.csv 寫一列。--detail 另外印出分析用的細表。
# 只讀正式站。原始資料放暫存區，結束時刪掉。
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"  # docs/insights/scripts
out="$(dirname "$here")"               # docs/insights
[ ! -f "$out/private/env.sh" ] || . "$out/private/env.sh"
: "${MARTHA_REPO:=$(cd "$here/../../.." && pwd)}"; export MARTHA_REPO
for v in MARTHA_REPO MARTHA_PROJECT MARTHA_GCLOUD_CONFIG GA_PROPERTY GA_IMPERSONATE OWN_EMAIL_RE OWN_CHURCH_RE; do
  [ -n "${!v:-}" ] || { echo "缺環境變數 $v，見 scripts/README.md" >&2; exit 1; }
done

yesterday="$(TZ=Asia/Taipei python3 -c 'import datetime as d; print(d.date.today() - d.timedelta(1))')"
END="$yesterday"; detail=
for a in "$@"; do
  case "$a" in
    --detail) detail=1 ;;
    20[0-9][0-9]-[01][0-9]-[0-3][0-9]) END="$a" ;;
    *) echo "看不懂：$a" >&2; exit 1 ;;
  esac
done
[[ ! "$END" > "$yesterday" ]] || { echo "只能算到昨天（${yesterday}）" >&2; exit 1; }
export END GA_START=2026-11-07 PYTHONDONTWRITEBYTECODE=1
umask 077
RAW_DIR="$(mktemp -d)"; export RAW_DIR
trap 'rm -rf "$RAW_DIR"' EXIT

(cd "$MARTHA_REPO" && scripts/as-owner.sh "$MARTHA_PROJECT" npx tsx "$here/firestore.mts") & a=$!
"$here/ga.sh" & b=$!
wait "$a"; wait "$b"
python3 "$here/metrics.py" "$out/metrics.csv"
[ -z "$detail" ] || python3 "$here/detail.py"
