// The day every picture of the demo is taken on (the file demo-today beside
// this, which ios-shots.sh reads too): a Monday early in its month, so the
// demo calendar's events are all still ahead. The time is main.dart's
// DEMO_TODAY's, the screenshots' status bar's.
import fs from 'node:fs';

export const DEMO_TODAY = fs.readFileSync(new URL('./demo-today', import.meta.url), 'utf8').trim();

/** 9:41 on that day, in this machine's time zone, as the browser's. */
export const DEMO_NOW = new Date(`${DEMO_TODAY}T09:41:00`);

// The clips count on it (record.mjs): the days they tap (up to 20 after)
// and the Sundays they arrange are all in the same month, and the free
// weekdays they mark are the week after.
if (DEMO_NOW.getDay() !== 1 || DEMO_NOW.getDate() > 7) {
  throw new Error(
    `demo-today is ${DEMO_TODAY}: it has to be its month's first Monday, so the calendar's events are still ahead ` +
      `and the days record.mjs taps and arranges are in that month.`,
  );
}

/** `YYYY-MM-DD` of [date] here. */
export const isoDay = (date) =>
  `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}-${String(date.getDate()).padStart(2, '0')}`;

/** The first Sunday after that day. */
export const NEXT_SUNDAY = (() => {
  const d = new Date(DEMO_NOW);
  d.setDate(d.getDate() + (7 - d.getDay() || 7));
  return isoDay(d);
})();
