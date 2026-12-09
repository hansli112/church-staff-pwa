import type { Storage } from 'firebase-admin/storage';
import { FieldValue, type DocumentSnapshot } from 'firebase-admin/firestore';

import { churchAccess, serviceTypes } from './access.js';
import { DAY_MS, fail, isDateKey, record, type Caller, type Deps } from './common.js';
import { LIMITS, TEXT_LIMITS, withinTextLimit } from './limits.js';
import { isCancelled, isEvent } from './eventRosters.js';
import { groupOf, type powersOf } from './powers.js';

/**
 * 備註 of a day's roster: some text and up to LIMITS.noteFiles files of any
 * kind (樂譜, 練唱音檔, 投影片…), at churches/{cid}/rosterNotes/{rosterId}, the files in
 * Storage under [notePrefix]. Whoever arranges any of that roster writes
 * it, through [saveRosterNote]; everyone in the church reads it. It goes
 * LIMITS.noteDays after the roster's last day ([forgetOldRosterNotes]).
 */

export type NoteDeps = Deps & { bucket: Pick<ReturnType<Storage['bucket']>, 'name' | 'file' | 'deleteFiles' | 'getFiles'> };

/** A file on a note, as the doc keeps it. */
export interface NoteFile {
  id: string;
  name: string;
  type: string;
  size: number;
  url: string;
}

const ROSTER_ID = /^(\d{4}-\d{2}-\d{2})_([A-Za-z0-9_-]{1,64})$/;
const EVENT_ROSTER_ID = /^ev_[A-Za-z0-9_-]{1,1024}$/;
const FILE_ID = /^[A-Za-z0-9_-]{1,64}$/;

/** A content type as Storage keeps one: any kind of file may be on a note. */
export const noteFileType = (type: unknown): type is string =>
  typeof type === 'string' && /^[\w.+-]+\/[\w.+-]+$/.test(type) && type.length <= 200;

/** Where the files of roster [rosterId]'s note are, each at its id. */
export const notePrefix = (cid: string, rosterId: string) => `churches/${cid}/rosterNotes/${rosterId}/`;

/**
 * Whether [url] is a download URL Storage gives for [path] in [bucket]:
 * no other site's address goes on a note for everyone to open.
 */
function isDownloadUrl(url: string, bucket: string, path: string) {
  let u: URL;
  try {
    u = new URL(url);
  } catch {
    return false;
  }
  // On the emulator, its port by whatever name the app reached it (localhost, a LAN address).
  const emulator = process.env.FIREBASE_STORAGE_EMULATOR_HOST;
  const host = (u.protocol === 'https:' && u.host === 'firebasestorage.googleapis.com')
    || (emulator !== undefined && u.protocol === 'http:' && u.port === emulator.split(':').pop());
  return host && u.username === '' && u.pathname === `/v0/b/${bucket}/o/${encodeURIComponent(path)}`;
}

/** The day before today anywhere: a day before it is gone for every church. */
const yesterdayUtc = (now: Date) => new Date(now.getTime() - DAY_MS).toISOString().slice(0, 10);

function filesOf(value: unknown): NoteFile[] {
  return Array.isArray(value) ? (value as NoteFile[]) : [];
}

/** An event's roster as [noteLastDay] reads it, not one cancelled. */
export interface EventDay {
  group: unknown;
  endDateKey: string;
}

/** [roster] as [noteLastDay] reads it: null unless it is an event's roster, and not cancelled. */
export const eventDayOf = (roster: DocumentSnapshot): EventDay | null =>
  isEvent(roster) && !isCancelled(roster) ? { group: roster.get('group'), endDateKey: roster.get('endDateKey') as string } : null;

/**
 * What a call of [saveRosterNote] asks, as far as the call itself says
 * (testdata/callables.json, saveRosterNote): the roster, its `text` and the
 * files `asked` for, and for a day of a service that `service`; refused
 * unless it is well formed. Before who asks is looked at: a bad call is
 * refused as one, whoever makes it.
 */
