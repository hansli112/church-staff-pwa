#!/usr/bin/env bash
# Builds the web app for one environment and deploys it with Cloud Functions.
# The project comes from app/config/<env>.json, so a dev build never lands on
# prod.
#
#   scripts/deploy.sh dev
#   scripts/deploy.sh prod [--only hosting]
#   scripts/deploy.sh dev --only region   # the site that tells which visitors
#                                         # to ask (scripts/regions.mjs)
#
# The rules go with the functions: a feature's rules left behind once kept
# everyone from reading the 家人 its functions had saved.
set -euo pipefail

env_name="${1:?dev or prod}"
shift
only="firestore,storage,functions,hosting"
if [ "${1:-}" = "--only" ]; then only="${2:?what to deploy}"; fi

root="$(cd "$(dirname "$0")/.." && pwd)"
config="$root/app/config/$env_name.json"
[ -f "$config" ] || { echo "No $config: run scripts/firebase-project.sh first" >&2; exit 1; }
project="$(node -p "require('$config').FIREBASE_PROJECT_ID")"
if [[ ",$only," == *",region,"* && "$only" != region ]]; then
  echo "The region site deploys on its own: --only region" >&2
  exit 1
fi
case "${REGION_SITE:-off}" in on|off) ;; *) echo "REGION_SITE is on or off, not \"$REGION_SITE\"" >&2; exit 1 ;; esac
echo "Deploying $only to $project ($env_name)"
# REGION_SITE=on: the pages ask this project's region site, which has to be
# deployed first (--only region). Off, or REGION_URL given: as REGION_URL says.
# All of it is checked here, before the build.
if [[ ",$only," == *",hosting,"* ]]; then
  if [ "${REGION_SITE:-off}" = on ] && [ -z "${REGION_URL:-}" ]; then
    REGION_URL="$(node "$root/scripts/regions.mjs" url "$project")"
  fi
  if [ -n "${REGION_URL:-}" ]; then node "$root/scripts/regions.mjs" check "$project" "$REGION_URL"; fi
  if [ "${REGION_SITE:-off}" = on ]; then
    answer="$(curl -sS --max-time 20 -w ' %{http_code}' "$REGION_URL" || true)"
    case "$answer" in
      '{"ask":true} 200'|'{"ask":false} 200') ;;
      *) echo "$REGION_URL does not answer as the region site (got: ${answer:0:200}). Deploy it first: scripts/deploy.sh $env_name --only region" >&2; exit 1 ;;
    esac
  fi
  # GA4 on the website (landing/analytics.js) goes with the consent box only.
  case "${SITE_ANALYTICS:-off}" in on|off) ;; *) echo "SITE_ANALYTICS is on or off, not \"$SITE_ANALYTICS\"" >&2; exit 1 ;; esac
  if [ "${SITE_ANALYTICS:-off}" = on ]; then
    if [ "${ANALYTICS_CONSENT:-off}" != on ]; then echo "SITE_ANALYTICS=on needs ANALYTICS_CONSENT=on" >&2; exit 1; fi
    node "$root/scripts/site-analytics.mjs" id "$root/app/config" "$project" > /dev/null
    # On prod only with the privacy policy that says so in effect.
    if [ "$project" = marthasit ]; then
      [ -d "$root/landing/node_modules" ] || npm ci --prefix "$root/landing" --silent
      node "$root/scripts/build-site.mjs" --check-counting
    fi
  fi
  # Nor on prod without the question, once the policy in effect speaks of it.
  if [ "$project" = marthasit ] && { [ "${ANALYTICS_CONSENT:-off}" != on ] || [[ "${REGION_URL:-}" != https://* ]]; }; then
    [ -d "$root/landing/node_modules" ] || npm ci --prefix "$root/landing" --silent
    node "$root/scripts/build-site.mjs" --check-asking
  fi
  if [ "${ANALYTICS_CONSENT:-off}" = on ] && [[ "${REGION_URL:-}" != https://* ]]; then
    echo "Warning: ANALYTICS_CONSENT=on without REGION_SITE=on asks every visitor for consent, not only Europe's" >&2
  fi
fi
# Git ignores this switch, so one left behind would bring the schedules back.
if [ "$project" = "marthasit-dev" ] && [ -f "$root/functions/dev-schedules.on" ]; then
  echo "Note: functions/dev-schedules.on is present, so dev's 13 schedules deploy too" >&2
fi

# 新功能 (scripts/whats-new.mjs): a prod web release says what is new, or
# WHATS_NEW=none that it has nothing to. It only reads, so it stops
# the deploy before anything on the live project is changed.
live="${WEB_LIVE_ORIGIN-https://$project.web.app}"
if [ "$env_name" = prod ] && [[ ",$only," == *",hosting,"* ]] && [ -n "$live" ]; then
  node "$root/scripts/whats-new.mjs" check "$live"
fi

# The platform's request logs would keep invite codes and calendar tokens.
# Before anything is built or published, so that a failure stops the deploy.
if [[ "$only" == *functions* || "$only" == *hosting* ]]; then node "$root/scripts/log-exclusions.mjs" "$project"; fi

if [[ ",$only," == *",hosting,"* ]]; then
  # Flutter removes only its tracked outputs. Start with a fresh generated
  # web directory so hashes/markers from dev cannot leak into prod (or vice
  # versa). Published immutable assets live separately in .firebase/web-assets
  # and survive this cleanup, including when the build or deploy fails.
  rm -rf -- "$root/app/build/web"
  # Flutter's build cache can keep generated code across builds: a deploy
  # once shipped a web plugin registrant from before a plugin was swapped.
  # A release build compiles everything anyway.
  rm -rf -- "$root/app/.dart_tool/flutter_build"
  # --wasm also builds the JS version: Chrome and Android run the faster
  # wasm one, Safari, iOS and Firefox (which cannot) the JS one.
  # SUPPORT_PAYMENTS=on also puts 支持馬大別忙 in the web app, a link to the
  # website's support page (hosting-predeploy.sh turns the page's payments on).
  # ANALYTICS_CONSENT=on: the web app counts only as the cookie consent
  # script allows (hosting-predeploy.sh puts it in the page).
  # APP_COMMIT: the last commit that changed app/ (-dirty with changes or
  # new files not committed), which the errors the web app reports say they came from
  # with the release (logClientError's serviceContext.version). Not HEAD:
  # a commit elsewhere would make a new release of the same app.
  app_commit="$(git -C "$root" log -1 --format=%h --abbrev=7 -- app 2>/dev/null || true)"
  if [ -n "$app_commit" ] && [ -n "$(git -C "$root" status --porcelain -- app 2>/dev/null)" ]; then app_commit="$app_commit-dirty"; fi
  # APP_BUILT: when that commit was made, yyyyMMddHHmm in UTC+8 (0 outside a
  # repository): what platform/app's minBuild.web compares, as release IDs
  # are content hashes that do not order (docs/firebase-setup.md〈要求更新〉).
  app_built="$(TZ=Asia/Taipei git -C "$root" log -1 --format=%cd --date=format-local:%Y%m%d%H%M -- app 2>/dev/null || true)"
  app_built="${app_built:-0}"
  ( cd "$root/app" && flutter build web --wasm --no-strip-wasm --dart-define-from-file="config/$env_name.json" \
      --dart-define="SUPPORT_PAYMENTS=${SUPPORT_PAYMENTS:-off}" --dart-define="APP_COMMIT=$app_commit" \
      --dart-define="ANALYTICS_CONSENT=${ANALYTICS_CONSENT:-off}" \
      --dart-define="APP_BUILT=$app_built" )
  # The functions' names stay here, out of what users download: the errors
  # the web app reports say wasm-function[4284], which
  # `node scripts/wasm-names.mjs name .firebase/wasm-names/<project>` names.
  node "$root/scripts/wasm-names.mjs" strip "$root/app/build/web" "$root/.firebase/wasm-names/$project"
  "$root/scripts/storage-cors.sh" "$env_name"
fi

firebase() { "$root/scripts/firebase.sh" "$project" "$@"; }
# firebase deploy has quit 0 after "Quota Exceeded" without publishing
# anything, so a success needs "Deploy complete!" in its output, not only
# exit 0. The output still shows live (tee); the exit code is firebase's own.
# Ctrl-C stops the script (a deploy interrupted is not one to retry), and the
# temp file goes either way.
deploy_log=""
config_copy=""
trap '[ -z "$deploy_log" ] || rm -f "$deploy_log"; [ -z "$config_copy" ] || rm -f "$config_copy"' EXIT
trap 'exit 130' INT TERM
deploy() {
  local code=0
  deploy_log="$(mktemp)"
  firebase deploy --only "$only" --non-interactive ${config_copy:+--config "$config_copy"} 2>&1 | tee "$deploy_log" || code="${PIPESTATUS[0]}"
  if [ "$code" -eq 0 ] && ! grep -q "Deploy complete!" "$deploy_log"; then
    echo "firebase deploy exited 0 but did not print \"Deploy complete!\": treating it as failed" >&2
    code=1
  fi
  rm -f "$deploy_log"
  deploy_log=""
  return "$code"
}

# Delete old Functions images, or they add a small monthly bill. Without this
# policy the deploy reports an error even when every function deployed. The
# image repository exists only after the first Functions deploy, so before
# that this does nothing.
policy() {
  [[ ",$only," == *",functions,"* ]] || return 0
  firebase functions:artifacts:setpolicy --location asia-east1 --non-interactive --force || true
}

# The consent script's region file on another domain (REGION_URL) has to be
# allowed by the pages' policies, which are firebase.json's: deploy a copy
# that does, beside it, as its paths are relative (scripts/region-url.mjs).
# So has GA4 on the website's pages (SITE_ANALYTICS=on,
# scripts/site-analytics.mjs), in the same copy.
if [[ ",$only," == *",hosting,"* ]]; then
  if [ "${SITE_ANALYTICS:-off}" = on ]; then
    config_copy="$root/firebase.region.json"
    node "$root/scripts/site-analytics.mjs" config "$root/firebase.json" "$config_copy"
  fi
  if [[ "${REGION_URL:-}" == https://* ]]; then
    export REGION_URL
    from="${config_copy:-$root/firebase.json}"
    config_copy="$root/firebase.region.json"
    node "$root/scripts/region-url.mjs" "$REGION_URL" "$from" "$config_copy"
  fi
fi

policy

# --only region: that site alone, from a config and files of its own.
if [ "$only" = region ]; then
  config_copy="$root/build/region-site/$project/firebase.json"
  node "$root/scripts/regions.mjs" build "$project" "$(dirname "$config_copy")"
  only=hosting
fi

# On a new project the first Functions deploy can fail while Eventarc
# permissions propagate ("Retry the deployment in a few minutes"), and any
# project can hit "Quota Exceeded" and quit without finishing.
if ! deploy; then
  echo "Deploy failed; retrying once in 3 minutes (new projects need this)" >&2
  policy
  sleep 180
  deploy || { code=$?; echo "Deploy failed again: nothing is known to be published. Check the output above and run it again." >&2; exit "$code"; }
fi
