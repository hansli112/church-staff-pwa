#!/usr/bin/env bash
# Runs every check CI runs: Flutter analyze and tests, Cloud Functions
# typecheck and tests, the security-rules tests on the emulators, and the
# tests of the scripts themselves.
#
#   scripts/check.sh            # everything
#   scripts/check.sh app        # only the Flutter app
#   scripts/check.sh functions  # only Cloud Functions
#   scripts/check.sh rules      # only firestore.rules / storage.rules
#   scripts/check.sh contract   # the Backend contract on the emulators, in Chrome
#   scripts/check.sh scripts    # scripts/test: the website build, CSP, deploy
#
# CI splits the app's test files over several jobs: TEST_SHARDS=3 TEST_SHARD=0
# runs one third of them. Without these, `app` runs every test.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
what="${1:-all}"

run_app() {
  cd "$root/app"
  flutter pub get >/dev/null
  flutter gen-l10n
  dart format --output=none --set-exit-if-changed lib test
  flutter analyze
  if [ -n "${TEST_SHARDS:-}" ]; then
    # Whole test files per shard, not --total-shards: that one compiles
    # every file in every shard.
    local files
    files=$(find test -name '*_test.dart' | sort |
      awk -v n="$TEST_SHARDS" -v i="${TEST_SHARD:?TEST_SHARD goes with TEST_SHARDS}" 'NR % n == i')
    flutter test --no-pub $files
  else
    flutter test --no-pub
  fi
}

run_functions() {
  cd "$root/functions"
  [ -d node_modules ] || npm ci
  npm run typecheck
  npm test
}

run_rules() {
  cd "$root/firestore-tests"
  [ -d node_modules ] || npm ci
  npm test
}

# scripts/test. The website build reads the website's packages (landing/), the
# Firebase preload the app's firebase_core_web (flutter pub get).
run_scripts() {
  cd "$root/landing"
  [ -d node_modules ] || npm ci
  cd "$root/app"
  flutter pub get >/dev/null
  cd "$root"
  node --test scripts/test/*.test.mjs
}

# The contract tests (app/test/contract) on FirebaseBackend: all four
# emulators with the built functions, the app's tests in Chrome. The same
# cases run on MemoryBackend in `app`. The browser-only connectivity test
# goes with them: `app` skips it.
run_contract() {
  cd "$root/functions"
  [ -d node_modules ] || npm ci
  npm run build
  cd "$root/app"
  flutter pub get >/dev/null
  # The webhook, calendar and ECPay functions read secrets; any will do here. A
  # .secret.local of your own is used as it is.
  local secrets="$root/functions/.secret.local"
  if [ ! -f "$secrets" ]; then
    trap "rm -f '$secrets'" EXIT
    {
      echo "CALENDAR_TOKEN_KEY=$(node -e "process.stdout.write(require('crypto').randomBytes(32).toString('base64'))")"
      echo "GOOGLE_OAUTH_CLIENT_ID=contract"
      echo "GOOGLE_OAUTH_CLIENT_SECRET=contract"
      echo "ECPAY_HASH_KEY=contract"
      echo "ECPAY_HASH_IV=contract"
    } >"$secrets"
  fi
  cd "$root"
  npx --prefix functions firebase emulators:exec --only auth,firestore,functions,storage --project demo-martha \
    "cd app && flutter test --no-pub --platform chrome --concurrency=1 test/contract/firebase_contract_test.dart test/data/connectivity_browser_test.dart"
}

case "$what" in
  app) run_app ;;
  functions) run_functions ;;
  rules) run_rules ;;
  contract) run_contract ;;
  scripts) run_scripts ;;
  all) run_app; run_functions; run_rules; run_contract; run_scripts ;;
  *) echo "unknown target: $what" >&2; exit 2 ;;
esac