export function rosterNoteOf(input: Record<string, unknown>) {
  if (Object.keys(input).some((k) => !['churchId', 'rosterId', 'text', 'files'].includes(k))) fail('invalid-argument', 'unknown');
  const { rosterId, text } = input;
  if (typeof rosterId !== 'string') fail('invalid-argument', 'unknown');
  const m = ROSTER_ID.exec(rosterId);
  if (m ? !isDateKey(m[1]) : !EVENT_ROSTER_ID.test(rosterId)) fail('invalid-argument', 'unknown');
  if (typeof text !== 'string' || !withinTextLimit(text, TEXT_LIMITS.rosterNote)) fail('invalid-argument', 'unknown');
  if (!Array.isArray(input.files) || input.files.length > LIMITS.noteFiles) fail('invalid-argument', 'unknown');
  const files = input.files.map((f) => record(f));
  const ids = files.map((f) => f.id);
  if (ids.some((id) => typeof id !== 'string' || !FILE_ID.test(id)) || new Set(ids).size !== ids.length) {
    fail('invalid-argument', 'unknown');
  }
  for (const f of files) {
    if (typeof f.name !== 'string' || f.name.trim() === '' || f.name.length > LIMITS.noteFileName
        || typeof f.url !== 'string' || f.url.length > LIMITS.noteFileUrl) fail('invalid-argument', 'unknown');
  }
  return { rosterId, text, files, service: m ? { type: m[2], dateKey: m[1] } : null };
}

/**
 * The last day of the roster [note] writes on, for whoever has [powers]:
 * refused unless they arrange it (a day of a service: its roster editors,
 * for a service in [serviceIds], every one the church has had, and its
 * duties' 負責人; an event's, [event] null when it is not one or is
 * cancelled ([eventDayOf]): roster editors and its group's 負責人) and
 * unless that day is not gone, a day before yesterday in UTC being read,
 * not changed.
 */
export function noteLastDay(
  powers: Pick<ReturnType<typeof powersOf>, 'editsRosters' | 'ledDuties' | 'inGroup' | 'leads'>,
  note: { service: { type: string; dateKey: string } | null },
  serviceIds: string[],
  event: EventDay | null,
  now: Date,
) {
  let lastDay: string;
  if (note.service) {
    const { type } = note.service;
    if (!((serviceIds.includes(type) && powers.editsRosters(type)) || powers.ledDuties(type).size > 0)) fail('permission-denied', 'permissionDenied');
    lastDay = note.service.dateKey;
  } else {
    // An event's roster: whoever arranges all of it (Member.arrangesEvent).
    if (!event) fail('permission-denied', 'permissionDenied');
    const g = groupOf(event.group);
    if (!(powers.inGroup('roster-editors') || (g !== null && powers.leads(g)))) fail('permission-denied', 'permissionDenied');
    lastDay = event.endDateKey;
  }
  if (lastDay < yesterdayUtc(now)) fail('failed-precondition', 'unknown');
  return lastDay;
}

/**
 * Keeps `data.text` and `data.files` as the 備註 of roster `data.rosterId`,
 * or deletes it when both are empty. A file already there is kept as it
 * was; a new one must have been uploaded under [notePrefix] (by its id),
 * and its size and type are read from Storage. `url` is its download URL.
 */
