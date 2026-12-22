#!/bin/sh
# Xcode build phase: sends this build's dSYMs to Crashlytics. Without them
# Crashlytics does not show iOS crashes at all.
#
# The app has no GoogleService-Info.plist (Firebase is configured from
# --dart-define-from-file=config/<env>.json), so the Firebase app ID comes
# from the build's dart defines, which Flutter passes base64-encoded and
# comma-separated in DART_DEFINES.
app_id=""
for define in $(echo "$DART_DEFINES" | tr ',' ' '); do
  pair="$(echo "$define" | base64 --decode 2>/dev/null)"
  case "$pair" in FIREBASE_IOS_APP_ID=*) app_id="${pair#*=}" ;; esac
done
if [ -z "$app_id" ]; then
  echo "note: no FIREBASE_IOS_APP_ID in the dart defines (emulator or demo build); not uploading dSYMs."
  exit 0
fi

# Crashlytics' upload tool comes with the Swift package. Where the package is
# checked out depends on who started the build:
#   - Xcode itself: DerivedData. This is Firebase's documented path,
#     https://firebase.google.com/docs/crashlytics/ios/get-started
#   - Flutter and Shorebird: app/build/ios. Their archives leave BUILD_DIR in
#     DerivedData, so this one cannot be worked out from BUILD_DIR.
# A copy put in Pods by hand comes last.
package="SourcePackages/checkouts/firebase-ios-sdk/Crashlytics"
tried=""
upload() {
  [ -x "$1" ] && exec "$1" -ai "$app_id"
  tried="$tried
  $1"
}
upload "${BUILD_DIR%/Build/*}/$package/run"
upload "$FLUTTER_APPLICATION_PATH/$FLUTTER_BUILD_DIR/ios/$package/run"
upload "$PODS_ROOT/FirebaseCrashlytics/run"
echo "error: cannot upload dSYMs, Crashlytics' run script is at none of:$tried" >&2
exit 1
