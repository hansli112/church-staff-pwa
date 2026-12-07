#!/bin/bash
# App Store screenshots (store/ios/<language>-<iphone|ipad>-<n>.png): the
# showcase demo on an iPhone 6.9" (1320×2868) and an iPad 13" (2064×2752)
# simulator, the same four pages as Google Play (play-shots.mjs) and the
# website's homepage, in nine languages (or the ones given, by App Store
# locale, e.g. de-DE,it). DEMO_ROUTE opens the demo on each
# page, so nothing is tapped. The church's logo comes from
# marthasit-dev.web.app, so the simulators need the network.
#
#   tools/e2e/ios-shots.sh <iPhone 6.9" simulator> <iPad 13" simulator> <next Sunday, 2026-12-06> [page numbers, e.g. 1,3] [languages, e.g. de-DE,it]
#
# flutter run builds one architecture: `flutter build ios --simulator`
# fails on Xcode 27 (Flutter.framework "does not contain architectures").
set -euo pipefail
IPHONE=$1 IPAD=$2 SUNDAY=$3 ONLY=${4:-1,2,3,4} LANGS_ONLY=${5:-}
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
OUT=$ROOT/store/ios
FLUTTER=${FLUTTER:-$HOME/development/flutter/bin/flutter}
ROUTES=(/home "/rosters/sunday/$SUNDAY" /calendar /rosters/plan/sunday)
LANGS=(zh-Hant:zh-Hant-TW:zh_TW zh-Hans:zh-Hans-CN:zh_CN en-US:en-US:en_US ja:ja-JP:ja_JP ko:ko-KR:ko_KR
  de-DE:de-DE:de_DE es-ES:es-ES:es_ES it:it-IT:it_IT pt-PT:pt-PT:pt_PT)

for S in "$IPHONE" "$IPAD"; do
  xcrun simctl boot "$S" 2>/dev/null || true
  xcrun simctl status_bar "$S" override --time 9:41 --dataNetwork wifi --wifiMode active --wifiBars 3 \
    --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100
done

cd "$ROOT/app"
for n in 1 2 3 4; do
  [[ ",$ONLY," == *",$n,"* ]] || continue
  route=${ROUTES[$((n - 1))]}
  "$FLUTTER" run -d "$IPHONE" --debug --no-resident --dart-define=MARTHA_ENV=demo \
    --dart-define=DEMO_SHOWCASE=true --dart-define=DEMO_ROUTE="$route" </dev/null | tail -2 || true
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
    done
  done
done
