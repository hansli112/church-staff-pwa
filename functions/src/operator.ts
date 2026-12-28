import { churchClosed, churchId } from './access.js';
import { fail, id, requireOperator, text, type Caller, type Deps } from './common.js';
import { givenBy, identitiesOf, makesAdmin, parse, withIdentities, type Identity } from './identities.js';
import { TEXT_LIMITS } from './limits.js';
import { matchesSearch } from './text.js';

/**
 * The platform operator's back office: find a church, rename it, hand it
 * to a new admin, suspend or reopen it. Only
 * callers with the `operator` custom claim get in.
 */
export async function adminSearchChurches(deps: Deps, caller: Caller | null, data: unknown) {
  requireOperator(caller);
  const query = typeof (data as { query?: unknown })?.query === 'string'
    ? ((data as { query: string }).query)
    : '';
  // A scan keeps the search forgiving (part of a name, any width or
  // case); it reads every church, so only a search does it.
  const all = await deps.db.collection('churches').select('name', 'status', 'heardFrom').get();
  const hits = all.docs
    .filter((d) => d.id === query.trim() || matchesSearch((d.get('name') as string) ?? '', query))
    .slice(0, 50);
  return { churches: await Promise.all(hits.map(summary)) };
}

/** How many churches the back office lists at a time. */
export const CHURCH_PAGE = 50;

/**
 * The churches not deleted, newest first, [CHURCH_PAGE] at a time: the
 * page after church `after`, or the first. `next` is the church to ask
 * after for the page after this one, null at the last; `total`, how many
 * there are.
 */
export async function adminChurches(deps: Deps, caller: Caller | null, data: unknown) {
  requireOperator(caller);
  const after = (data as { after?: unknown })?.after;
  const listed = deps.db.collection('churches').where('status', 'in', ['active', 'suspended']);
  let query = listed.orderBy('createdAt', 'desc').limit(CHURCH_PAGE + 1);
  if (after !== undefined && after !== null) {
    const last = await deps.db.doc(`churches/${churchId(after)}`).get();
    if (!last.exists) fail('not-found', 'unknown');
    query = query.startAfter(last);
  }
  const [page, count] = await Promise.all([query.get(), listed.count().get()]);
  const shown = page.docs.slice(0, CHURCH_PAGE);
  return {
    churches: await Promise.all(shown.map(summary)),
    total: count.data().count,
    next: page.docs.length > CHURCH_PAGE ? shown[shown.length - 1].id : null,
  };
}

/** A church as the back office lists it: with how many members and its admins. */
async function summary(d: FirebaseFirestore.QueryDocumentSnapshot) {
  const members = d.ref.collection('members');
  const [count, admins] = await Promise.all([
    members.count().get(),
    members.where('role', '==', 'admin').get(),
  ]);
  return {
    id: d.id,
    name: d.get('name'),
    status: d.get('status'),
    memberCount: count.data().count,
    heardFrom: d.get('heardFrom.answer'),
    admins: admins.docs.map((a) => ({ uid: a.id, name: a.get('name'), email: a.get('email') })),
  };
}

/** Renames a church. */
export async function adminRenameChurch(deps: Deps, caller: Caller | null, data: unknown) {
  requireOperator(caller);
  const input = data as { churchId?: unknown; name?: unknown };
  const cid = churchId(input?.churchId);
  const name = text(input?.name, TEXT_LIMITS.churchName);
  const { db } = deps;
  await db.runTransaction(async (tx) => {
    const ref = db.doc(`churches/${cid}`);
    if (!(await tx.get(ref)).exists) fail('not-found', 'unknown');
    tx.update(ref, { name });
  });
  return {};
}

/**
 * Makes a member of the church its admin (other admins stay admins): with
 * 管理員, or with `identities`, what [adminRevokeAdmin] took (its 復原).
 */
