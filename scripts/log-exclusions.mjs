// Keeps two kinds of addresses out of a project's logs: Cloud Run records
// every request's address and referer by itself, and an invite link's code
// (/c/ID/join/CODE) or a calendar link's token (/ical/TOKEN.ics) lets whoever
// reads it in. Our own log lines mask them (functions/src/redact.ts); these
// requests' records are not kept at all, as Cloud Logging cannot mask.
//
// deploy.sh runs it before it builds, so the rules are there before the code is.
// Safe to re-run: a rule already as below is left alone, one that differs is
// put back, a missing one is added. Other exclusions on the sink, and the
// sink's own filter, are never named, so they stay.
//
//   node scripts/log-exclusions.mjs marthasit-dev
//
// Filters: https://docs.cloud.google.com/logging/docs/view/logging-query-language
import { spawnSync } from 'node:child_process';

const REQUESTS = 'resource.type="cloud_run_revision" AND log_id("run.googleapis.com/requests")';
// A / as typed or percent-encoded any number of times (`from` of /login), as in redact.ts.
const SLASH = '(/|%(25)*2F)';
const INVITE = `=~"(?i)${SLASH}join${SLASH}"`;

// No commas: gcloud splits name=…,filter=… at them.
const RULES = [
  {
    // As set by hand on 2026-12-21, so that it is left alone.
    name: 'calendarfeed-requests',
    description: 'calendarFeed URLs carry a private token (#195b)',
    filter: 'resource.type="cloud_run_revision" AND resource.labels.service_name="calendarfeed" AND log_id("run.googleapis.com/requests")',
  },
  {
    // Any service: /client-error and others get the page's address as referer.
    // Failed requests (5xx) too: they carry the code all the same. What went
    // wrong is in the function's own log, how often in Cloud Run's metrics
    // (but for requests no instance took, which those leave out).
    name: 'invite-link-requests',
    description: 'Invite links carry a code that joins the church (#301)',
    filter: `${REQUESTS} AND (httpRequest.requestUrl${INVITE} OR httpRequest.referer${INVITE})`,
  },
];

const project = process.argv[2];
if (!project) {
  console.error('Usage: node scripts/log-exclusions.mjs <project id>');
  process.exit(2);
}

// Asked for outright, when Cloud Logging itself is down and a fix cannot wait.
if (process.env.SKIP_LOG_EXCLUSIONS === '1') {
  console.error(`
WARNING: LOG EXCLUSIONS SKIPPED (SKIP_LOG_EXCLUSIONS=1) for ${project}, neither checked nor set.
Its logs may be keeping invite codes and calendar tokens that anyone who reads the logs can use.
Once Cloud Logging answers again, run: node scripts/log-exclusions.mjs ${project}
`);
  process.exit(0);
}

/** What `gcloud logging sinks [verb] _Default` prints, or the end of the run. */
function sinks(verb, ...flags) {
  const run = spawnSync('gcloud', ['logging', 'sinks', verb, '_Default', `--project=${project}`, ...flags], {
    encoding: 'utf8',
    env: { ...process.env, CLOUDSDK_ACTIVE_CONFIG_NAME: process.env.MARTHA_GCLOUD_CONFIG || 'martha' },
  });
  if (run.status === 0) return run.stdout;
  console.error(`${(run.stderr || run.error?.message || `gcloud ended by ${run.signal}`).trim()}

LOG EXCLUSIONS NOT CONFIRMED for ${project} (gcloud logging sinks ${verb} failed, see above).
Without them its logs may keep invite codes and calendar tokens that anyone who reads the logs can use.
The account needs logging.sinks.get and logging.sinks.update (roles/logging.configWriter, or owner).
Fix that and run it again: node scripts/log-exclusions.mjs ${project}`);
  process.exit(1);
}

const existing = JSON.parse(sinks('describe', '--format=json')).exclusions ?? [];
const flags = [];
for (const rule of RULES) {
  const now = existing.find((e) => e.name === rule.name);
  const wanted = Object.entries(rule).map(([key, value]) => `${key}=${value}`).join(',');
  if (!now) flags.push(`--add-exclusion=${wanted}`);
  // An empty `disabled` turns it back on (gcloud logging sinks update --help).
  else if (now.disabled || now.filter !== rule.filter || now.description !== rule.description) flags.push(`--update-exclusion=${wanted},disabled=`);
}
if (flags.length) sinks('update', '--quiet', ...flags);
console.log(`Log exclusions of ${project}: ${flags.length ? `${flags.length} added or updated` : 'already in place'}`);
