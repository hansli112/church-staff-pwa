#!/usr/bin/env bash
# Puts the website (landing page, support page, blog, legal pages) into the
# web build before a Hosting deploy. The landing page is the site's front
# page (index.html), so the Flutter app shell moves to app.html, where
# firebase.json rewrites the app's paths; any other is a 404 (404.html).
set -euo pipefail
: "${GCLOUD_PROJECT:?Firebase project id is required}"

root="$(cd "$(dirname "$0")/.." && pwd)"
web="$root/app/build/web"

# GA4 on the website (landing/analytics.js) goes with the consent box only.
case "${SITE_ANALYTICS:-off}" in on|off) ;; *) echo "SITE_ANALYTICS is on or off, not \"$SITE_ANALYTICS\"" >&2; exit 1 ;; esac
measurement_id=""
if [ "${SITE_ANALYTICS:-off}" = on ]; then
  if [ "${ANALYTICS_CONSENT:-off}" != on ]; then echo "SITE_ANALYTICS=on needs ANALYTICS_CONSENT=on" >&2; exit 1; fi
  measurement_id="$(node "$root/scripts/site-analytics.mjs" id "$root/app/config" "$GCLOUD_PROJECT")"
fi

# Fail closed on unsupported build kinds before moving HTML or rewriting
# fonts. Fingerprinting/snapshotting still happens only after font rewriting.
node "$root/scripts/fingerprint-web.mjs" "$web" --check-build

# The website's posts go on the production site no earlier than their date.
[ -d "$root/landing/node_modules" ] || npm ci --prefix "$root/landing" --silent
if [ "${GCLOUD_PROJECT:-}" = marthasit ]; then
  node "$root/scripts/build-site.mjs" --check-dates
  if [ "${SITE_ANALYTICS:-off}" = on ]; then node "$root/scripts/build-site.mjs" --check-counting; fi
  # Once the policy in effect says Europe is asked first, not without that.
  if [ "${ANALYTICS_CONSENT:-off}" != on ] || [[ "${REGION_URL:-}" != https://* ]]; then node "$root/scripts/build-site.mjs" --check-asking; fi
  origin="https://marthasit.com"
else
  origin="https://${GCLOUD_PROJECT:-marthasit-dev}.web.app"
fi

# Releases older than 14 days (the newest 10 always stay) leave the archive,
# or every deploy uploads every release ever published
# (scripts/prune-web-archive.mjs says what an old app loses). It stops the
# deploy if the release the site serves now is not in the archive, which
# this deploy would otherwise take off Hosting with every one before it;
# before anything in the build is changed.
# WEB_LIVE_ORIGIN= (empty) skips that, for a site that is not this one.
live="${WEB_LIVE_ORIGIN-$origin}"
node "$root/scripts/prune-web-archive.mjs" "$root/.firebase/web-assets" --project "$GCLOUD_PROJECT" ${live:+--live "$live"}

# Only a fresh Flutter build has its shell in index.html; a second run must
# not move the landing page over it.
if grep -q flutter_bootstrap "$web/index.html"; then
  mv "$web/index.html" "$web/app.html"
fi

# The Firebase JS SDK preloaded with the page, in the version the app
# imports (scripts/firebase-preload.mjs).
node "$root/scripts/firebase-preload.mjs" "$web" "$root/app/.dart_tool/package_config.json"

# Fonts named after their contents, so a new build's icons are never drawn
# with an old cached font (scripts/fingerprint-fonts.mjs).
node "$root/scripts/fingerprint-fonts.mjs" "$web"


# Hash JS and snapshot assets only after build-time asset rewriting. Keep
# the retained releases' immutable JS/asset bundles and loose fonts in the
# project archive, so an older/in-flight bootstrap still resolves its
# matching manifest/fonts.
node "$root/scripts/fingerprint-web.mjs" "$web" \
  --archive "$root/.firebase/web-assets" --project "$GCLOUD_PROJECT"

# The website, built from landing/ (scripts/build-site.mjs).
# 線上支持 (ECPay) on the support page: off unless the deploy asks for it,
# e.g. SUPPORT_PAYMENTS=on scripts/deploy.sh dev --only hosting. Turn it on
# only where ecpayStart is set up (docs/firebase-setup.md).
# Cookie consent for usage statistics (landing/consent.js): the same, with
# ANALYTICS_CONSENT=on (deploy.sh builds the app with it too). REGION_URL:
# where it asks which visitors to ask (scripts/region-url.mjs).
# SITE_ANALYTICS=on: the website counts in GA4 too, as the web app does.
pages="$(node "$root/scripts/build-site.mjs" "$web" --origin "$origin" --project "${GCLOUD_PROJECT:-}" \
  --payments "${SUPPORT_PAYMENTS:-off}" --consent "${ANALYTICS_CONSENT:-off}" \
  --region-url "${REGION_URL:-/region.json}" --analytics "${SITE_ANALYTICS:-off}" --measurement-id "$measurement_id")"

# Search engines see only the production site, and not the church pages
# (a church's name is not meant to show up in search results).
if [ "${GCLOUD_PROJECT:-}" = marthasit ]; then
  printf 'User-agent: *\nDisallow: /c/\nDisallow: /client-error\nDisallow: /support/pay\n\nSitemap: %s/sitemap.xml\n' "$origin" > "$web/robots.txt"
  cat > "$web/sitemap.xml" <<XML
<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
$(printf '%s\n' "$pages" | awk -v origin="$origin" '{ printf "  <url><loc>%s%s</loc>%s</url>\n", origin, $1, $2 ? "<lastmod>" $2 "</lastmod>" : "" }')
</urlset>
XML
else
  printf 'User-agent: *\nDisallow: /\n' > "$web/robots.txt"
  rm -f "$web/sitemap.xml"
fi

# The one page of the app's that is not its shell: a policy for its scripts,
# as the website's pages and the shell have theirs (scripts/csp.mjs).
if [ -f "$web/calendar-done.html" ]; then node "$root/scripts/csp.mjs" "$web/calendar-done.html"; fi

# The 新功能 this release has, for the next one's check (scripts/deploy.sh).
node "$root/scripts/whats-new.mjs" publish "$web"

# Whom to tell about a security problem (RFC 9116, which wants it renewed
# within a year: each deploy does).
mkdir -p "$web/.well-known"
printf 'Contact: mailto:support@marthasit.com\nExpires: %s\nPreferred-Languages: zh-TW, en\nCanonical: %s/.well-known/security.txt\n' \
  "$(node -p 'new Date(Date.now() + 360 * 86400e3).toISOString().slice(0, 10) + "T00:00:00Z"')" "$origin" > "$web/.well-known/security.txt"

# A region site's domain is in the pages' policy (deploy.sh, REGION_URL): part
# of the release, as the rest of the policy is.
if [[ "${REGION_URL:-}" == https://* ]]; then node "$root/scripts/regions.mjs" mark "$REGION_URL" "$web/app.html"; fi

# Freeze this boot's shell/engine/runtime and strict hashes. Initial offline
# install leaves deferred modules optional; only an explicit update stages
# the complete release. Old published releases stay in the archive until pruned above.
node "$root/scripts/release-web.mjs" "$web" \
  --archive "$root/.firebase/web-assets" --project "$GCLOUD_PROJECT"
