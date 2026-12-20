/**
 * iCalendar (RFC 5545), only what the app writes: a calendar of events,
 * for a calendar app to subscribe to (calendarFeed.ts).
 */
export interface IcalEvent {
  /** Stays the same while it is the same event: a new day for it is a move. */
  uid: string;
  title: string;
  /** All day: the days `YYYY-MM-DD`, [last] included. Else two instants, [end] missing when there is none. */
  when: { allDay: true; first: string; last: string } | { allDay: false; start: number; end?: number };
  /** When it last changed. */
  changed: Date;
}

/** [text] as a TEXT value (3.3.11): control characters have no place in one. */
const escaped = (text: string) =>
  text
    .replace(/\r\n?|\n/g, '\n')
    // eslint-disable-next-line no-control-regex
    .replace(/[\u0000-\u0009\u000b-\u001f\u007f]/g, ' ')
    .replace(/[\\;,]/g, (c) => `\\${c}`)
    .replace(/\n/g, '\\n');

/** [line] in pieces of at most 75 octets, each after the first led by a space (3.1), no character cut in two. */
export function folded(line: string): string {
  const out: string[] = [];
  let piece = '';
  let size = 0;
  for (const c of line) {
    const bytes = Buffer.byteLength(c);
    if (size + bytes > 75) {
      out.push(piece);
      piece = ' ';
      size = 1;
    }
    piece += c;
    size += bytes;
  }
  return [...out, piece].join('\r\n');
}

const day = (dateKey: string) => dateKey.replaceAll('-', '');
/** An instant in UTC, `20261224T110000Z`: the same moment on whatever clock it is read. */
const instant = (ms: number) => new Date(ms).toISOString().replace(/[-:]|\.\d{3}/g, '');
const dayAfter = (dateKey: string) => new Date(Date.parse(`${dateKey}T00:00:00Z`) + 86400e3).toISOString().slice(0, 10);

/**
 * [events] as a calendar called [name]. [timeZone] is the one it is of;
 * [refresh], how often to look again, in hours: both only advice.
 */
export function icalendar(c: { name: string; timeZone: string; refresh: number; events: IcalEvent[] }): string {
  const name = escaped(c.name);
  const lines = [
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//marthasit.com//Martha, sit//EN',
    'CALSCALE:GREGORIAN',
    'METHOD:PUBLISH',
    // RFC 7986's, and the ones calendar apps went by before it.
    `NAME:${name}`,
    `X-WR-CALNAME:${name}`,
    `X-WR-TIMEZONE:${c.timeZone}`,
    `REFRESH-INTERVAL;VALUE=DURATION:PT${c.refresh}H`,
    `X-PUBLISHED-TTL:PT${c.refresh}H`,
    ...c.events.flatMap((e) => [
      'BEGIN:VEVENT',
      `UID:${e.uid}`,
      `DTSTAMP:${instant(e.changed.getTime())}`,
      `LAST-MODIFIED:${instant(e.changed.getTime())}`,
      ...(e.when.allDay
        ? [
            `DTSTART;VALUE=DATE:${day(e.when.first)}`,
            `DTEND;VALUE=DATE:${day(dayAfter(e.when.last))}`,
            // Not the whole day taken.
            'TRANSP:TRANSPARENT',
          ]
        : [`DTSTART:${instant(e.when.start)}`, ...(e.when.end === undefined ? [] : [`DTEND:${instant(e.when.end)}`])]),
      `SUMMARY:${escaped(e.title)}`,
      'END:VEVENT',
    ]),
    'END:VCALENDAR',
  ];
  return lines.map((l) => `${folded(l)}\r\n`).join('');
}
