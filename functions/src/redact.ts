/**
 * A `/` as typed, or percent-encoded any number of times (`from` of /login).
 */
const SLASH = String.raw`(?:/|%(?:25)*2F)`;
/**
 * What follows these in an address or a document path lets whoever has it in:
 * an invite link's code (/c/ID/join/CODE, /welcome/join/CODE, invites/CODE)
 * joins the church, a calendar link's token (/ical/TOKEN.ics) reads its
 * events. invites/CODE also without a / before it: the Firestore SDK names
 * documents so. Masked as app/web/index.html does for Google Analytics (#301).
 */
const SECRET = new RegExp(`((?:${SLASH}(?:join|ical|invites)|(?<!\\w)invites)${SLASH})[A-Za-z0-9_-]+`, 'gi');

/** Removes invite codes, calendar tokens, and things that look like emails or phone numbers, not dates. */
export function scrub(text: string): string {
  return text
    // First: digits in a code would else be taken for a phone number, leaving the rest of it.
    .replace(SECRET, '$1_code_')
    .replace(/[\w.+-]+@[\w-]+\.[\w.-]+/g, '<email>')
    .replace(/(?<!\d)(?!\d{4}-\d\d-\d\d\b)\+?\d[\d -]{7,}\d/g, '<number>');
}

/**
 * [e] as it may be logged: its kind, code, status, reason code, and its message and
 * stack scrubbed. Never the error itself, which for a Google API error
 * carries the request and the answer (a token, an event's title, its
 * guests).
 */
export function loggable(e: unknown): Error {
  if (!(e instanceof Error)) return new Error(scrub(String(e)));
  const safe = new Error(scrub(e.message));
  safe.name = e.name;
  safe.stack = e.stack === undefined ? undefined : scrub(e.stack);
  const { code, status } = e as { code?: unknown; status?: unknown };
  const plain = (v: unknown) => typeof v === 'string' || typeof v === 'number';
  if (plain(code)) Object.assign(safe, { code });
  if (plain(status)) Object.assign(safe, { status });
  // An HttpsError's reason code (`fail()`'s detail), nothing else of its details.
  const detail = (e as { details?: { detail?: unknown } }).details?.detail;
  if (typeof detail === 'string' && /^\w{1,40}$/.test(detail)) Object.assign(safe, { detail });
  return safe;
}
