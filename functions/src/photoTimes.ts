/**
 * The times of the 行事曆活動 Gemini read off a photo, as `HH:mm`, which is all
 * the app takes: anything else it keeps as an all-day event. Gemini's
 * answers often carry other text after the time (`14:00字`), and apps
 * already installed read them as they are, so it is cut here.
 */

/** Morning or afternoon, when written beside the time. */
const PERIOD = '上午|早上|清晨|凌晨|中午|下午|晚上|午前|午後|오전|오후|[ap]\\.?m\\.?(?![a-z])';
/** A time at the start of a text: a word for the period, H:mm or HH:mm, or am/pm after. */
const TIME = new RegExp(`^\\s*(${PERIOD})?\\s*(\\d{1,2}):(\\d{2})(?!\\d)(?:\\s*([ap]\\.?m\\.?(?![a-z])))?`, 'i');
const TO = /^\s*(?:[-~‐–—−〜]|至|到|to\b)/i;
/** An end Gemini wrote into another field, saying that it is the end. */
const LABELLED_END = /\bend_?time["']?\s*[:=]\s*["']?/i;

/** The hour of the day [hour] is in [period], null when the two do not say one. */
function hourIn(period: string, hour: number): number | null {
  if (period === '') return hour < 24 ? hour : null;
  if (period === 'am') return hour === 12 ? 0 : hour < 12 ? hour : null;
  if (period === '中午') return hour === 11 || hour === 12 ? hour : hour === 1 || hour === 2 ? hour + 12 : null;
  if (['下午', '午後', '오후', 'pm', '晚上'].includes(period)) {
    if (hour > 12) return hour < 24 ? hour : null;
    // 晚上12:00 is midnight to some and 晚上1:00 is after it: neither is said.
    if (period === '晚上') return hour >= 5 && hour < 12 ? hour + 12 : null;
    return hour === 12 ? 12 : hour > 0 ? hour + 12 : null;
  }
  return hour < 12 ? hour : null;
}

interface Read {
  time: string;
  period: string;
  rest: string;
}

/** The time [text] starts with. [before] is the period of the start it ends, if it names none. */
function readTime(text: string, before = ''): Read | null {
  const m = TIME.exec(text);
  if (!m) return null;
  const own = (m[1] ?? m[4] ?? '').toLowerCase().replace(/\./g, '');
  const [written, minute] = [Number(m[2]), Number(m[3])];
  // 下午2:00-4:00 ends in the afternoon too; 14:00 says so by itself.
  const period = own || (written > 12 ? '' : before);
  const hour = hourIn(period, written);
  if (hour === null || minute >= 60) return null;
  return { time: `${String(hour).padStart(2, '0')}:${String(minute).padStart(2, '0')}`, period: own, rest: text.slice(m[0].length) };
}

/** The start one field says, and the end when it says both. */
function readField(value: unknown): { start?: string; end?: string } {
  if (typeof value !== 'string') return {};
  const text = value.normalize('NFKC');
  const start = readTime(text);
  if (!start) return {};
  const to = TO.exec(start.rest);
  let end = to ? readTime(start.rest.slice(to[0].length), start.period) : null;
  // A period carried over that puts the end first was not this end's.
  if (end && start.period && !end.period && end.time <= start.time) end = null;
  if (end) return { start: start.time, end: end.time };
  const label = LABELLED_END.exec(start.rest);
  const named = label ? readTime(start.rest.slice(label.index + label[0].length)) : null;
  return { start: start.time, end: named?.time };
}

/** [event] with `startTime` and `endTime` each an `HH:mm` or absent. */
export function tidyTimes(event: unknown): unknown {
  if (typeof event !== 'object' || event === null) return event;
  const { startTime, endTime, ...rest } = event as { startTime?: unknown; endTime?: unknown };
  const first = readField(startTime);
  const second = readField(endTime);
  const start = first.start ?? (second.end ? second.start : undefined);
  const end = second.end ?? second.start ?? first.end;
  return { ...rest, ...(start && { startTime: start }), ...(end && { endTime: end }) };
}
