import type { DocumentSnapshot } from 'firebase-admin/firestore';

import { recordAction } from './activity.js';
import { accessIn, churchAccess } from './access.js';
import { fail, record, serverTime, text, type Caller, type Deps } from './common.js';
import { TEXT_LIMITS } from './limits.js';
import type { ChurchGroup, Powers } from './powers.js';
import { ministryStaffOf, newStaffFields, smallGroupsOf, withZones, zonesOf } from './staff.js';
import { nameKey } from './text.js';

/**
 * 加為同工 and 移出 on a group's page (#82): a service's, a 事工's or a
 * 小組's (#85) 負責人 (or an admin) adds someone already in the church as one of its
 * 同工, or takes them out: a member, or one without an account yet
 * (pendingMembers, which a move made or an admin added by name). Nothing
 * else on them changes: who leads what is set only by an admin, on the
 * member's page. A 事工 has 同工 of its own again (2026-12-06), as a 小組
 * does; a service's duties' lists ([setDuty]) stay.
 *
 * A service's 同工 are `zones` (with the duties they serve and their 小組
 * there, and `zoneTypes`); a 小組's `smallGroups`, which the 負責人 of its
 * service also manage; a 事工's `ministryStaff`. The rules cannot let a lead write one entry of
 * another member's zones list, so this is done here.
 *
 * Each callable reads in a transaction and writes what its decision
 * ([groupMemberWrite], [dutyWrite], [namedStaff]) says: pure, and held to
 * testdata/callables.json with the app's memory backend.
 */

type Doc = Record<string, unknown>;

/** Who a change is to, as read: their member doc, else their pending member's ([pending]). */
export interface Them {
  doc: Doc;
  pending: boolean;
}

/** Them as read in [member] and [pending]: the member if there is one. */
const themIn = (member: DocumentSnapshot, pending: DocumentSnapshot): Them | null =>
  member.exists ? { doc: member.data()!, pending: false } : pending.exists ? { doc: pending.data()!, pending: true } : null;

export async function setGroupMember(deps: Deps, caller: Caller | null, data: unknown) {
  const access = await churchAccess(deps, caller, data, 'member');
  const { cid } = access;
  const input = record(data);
  if (Object.keys(input).some((k) => !['churchId', 'uid', 'service', 'smallGroup', 'ministry', 'member', 'duties', 'smallGroups'].includes(k))) {
    fail('invalid-argument', 'unknown');
  }
  const { uid, service, smallGroup, ministry, member: on } = input;
  if (typeof uid !== 'string' || !/^[A-Za-z0-9_-]{1,128}$/.test(uid) || typeof on !== 'boolean'
      || [service, smallGroup, ministry].filter((g) => typeof g === 'string').length !== 1
      || [smallGroup, ministry].some((g) => typeof g === 'string' && !/^[A-Za-z0-9_-]{1,64}$/.test(g))) fail('invalid-argument', 'unknown');
  const list = (v: unknown) => {
    if (v === undefined) return [];
    if (!Array.isArray(v) || v.some((d) => typeof d !== 'string') || v.length > 50) fail('invalid-argument', 'unknown');
    return [...new Set(v as string[])];
  };
  const duties = list(input.duties);
  const smallGroups = list(input.smallGroups);

  await deps.db.runTransaction(async (tx) => {
    const { powers, docs: [member, pending, services, small, ministries] } = await accessIn(
      tx,
      deps,
      access,
      deps.db.doc(`churches/${cid}/members/${uid}`),
      deps.db.doc(`churches/${cid}/pendingMembers/${uid}`),
      deps.db.doc(`churches/${cid}/settings/services`),
      deps.db.doc(`churches/${cid}/smallGroups/${typeof smallGroup === 'string' ? smallGroup : '-'}`),
      deps.db.doc(`churches/${cid}/settings/ministries`),
    );
    const update = groupMemberWrite(
      powers,
      { them: themIn(member, pending), services: services.data(), small: small.data(), ministries: ministries.data() },
      typeof service === 'string'
        ? { service, member: on, duties, smallGroups }
        : typeof ministry === 'string'
          ? { ministry, member: on, duties, smallGroups }
          : { smallGroup: smallGroup as string, member: on, duties, smallGroups },
    );
    tx.update(member.exists ? member.ref : pending.ref, update);
  });
  // 加入小組 is recorded on the one who added, once however many they add.
  if (on && typeof smallGroup === 'string') await recordAction(deps, access.caller.uid, cid, 'joinGroup');
}

/** What setGroupMember is asked: a service (with what one new to it serves), a 事工 or a 小組, and in or out. */
export interface GroupMemberAsk {
  service?: string;
  smallGroup?: string;
  ministry?: string;
  member: boolean;
  duties: string[];
  smallGroups: string[];
}

