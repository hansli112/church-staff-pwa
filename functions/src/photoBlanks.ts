import type { Firestore } from 'firebase-admin/firestore';

import { isDateKey } from './common.js';
import { characters, nameKey } from './text.js';

/** The one of [duties] that [role] is, as the app's `dutyAsSet` (testdata/duty_names.json). */
export function dutyAsSet(role: string, duties: string[]) {
  const written = role.trim();
  if (duties.includes(written)) return written;
  const same = duties.filter((d) => nameKey(d) === nameKey(written));
  return same.length === 1 ? same[0] : written;
}

/** Whether two duty names are near enough for the app to ask if they are one, as its `nearlyOneDuty` (testdata/duty_names.json). */
export function nearlyOneDuty(a: string, b: string) {
  const [x, y] = [characters(nameKey(a)), characters(nameKey(b))];
  if (x.length < 2 || y.length < 2) return false;
  if (x.length === y.length) return x.filter((c, i) => c !== y[i]).length <= 1;
  const [short, long] = x.length < y.length ? [x, y] : [y, x];
  return [0, long.length - short.length].some((from) => short.every((c, i) => c === long[from + i]));
}

/** A day, however many rows it is on. */
interface DayRead {
  row: object & { duties: unknown[] };
  listed: Set<string>;
  filled: Set<string>;
}

/** Each day of [rows] by its date; a row that is not as asked is left out. */
function daysOf(rows: unknown[], duties: string[]) {
  const days = new Map<string, DayRead>();
  for (const row of rows) {
    const { date, duties: read } = (row ?? {}) as { date?: unknown; duties?: unknown };
    if (typeof date !== 'string' || !Array.isArray(read)) continue;
    let day = days.get(date.trim());
    if (!day) days.set(date.trim(), (day = { row: row as DayRead['row'], listed: new Set(), filled: new Set() }));
    for (const duty of read) {
      const { role, people } = (duty ?? {}) as { role?: unknown; people?: unknown };
      if (typeof role !== 'string') continue;
      const name = dutyAsSet(role, duties);
      day.listed.add(name);
      if (Array.isArray(people) && people.some((p) => typeof p === 'string' && p.trim())) day.filled.add(name);
    }
  }
  return days;
}

/**
 * Whether the saved roster of a day, if there is one, has [role] with
 * nobody. Apps before 1.0.15 write a blank cell over what is saved, for a
 * 負責人 of only some duties (before 1.0.14, for anyone): it must not take
 * anyone off, nor put back a duty the day was saved without.
 */
function takesBlank(saved: unknown, role: string) {
  if (!Array.isArray(saved)) return true;
  const duty = (saved as { role?: unknown; people?: unknown[] }[]).find((d) => d.role === role);
  return duty !== undefined && !duty.people?.length;
}

/**
 * [rows], with no word for nobody yet left in them, with a blank one added
 * for each of the service's [duties] a day does not list though another day
 * has somebody on it: a sheet's table for some weekdays may have no column
 * for it, and the app would open the day with it (#275). The app takes a
 * blank one as not on that day (#263). A day with nobody on any of the
 * service's duties, a special one, is left as it is.
 */
export async function blankUnlisted(
  rows: unknown[],
  { db, cid, type, duties }: { db: Firestore; cid: string; type: string; duties: string[] },
): Promise<unknown[]> {
  const days = daysOf(rows, duties);
  const named = duties.filter((d) => [...days.values()].some((day) => day.filled.has(d)));
  const added = new Map<object, string[]>();
  await Promise.all(
    [...days].map(async ([date, day]) => {
      if (!duties.some((d) => day.filled.has(d))) return;
      const others = [...day.listed].filter((name) => !duties.includes(name));
      const missing = named.filter((d) => !day.listed.has(d) && !others.some((name) => nearlyOneDuty(name, d)));
      // Only a date makes a roster's id; the app refuses any other row.
      if (!missing.length || !isDateKey(date)) return;
      const saved = (await db.doc(`churches/${cid}/rosters/${date}_${type}`).get()).get('duties') as unknown;
      added.set(day.row, missing.filter((d) => takesBlank(saved, d)));
    }),
  );
  return rows.map((row) => {
    const roles = added.get(row as object);
    if (!roles?.length) return row;
    const { duties: read } = row as DayRead['row'];
    return { ...(row as object), duties: [...read, ...roles.map((role) => ({ role, people: [] }))] };
  });
}