export async function adminTransferAdmin(deps: Deps, caller: Caller | null, data: unknown) {
  const operator = requireOperator(caller);
  const input = data as { churchId?: unknown; uid?: unknown; identities?: unknown };
  const cid = churchId(input?.churchId);
  const uid = id(input?.uid);
  let given: Identity[] = [{ kind: 'admin' }];
  if (input?.identities !== undefined) {
    const raw = Array.isArray(input.identities) ? input.identities.slice(0, 10) : [];
    given = raw.map(parse).filter((i): i is Identity => i !== null && makesAdmin(i));
    if (given.length === 0 || given.length !== raw.length) fail('invalid-argument', 'unknown');
  }
  const ref = deps.db.doc(`churches/${cid}/members/${uid}`);
  await deps.db.runTransaction(async (tx) => {
    const member = await tx.get(ref);
    if (!member.exists) fail('not-found', 'unknown');
    // 管理員 as a 身分, beside those they hold: not role admin alone, which
    // the app's next change of their 身分 would take away.
    tx.update(ref, { ...withIdentities(member.data()!, [...given, ...identitiesOf(member.data()!)]), ...givenBy(operator.uid) });
  });
  return {};
}

/**
 * Takes away what makes a member admin: 管理員 (a whole church's 牧者 is
 * no admin since 2026-12-01).
 * Their other 身分 stay. Never the church's last admin. Returns what it
 * took, for [adminTransferAdmin] to give back.
 */
export async function adminRevokeAdmin(deps: Deps, caller: Caller | null, data: unknown) {
  requireOperator(caller);
  const input = data as { churchId?: unknown; uid?: unknown };
  const cid = churchId(input?.churchId);
  const uid = id(input?.uid);
  const members = deps.db.collection(`churches/${cid}/members`);
  const removed = await deps.db.runTransaction(async (tx) => {
    const [member, admins] = await Promise.all([tx.get(members.doc(uid)), tx.get(members.where('role', '==', 'admin'))]);
    if (!member.exists) fail('not-found', 'unknown');
    if (member.get('role') === 'admin' && !admins.docs.some((a) => a.id !== uid)) fail('failed-precondition', 'lastAdmin');
    const held = identitiesOf(member.data()!);
    tx.update(member.ref, withIdentities(member.data()!, held.filter((i) => !makesAdmin(i))));
    return held.filter(makesAdmin);
  });
  return { removed };
}

export async function adminSetStatus(deps: Deps, caller: Caller | null, data: unknown) {
  requireOperator(caller);
  const input = data as { churchId?: unknown; status?: unknown };
  const cid = churchId(input?.churchId);
  if (input?.status !== 'active' && input?.status !== 'suspended') {
    fail('invalid-argument', 'unknown');
  }
  const ref = deps.db.doc(`churches/${cid}`);
  const church = await ref.get();
  if (!church.exists) fail('failed-precondition', 'unknown');
  // A deleted church is its admin's to restore (or let go), not the operator's.
  if (church.get('status') === 'deleted') churchClosed();
  await ref.update({ status: input.status });
  return {};
}

/** The last [days] daily snapshots, newest first. */
export async function adminStats(deps: Deps, caller: Caller | null, data: unknown) {
  requireOperator(caller);
  const raw = Number((data as { days?: unknown })?.days ?? 30);
  const days = Number.isFinite(raw) ? Math.min(Math.max(Math.trunc(raw), 1), 366) : 30;
  const snap = await deps.db.collection('stats').orderBy('date', 'desc').limit(days).get();
  return { days: snap.docs.map((d) => d.data()) };
}

/** A church's members, so the operator can pick who becomes admin. */
export async function adminChurchMembers(deps: Deps, caller: Caller | null, data: unknown) {
  requireOperator(caller);
  const cid = churchId((data as { churchId?: unknown })?.churchId);
  const snap = await deps.db.collection(`churches/${cid}/members`).orderBy('name').limit(500).get();
  return {
    members: snap.docs.map((d) => ({
      uid: d.id,
      name: d.get('name') ?? '',
      email: d.get('email') ?? '',
      role: d.get('role') ?? 'staff',
    })),
  };
}