/**
 * What setGroupMember writes on [them] (null: no one), as [powers] asked
 * [ask], the church's settings/services being [services] and the 小組
 * asked about [small] (undefined: none, or closed) and the church's
 * settings/ministries [ministries]: the fields to update,
 * or the reason refused (thrown). The group is looked at first, then whom.
 */
export function groupMemberWrite(
  powers: Powers,
  {
    them,
    services,
    small,
    ministries,
  }: { them: Them | null; services: Doc | undefined; small: Doc | undefined; ministries?: Doc | undefined },
  ask: GroupMemberAsk,
): Doc {
  // The group as it is now: a closed 小組 takes no one, nor a 事工 deleted.
  const group: ChurchGroup = ask.service !== undefined
    ? { kind: 'service', id: ask.service }
    : ask.ministry !== undefined
      ? { kind: 'ministry', id: ask.ministry }
      : { kind: 'small', id: ask.smallGroup!, service: small ? (small.service as string) : null };
  const known = group.kind === 'small' ? small : group.kind === 'ministry' ? ministryIn(ministries, group.id) : serviceIn(services, group.id);
  if (!known) fail('permission-denied', 'permissionDenied');
  if (!them) fail('not-found', 'notFound');
  if (!powers.mayMove(them.doc, group)) fail('permission-denied', 'permissionDenied');
  if (group.kind === 'ministry') {
    const current = ministryStaffOf(them.doc);
    return { ministryStaff: ask.member ? [...new Set([...current, group.id])] : current.filter((g) => g !== group.id) };
  }
  const zones = zonesOf(them.doc);
  if (group.kind === 'small') {
    const current = smallGroupsOf(them.doc);
    const smallGroups = ask.member ? [...new Set([...current, group.id])] : current.filter((g) => g !== group.id);
    if (ask.member || !them.pending) return { smallGroups };
    // One without an account may be in it by the name their move kept.
    const name = (small!.name as string).trim();
    return {
      smallGroups,
      ...withZones(zones.map((z) => z.serviceType === group.service
        ? { ...z, smallGroups: (z.smallGroups ?? []).filter((g) => g.trim() !== name) }
        : z)),
    };
  }
  const serves = (known as { duties?: string[] }).duties ?? [];
  if (ask.duties.some((d) => !serves.includes(d))) fail('invalid-argument', 'unknown');
  const was = zones.find((z) => z.serviceType === group.id);
  const others = zones.filter((z) => z.serviceType !== group.id);
  return withZones(ask.member ? [...others, was ?? { serviceType: group.id, duties: ask.duties, smallGroups: ask.smallGroups }] : others);
}

/**
 * Puts member `uid` (or one without an account yet) on the list of `duty`
 * in `service` (`on`), or takes them off it (#94): from a duty's page, a
 * 事工's, the member's, or while arranging (加到名單). Put on it, they
 * become one of the service's 同工 if they were not; taken off, they stay
 * one. Only a duty the service has is put on; any is taken off (one
 * renamed or removed since). Who may: Powers.editsDutyList.
 */
export async function setDuty(deps: Deps, caller: Caller | null, data: unknown) {
  const access = await churchAccess(deps, caller, data, 'member');
  const { cid } = access;
  const input = record(data);
  if (Object.keys(input).some((k) => !['churchId', 'uid', 'service', 'duty', 'on'].includes(k))) fail('invalid-argument', 'unknown');
  const { uid, service, duty, on } = input;
  if (typeof uid !== 'string' || !/^[A-Za-z0-9_-]{1,128}$/.test(uid) || typeof on !== 'boolean'
      || typeof service !== 'string' || !/^[A-Za-z0-9_-]{1,64}$/.test(service)
      || typeof duty !== 'string' || duty.length === 0 || duty.length > 100) fail('invalid-argument', 'unknown');

  await deps.db.runTransaction(async (tx) => {
    const { powers, docs: [member, pending, services] } = await accessIn(
      tx,
      deps,
      access,
      deps.db.doc(`churches/${cid}/members/${uid}`),
      deps.db.doc(`churches/${cid}/pendingMembers/${uid}`),
      deps.db.doc(`churches/${cid}/settings/services`),
    );
    const update = dutyWrite(powers, { them: themIn(member, pending), services: services.data() }, { service, duty, on });
    if (update) tx.update(member.exists ? member.ref : pending.ref, update);
  });
}

/**
 * What setDuty writes on [them] (null: no one), as [powers] asked: the
 * fields to update, null when nothing changes, or the reason refused
 * (thrown). Who may is asked before whom.
 */
export function dutyWrite(
  powers: Powers,
  { them, services }: { them: Them | null; services: Doc | undefined },
  { service, duty, on }: { service: string; duty: string; on: boolean },
): Doc | null {
  const known = serviceIn(services, service);
  if (!known || !powers.editsDutyList(service, duty)) fail('permission-denied', 'permissionDenied');
  if (!them) fail('not-found', 'notFound');
  if (on && !(known.duties ?? []).includes(duty)) fail('invalid-argument', 'unknown');
  const zones = zonesOf(them.doc);
  const was = zones.find((z) => z.serviceType === service);
  if (on ? was?.duties.includes(duty) : !was?.duties.includes(duty)) return null;
  return withZones(was
    ? zones.map((z) => z === was ? { ...z, duties: on ? [...z.duties, duty] : z.duties.filter((d) => d !== duty) } : z)
    : [...zones, { serviceType: service, duties: [duty], smallGroups: [] }]);
}

