/**
 * 同工文件: where a member (or a pending member, without an account yet)
 * is in the church's groups. `zones` are the services they are a 同工 of,
 * each with the duties they serve there and the 小組 a move named
 * (self-host kept 小組 by name); `smallGroups` the 小組 they are one of, by
 * ID (#85). The rules cannot look inside `zones`, so they read `zoneTypes`,
 * the services of `zones`: every backend write of someone's zones goes
 * through [withZones], which keeps it so, as the app's memberToJson does
 * (Member.zoneTypes). Their 身分 go through identities.ts withIdentities.
 */

import { strings } from './common.js';

export interface Zone {
  serviceType: string;
  duties: string[];
  smallGroups?: string[];
}

type Doc = Record<string, unknown>;

/** The zones of member doc [doc], as stored. */
export const zonesOf = (doc: Doc | undefined): Zone[] => (doc?.zones as Zone[] | undefined) ?? [];

/** The 小組 of member doc [doc], by ID. */
export const smallGroupsOf = (doc: Doc | undefined) => strings(doc?.smallGroups);

/** The 事工 member doc [doc] is a 同工 of, by ID (#82, again from 2026-12-06). */
export const ministryStaffOf = (doc: Doc | undefined) => strings(doc?.ministryStaff);

/** Member doc fields for [zones]: them, and `zoneTypes` to match. */
export const withZones = (zones: Zone[]) => ({ zones, zoneTypes: [...new Set(zones.map((z) => z.serviceType))] });

/**
 * A new 同工's fields, member or pending member alike: no 身分, a 同工 of
 * the services [services] serving nothing there yet, in no 小組 (or the
 * one [smallGroup]) and no 事工 (or the one [ministry]), hearing
 * everything.
 */
export const newStaffFields = (
  services: string[],
  { smallGroup, ministry }: { smallGroup?: string; ministry?: string } = {},
) => ({
  role: 'staff',
  groups: [],
  ...withZones(services.map((serviceType) => ({ serviceType, duties: [], smallGroups: [] }))),
  smallGroups: smallGroup === undefined ? [] : [smallGroup],
  ministryStaff: ministry === undefined ? [] : [ministry],
  notificationPrefs: { muted: [] },
});
