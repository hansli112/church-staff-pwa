import { logger } from 'firebase-functions/v2';

import { isChurchId } from './access.js';
import { fail, type Caller } from './common.js';
import { scrub } from './redact.js';

const MAX_MESSAGE = 1000;
// The page keeps 100 frames (app/web/index.html); a wasm stack's are
// about 100 characters each. A longer one is cut at its end, keeping where
// it was thrown, not turned away: an app from before the limit was raised
// cuts at 8000, one after it at 16000, whichever reaches older functions.
const MAX_STACK = 16000;
const MAX_FIELD = 200;
const MAX_AGENT = 300;
/** The build it ran: the commit and release (`3e4cdab-0123…`), or `development`. */
const VERSION = /^[A-Za-z0-9][A-Za-z0-9._+-]{0,63}$/;

/**
 * Search and link-preview crawlers: they render the page without every
 * asset (Googlebot fails to load images), and nobody can act on it. A
 * token like `Googlebot/2.1`, a word (bot, crawler, spider), or a known
 * one; not any "bot" inside a name (a CUBOT phone is a person).
 */
const CRAWLER = /\wbot\/|\b(?:bot|crawler|spider)\b|[a-z](?:crawler|spider)\/|slurp|facebookexternalhit|google-inspectiontool|adsbot|mediapartners/i;

/**
 * Web clients report uncaught errors here (Crashlytics does not support
 * the web). The entry is shaped as a ReportedErrorEvent so Error Reporting
 * groups it and emails the project owner about new kinds of errors.
 *
 * Only uid, church ID and the error itself are kept: no names, emails or
 * roster content. With it, to tell where it happened: the page up (its
 * route's pattern), what the framework was doing ("while dispatching a
 * pointer event", cut before any widget's arguments by the app), its
 * library, whether nothing caught it (fatal), and the browser (agent). To
 * tell what led to it: the last pages up, each with how long before it
 * (trail, route patterns too), and how much memory the page used (memory),
 * as the wasm renderer can fail once it runs short. The build it ran
 * (version) goes in serviceContext, where Error Reporting shows and filters
 * by it: each build numbers its wasm functions anew, so one error comes
 * back as a new one in each build, and an old tab's as new too. These are fields of the
 * entry, not of the message, so they do not split Error Reporting's groups;
 * an app too old to send them, or one sending something else, still has
 * its error logged.
 *
 * Signed out too: the loading and sign-in pages fail as well, and the
 * first error of a page load is the one that tells most.
 */
export function logClientError(caller: Caller | null, data: unknown) {
  const input = data as {
    message?: unknown; stack?: unknown; churchId?: unknown;
    screen?: unknown; during?: unknown; library?: unknown; fatal?: unknown; agent?: unknown;
    trail?: unknown; memory?: unknown; version?: unknown;
  };
  if (typeof input?.message !== 'string' || input.message.length > MAX_MESSAGE) {
    fail('invalid-argument', 'unknown');
  }
  if (typeof input.stack !== 'string') {
    fail('invalid-argument', 'unknown');
  }
  if (typeof input.agent === 'string' && CRAWLER.test(input.agent.slice(0, MAX_AGENT))) return {};
  const cid = isChurchId(input.churchId) ? input.churchId : null;
  const message = scrub(input.message);
  const stack = scrub(input.stack.slice(0, MAX_STACK));
  const version = typeof input.version === 'string' && VERSION.test(input.version) ? input.version : null;
  // write(), not error(): error() appends this function's own stack trace,
  // which Error Reporting would group by instead of the client's.
  logger.write({
    severity: 'ERROR',
    message: `${message}\n${stack}`,
    '@type': 'type.googleapis.com/google.devtools.clouderrorreporting.v1beta1.ReportedErrorEvent',
    serviceContext: { service: 'web-client', ...(version ? { version } : {}) },
    ...(caller ? { context: { user: caller.uid } } : {}),
    uid: caller?.uid ?? null,
    cid,
    screen: short(input.screen),
    during: short(input.during),
    library: short(input.library),
    fatal: typeof input.fatal === 'boolean' ? input.fatal : null,
    // The browser: an error can be its engine's (skwasm), not the app's.
    agent: typeof input.agent === 'string' && input.agent.length <= MAX_AGENT ? scrub(input.agent) : null,
    trail: short(input.trail),
    memory: short(input.memory),
  });
  return {};
}

/** A short string as sent, scrubbed; else null. */
const short = (v: unknown) => (typeof v === 'string' && v.length > 0 && v.length <= MAX_FIELD ? scrub(v) : null);
