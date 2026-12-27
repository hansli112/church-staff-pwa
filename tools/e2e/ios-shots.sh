#!/bin/bash
# App Store screenshots (store/ios/<language>-<iphone|ipad>-<n>.png): the
# showcase demo on an iPhone 6.9" (1320×2868) and an iPad 13" (2064×2752)
# simulator, the same four pages as Google Play (play-shots.mjs) and the
# website's homepage, in nine languages (or the ones given, by App Store
# locale, e.g. de-DE,it). DEMO_ROUTE opens the demo on each
# page, so nothing is tapped. The demo's day and the status bar's are
# demo-today's (beside this), and 首頁 must show 近期活動 (read off the
# picture, ocr-has.swift), or the script fails. OUT=<folder> puts the
# pictures somewhere else. The church's logo comes from
# marthasit-dev.web.app, so the simulators need the network.
#
#   tools/e2e/ios-shots.sh <iPhone 6.9" simulator> <iPad 13" simulator> [page numbers, e.g. 1,3] [languages, e.g. de-DE,it]
#
# flutter run builds one architecture: `flutter build ios --simulator`
# fails on Xcode 27 (Flutter.framework "does not contain architectures").
set -euo pipefail
IPHONE=$1 IPAD=$2 ONLY=${3:-1,2,3,4} LANGS_ONLY=${4:-}
# Or an old command's Sunday here would take nothing and say nothing.
[[ $ONLY =~ ^[1-4](,[1-4])*$ ]] || { echo "page numbers are 1 to 4, e.g. 1,3; got: $ONLY" >&2; exit 2; }
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
OUT=${OUT:-$ROOT/store/ios}
mkdir -p "$OUT"
OUT=$(cd "$OUT" && pwd)  # flutter runs from app/
TODAY=$(cat "$ROOT/tools/e2e/demo-today")
SUNDAY=$(date -j -v+1d -v+sun -f %Y-%m-%d "$TODAY" +%Y-%m-%d)  # the first after that day
OFFSET=$(date -j -f %Y-%m-%d "$TODAY" +%z)
FLUTTER=${FLUTTER:-$HOME/development/flutter/bin/flutter}
ROUTES=(/home "/rosters/sunday/$SUNDAY" /calendar /rosters/plan/sunday)
LANGS=(zh-Hant:zh-Hant-TW:zh_TW zh-Hans:zh-Hans-CN:zh_CN en-US:en-US:en_US ja:ja-JP:ja_JP ko:ko-KR:ko_KR
  de-DE:de-DE:de_DE es-ES:es-ES:es_ES it:it-IT:it_IT pt-PT:pt-PT:pt_PT)

for S in "$IPHONE" "$IPAD"; do
  xcrun simctl boot "$S" 2>/dev/null || true
  xcrun simctl bootstatus "$S" >/dev/null
  xcrun simctl status_bar "$S" override --dataNetwork wifi --wifiMode active --wifiBars 3 \
    --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100
  # The date on its own: given with the others, the iPad showed another day's
  # weekday (Tue Jan 4 for Monday 2027-01-04, Xcode 27).
  xcrun simctl status_bar "$S" override --time "${TODAY}T09:41:00.000${OFFSET:0:3}:${OFFSET:3}"
done

cd "$ROOT/app"
for n in 1 2 3 4; do
  [[ ",$ONLY," == *",$n,"* ]] || continue
  route=${ROUTES[$((n - 1))]}
  "$FLUTTER" run -d "$IPHONE" --debug --no-resident --dart-define=MARTHA_ENV=demo \
    --dart-define=DEMO_SHOWCASE=true --dart-define=DEMO_ROUTE="$route" --dart-define=DEMO_TODAY="$TODAY" </dev/null | tail -2 || true
  # It may end with an error once the app is built and launched: only the build matters.
  [ -d build/ios/iphonesimulator/Runner.app ]
  for dev in "iphone:$IPHONE" "ipad:$IPAD"; do
    name=${dev%%:*} S=${dev#*:}
    xcrun simctl install "$S" build/ios/iphonesimulator/Runner.app
    first=1
    for L in "${LANGS[@]}"; do
      loc=${L%%:*} rest=${L#*:}
      [ -z "$LANGS_ONLY" ] || [[ ",$LANGS_ONLY," == *",$loc,"* ]] || continue
      lang=${rest%%:*} region=${rest#*:}
      xcrun simctl terminate "$S" app.marthasit 2>/dev/null || true
      xcrun simctl spawn "$S" defaults write app.marthasit AppleLanguages -array "$lang"
      xcrun simctl spawn "$S" defaults write app.marthasit AppleLocale "$region"
      # The demo church keeps Taiwan's holidays (by its time zone): in other
      # languages its 開國紀念日 shows in English, or as 中华民国, so the
      # calendar's 國定假日 is off there (play-shots.mjs does the same).
      # In the app's own container: its saved settings are not read from the
      # domain the two above are written to.
      prefs=$(xcrun simctl get_app_container "$S" app.marthasit data)/Library/Preferences/app.marthasit
      xcrun simctl spawn "$S" defaults write "$prefs" flutter.calendar_national_holidays -bool $([ $loc = zh-Hant ] && echo true || echo false)
      xcrun simctl launch "$S" app.marthasit >/dev/null
      # The first launch after an install takes longer.
      if [ $first = 1 ]; then sleep 20; first=0; else sleep 12; fi
      # Sometimes the app has not drawn yet: a blank screen is a small file
      # (about 85 KB on the iPhone and 122 KB on the iPad, a drawn page well
      # over), so wait and take it again.
      for try in 1 2 3 4; do
        rm -f "$OUT/$loc-$name-$n.png"  # simctl will not write over a file
        xcrun simctl io "$S" screenshot "$OUT/$loc-$name-$n.png" >/dev/null 2>&1
        [ "$(stat -f%z "$OUT/$loc-$name-$n.png")" -gt $([ $name = ipad ] && echo 150000 || echo 120000) ] && break
        sleep 10
      done
      echo "$OUT/$loc-$name-$n.png"
      if [ $n = 1 ]; then
        arb=$ROOT/app/lib/l10n/app_$(case $loc in (zh-Hant) echo zh ;; (zh-Hans) echo zh_Hans ;; (*) echo "${loc%%-*}" ;; esac).arb
        swift "$ROOT/tools/e2e/ocr-has.swift" "$OUT/$loc-$name-$n.png" \
          "$(plutil -extract homeUpcomingEvents raw -o - "$arb")" || {
          echo "首頁 shows no 近期活動 (no demo calendar event ahead of demo-today?): $OUT/$loc-$name-$n.png" >&2
          exit 1
        }
      fi
    done
  done
done