export async function saveRosterNote(deps: NoteDeps, caller: Caller | null, data: unknown) {
  const { rosterId, text, files: asked, service } = rosterNoteOf(record(data));
  // Who arranges it is [noteLastDay]'s to say, once.
  const access = await churchAccess(deps, caller, data, 'member');
  const { cid } = access;
  const ids = service ? await serviceTypes(deps, cid) : [];
  const event = service ? null : eventDayOf(await deps.db.doc(`churches/${cid}/rosters/${rosterId}`).get());
  const lastDay = noteLastDay(access.powers, { service }, ids, event, deps.now());

  const ref = deps.db.doc(`churches/${cid}/rosterNotes/${rosterId}`);
  const before = filesOf((await ref.get()).get('files'));
  const prefix = notePrefix(cid, rosterId);
  const files: NoteFile[] = [];
  for (const f of asked) {
    const kept = before.find((b) => b.id === f.id);
    if (kept) {
      files.push({ ...kept, name: f.name as string });
      continue;
    }
    const path = prefix + (f.id as string);
    // The URL Storage gave the uploader, for this very file.
    if (!isDownloadUrl(f.url as string, deps.bucket.name, path)) fail('invalid-argument', 'unknown');
    const [exists] = await deps.bucket.file(path).exists();
    if (!exists) fail('invalid-argument', 'unknown');
    const [meta] = await deps.bucket.file(path).getMetadata();
    const size = Number(meta.size);
    if (!noteFileType(meta.contentType) || !(size <= LIMITS.noteFileBytes)) fail('invalid-argument', 'unknown');
    files.push({ id: f.id as string, name: f.name as string, type: meta.contentType as string, size, url: f.url as string });
  }

  if (text.trim() === '' && files.length === 0) {
    await ref.delete();
    return;
  }
  await ref.set({ text, files, dateKey: lastDay, by: access.caller.uid, updatedAt: FieldValue.serverTimestamp() });
}

/**
 * After note [rosterId] changed from [before] to [after] (null: deleted):
 * deletes the files it no longer has.
 */
export async function onRosterNoteWritten(
  deps: Pick<NoteDeps, 'bucket'>,
  cid: string,
  rosterId: string,
  before: Record<string, unknown> | null,
  after: Record<string, unknown> | null,
) {
  const prefix = notePrefix(cid, rosterId);
  if (after === null) {
    await deps.bucket.deleteFiles({ prefix });
    return;
  }
  const kept = new Set(filesOf(after.files).map((f) => f.id));
  await Promise.all(
    filesOf(before?.files)
      .filter((f) => !kept.has(f.id))
      .map((f) => deps.bucket.file(prefix + f.id).delete({ ignoreNotFound: true })),
  );
}

/**
 * Daily: deletes the notes whose roster's last day is LIMITS.noteDays
 * gone, and files uploaded over a day ago that no note has (picked, then
 * not kept). Returns how many notes.
 */
export async function forgetOldRosterNotes(deps: NoteDeps) {
  const now = deps.now().getTime();
  // A day early for nobody: the cut is in UTC, a day after the last day anywhere.
  const cut = new Date(now - (LIMITS.noteDays + 1) * DAY_MS).toISOString().slice(0, 10);
  const due = await deps.db.collectionGroup('rosterNotes').where('dateKey', '<', cut).get();
  const old: typeof due.docs = [];
  const writer = deps.db.bulkWriter();
  for (const d of due.docs) {
    // An event moved later since: its note keeps until its new last day.
    if (d.id.startsWith('ev_')) {
      const roster = await deps.db.doc(`churches/${d.ref.parent.parent!.id}/rosters/${d.id}`).get();
      const lastDay = roster.get('endDateKey');
      if (isEvent(roster) && typeof lastDay === 'string' && lastDay >= cut) {
        void writer.update(d.ref, { dateKey: lastDay });
        continue;
      }
    }
    old.push(d);
    void writer.delete(d.ref);
  }
  await writer.close();
  await Promise.all(
    old.map((d) => deps.bucket.deleteFiles({ prefix: notePrefix(d.ref.parent.parent!.id, d.id) })),
  );

  const [uploaded] = await deps.bucket.getFiles({ matchGlob: 'churches/*/rosterNotes/**' });
  const notes = new Map<string, Set<string> | null>();
  for (const file of uploaded) {
    const [, cid, , rosterId, id] = file.name.split('/');
    if (!cid || !rosterId || !id) continue;
    const made = Date.parse(String(file.metadata.timeCreated ?? ''));
    if (!(now - made > DAY_MS)) continue;
    const key = `${cid}/${rosterId}`;
    if (!notes.has(key)) {
      const note = await deps.db.doc(`churches/${cid}/rosterNotes/${rosterId}`).get();
      notes.set(key, note.exists ? new Set(filesOf(note.get('files')).map((f) => f.id)) : null);
    }
    if (!notes.get(key)?.has(id)) await file.delete({ ignoreNotFound: true });
  }
  return old.length;
}
