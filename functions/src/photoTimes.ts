/**
 * The times of the 行事曆活動 Gemini read off a photo, as `HH:mm`, which is all
 * the app takes: anything else it keeps as an all-day event. Gemini's
 * answers often carry other text after the time (`14:00字`), and apps
 * already installed read them as they are, so it is cut here. An all-day
 * event is better than a wrong time: what cannot be told is left out.
 */

/** Morning or afternoon, when written beside the time. */
const PERIOD = '上午|早上|清晨|凌晨|中午|下午|傍晚|晚上|晚間|午前|午後|오전|오후|[ap]\\.?m\\.?(?![a-z])';
/** A time at the start of a text: H:mm or HH:mm, a word for the period before it or not. */
const TIME = new RegExp(`^\\s*(?:(${PERIOD})\\s*)?(\\d{1,2}):(\\d{2})(?!\\d)`, 'i');
/** The period written after a time; one that a number follows belongs to that number. */
const AFTER = new RegExp(`^[\\s,、(\\[]{0,8}(${PERIOD})\\s{0,8}[)\\]]?(?!\\s*\\d)`, 'i');
const TO = /^\s*(?:[-~‐–—−〜]|至|到|to\b)/i;
/** An end Gemini wrote into another field, saying that it is the end. */
const LABELLED_END = /\bend_?time["']?\s*[:=]\s*["']?/i;
/** A word for a time of day, among what was not read. */
const SOME_PERIOD =
  /[早晨午晚夜夕朝昼晝낮밤]|오전|오후|저녁|새벽|아침|(?<![a-z])(?:[ap]\.?m|noon|midnight|midday|morning|afternoon|evening|night|tonight)(?![a-z])/i;
const MORNING = ['上午', '早上', '午前', '오전', 'am'];
/** Far more than a time, or a start and an end, take to say. */
const MAX_LENGTH = 200;

/** The hour of the day [hour] is in [period], null when the two do not say one. */
function hourIn(period: string, hour: number): number | null {
  if (hour >= 24) return null;
  if (period === '') return hour;
  if (period === 'am') return hour === 12 ? 0 : hour < 12 ? hour : null;
  if (period === '中午') return hour === 11 || hour === 12 ? hour : hour === 1 || hour === 2 ? hour + 12 : null;
  if (['下午', '午後', '오후', 'pm'].includes(period)) return hour > 12 ? hour : hour === 12 ? 12 : hour > 0 ? hour + 12 : null;
  if (period === '傍晚') return hour > 12 ? hour : hour >= 4 && hour <= 7 ? hour + 12 : null;
  // 晚上12:00 is midnight to some and 晚上1:00 is after it: neither is said.
  if (period === '晚上' || period === '晚間') return hour > 12 ? hour : hour >= 5 && hour < 12 ? hour + 12 : null;
  return hour < 12 ? hour : null;
}

const clock = (hour: number, minute: number) => `${String(hour).padStart(2, '0')}:${String(minute).padStart(2, '0')}`;

/** A time as written: [hour] is the one in its own [period], if it has one. */
interface Read {
  written: number;
  hour: number;
  minute: number;
  period: string;
  rest: string;
}

const periodName = (word: string) => word.toLowerCase().replace(/\./g, '');

/** The time [text] starts with, null when there is none or it contradicts itself. */
function readTime(text: string): Read | null {
  const m = TIME.exec(text);
  if (!m) return null;
  let rest = text.slice(m[0].length);
  const after = AFTER.exec(rest);
  if (after) rest = rest.slice(after[0].length);
  const [before, behind] = [periodName(m[1] ?? ''), periodName(after?.[1] ?? '')];
  const period = before || behind;
  const [written, minute] = [Number(m[2]), Number(m[3])];
  const hour = hourIn(period, written);
  if (hour === null || minute >= 60) return null;
  if (before && behind && hourIn(behind, written) !== hour) return null;
  return { written, hour, minute, period, rest };
}

interface Field {
  start?: Read;
  end?: Read;
  /** It names a time of day that was not understood. */
  unsure: boolean;
}

/** The start one field says, and the end when it says both. */
function readField(value: unknown): Field {
  if (typeof value !== 'string') return { unsure: false };
  // Cut before matching: a long run of blanks takes a regex quadratic time.
  const text = value.trim().replace(/\s+/g, ' ').slice(0, MAX_LENGTH).normalize('NFKC');
  const start = readTime(text);
  if (!start) return { unsure: SOME_PERIOD.test(text) };
  const to = TO.exec(start.rest);
  const ranged = to ? readTime(start.rest.slice(to[0].length)) : null;
  if (ranged) return { start, end: ranged, unsure: SOME_PERIOD.test(ranged.rest) };
  const label = LABELLED_END.exec(start.rest);
  const named = label ? readTime(start.rest.slice(label.index + label[0].length)) : null;
  return { start, end: named ?? undefined, unsure: SOME_PERIOD.test(start.rest) };
}

/** The start's hour, taking the end's period when it names none itself; null when that leaves it unsaid. */
function startHour(start: Read, end?: Read): number | null {
  if (start.period || !end?.period || start.written > 12) return start.hour;
  const before = (hour: number) => clock(hour, start.minute) < clock(end.hour, end.minute);
  const carried = hourIn(end.period, start.written);
  if (carried !== null && before(carried)) return carried;
  // 10:00 - 2:00 PM starts in the morning; 3:00 - 5:00 傍晚 does not.
  return start.written >= 6 && before(start.written) ? start.written : null;
}

/** The end as `HH:mm`, taking the start's period when it names none itself. */
function endClock(end: Read, start: Read, startTime: string): string | undefined {
  if (end.period || !start.period || end.written > 12) return clock(end.hour, end.minute);
  const hour = end.written === 12 && MORNING.includes(start.period) ? 12 : hourIn(start.period, end.written);
  // A period carried over that puts the end first was not this end's.
  return hour !== null && clock(hour, end.minute) > startTime ? clock(hour, end.minute) : undefined;
}

/** [event] with `startTime` and `endTime` each an `HH:mm` or absent. */
export function tidyTimes(event: unknown): unknown {
  if (typeof event !== 'object' || event === null) return event;
  const { startTime, endTime, ...rest } = event as { startTime?: unknown; endTime?: unknown };
  const first = readField(startTime);
  const second = readField(endTime);
  // A time of day not understood may change any hour that does not say by itself.
  const sure = (read?: Read) => ((first.unsure || second.unsure) && read && read.written <= 12 ? undefined : read);
  const start = sure(first.start ?? (second.end ? second.start : undefined));
  const end = sure(second.end ?? second.start ?? first.end);
  if (!start) return rest;
  const hour = startHour(start, end);
  if (hour === null) return rest;
  const from = clock(hour, start.minute);
  const to = end && endClock(end, start, from);
  return { ...rest, startTime: from, ...(to && { endTime: to }) };
}