/**
 * 加入同工 by name (2026-11-12): someone who does not use the app, made one
 * of a service's, 事工's or 小組's (2026-12-06) 同工 without an account (pendingMembers, no email), by
 * whoever may add a plain 同工 to it. They are arranged like anyone, hear
 * nothing, and are claimed by name if they join later (claim.ts). Not
 * under a name someone in the church already has. Returns their ID.
 */
export async function addByName(deps: Deps, caller: Caller | null, data: unknown) {
  const access = await churchAccess(deps, caller, data, 'member');
  const { cid } = access;
  const input = record(data);
  if (Object.keys(input).some((k) => !['churchId', 'name', 'service', 'smallGroup', 'ministry'].includes(k))) fail('invalid-argument', 'unknown');
  text(input.name, TEXT_LIMITS.profileName);
  const { service, smallGroup, ministry } = input;
  const given = [service, smallGroup, ministry].filter((g) => g !== undefined);
  if (given.length !== 1 || typeof given[0] !== 'string' || !/^[A-Za-z0-9_-]{1,64}$/.test(given[0])) fail('invalid-argument', 'unknown');
  const root = deps.db.doc(`churches/${cid}`);
  const at = root.collection('pendingMembers').doc();
  await deps.db.runTransaction(async (tx) => {
    const { powers, docs: [services, ministries, small] } = await accessIn(
      tx,
      deps,
      access,
      root.collection('settings').doc('services'),
      root.collection('settings').doc('ministries'),
      root.collection('smallGroups').doc(typeof smallGroup === 'string' ? smallGroup : '-'),
    );
    const [members, pending] = await Promise.all([tx.get(root.collection('members')), tx.get(root.collection('pendingMembers'))]);
    const names = [...members.docs, ...pending.docs].map((d) => String(d.get('name') ?? ''));
    tx.create(at, {
      ...namedStaff(
        powers,
        { services: services.data(), ministries: ministries.data(), small: small.data(), names },
        { name: input.name, service, smallGroup, ministry } as NamedAsk,
      ),
      addedBy: access.caller.uid,
      addedAt: serverTime(),
    });
  });
  return { id: at.id };
}

/** What addByName was asked: [name], to one of a service, a 小組 or a 事工. */
export interface NamedAsk {
  name: unknown;
  service?: string;
  smallGroup?: string;
  ministry?: string;
}

/**
 * The pending member addByName makes, as [powers] asked [name] added to
 * a service, a 事工 or a 小組 (undefined: none, or closed), [names]
 * being those in the church already; or the reason refused (thrown). The
 * name is looked at first, then who may, then whether the name is
 * someone's. A service's, they are a 同工 of it; a 小組's or a 事工's, of
 * that only.
 */
export function namedStaff(
  powers: Powers,
  {
    services,
    ministries,
    small,
    names,
  }: { services: Doc | undefined; ministries?: Doc | undefined; small?: Doc | undefined; names: string[] },
  { name: raw, service, smallGroup, ministry }: NamedAsk,
): Doc {
  const name = text(raw, TEXT_LIMITS.profileName);
  const group: ChurchGroup = service !== undefined
    ? { kind: 'service', id: service }
    : ministry !== undefined
      ? { kind: 'ministry', id: ministry }
      : { kind: 'small', id: smallGroup!, service: small ? (small.service as string) : null };
  const known = group.kind === 'small' ? small : group.kind === 'ministry' ? ministryIn(ministries, group.id) : serviceIn(services, group.id);
  if (!known || !powers.mayMove({ role: 'staff' }, group)) fail('permission-denied', 'permissionDenied');
  const key = nameKey(name);
  if (names.some((n) => nameKey(n) === key)) fail('already-exists', 'duplicateName');
  return {
    name,
    email: null,
    emailHash: null,
    ...newStaffFields(
      group.kind === 'service' ? [group.id] : [],
      group.kind === 'small' ? { smallGroup: group.id } : group.kind === 'ministry' ? { ministry: group.id } : {},
    ),
    rosterIds: [],
  };
}

/** Ministry [id] in settings/ministries [ministries], if the church has it. */
const ministryIn = (ministries: Doc | undefined, id: string) =>
  (ministries?.ministries as { id: string }[] | undefined)?.find((m) => m.id === id);

/** Service [id] in settings/services [services], if the church has it. */
const serviceIn = (services: Doc | undefined, id: string) =>
  (services?.services as { id: string; duties?: string[] }[] | undefined)?.find((s) => s.id === id);
