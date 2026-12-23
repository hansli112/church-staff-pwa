import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { describe, test } from 'node:test';

import { churchAccess } from '../src/access.js';
import { attendanceDue, onDutyFillers, serviceMeets } from '../src/attendance.js';

import { identitiesOf, withIdentities, type Identity } from '../src/identities.js';
import { mapMember } from '../src/importer.js';
import { mayChangeOffering } from '../src/offering.js';
import { unreadCount } from '../src/notificationList.js';
import { standing } from '../src/joinRequests.js';
import { ledAddAllowed, ledChangeAllowed } from '../src/ledDuties.js';
import { LANGUAGES, words } from '../src/languages.js';
import { meetingTimeFields } from '../src/smallGroups.js';
import { attendanceGroupOf, groupOf, powersOf, type ChurchGroup } from '../src/powers.js';
import { dutiesByUid, holders, holdersOf } from '../src/rosters.js';
import { validDutyRename, validServiceShape, validServiceTime } from '../src/serviceSettings.js';
import { askedMonths, askedToFill, joinedSpans, renamedCanSpans, sentCovers, sentIn, sentOnSend } from '../src/unavailable.js';
import { caller, db, deps, seedChurch } from './support.js';

/** The rows app/test/domain/church_rules_test.dart runs too: both sides must agree. */
const rules = JSON.parse(readFileSync(new URL('../../testdata/church_rules.json', import.meta.url), 'utf8'));

type Row = Record<string, any>;
const rows = (name: string) => rules[name] as Row[];

test("a new church starts with the default services, in its maker's language", () => {
  assert.deepEqual(Object.keys(rules.defaultServices), LANGUAGES);
  for (const language of LANGUAGES) {
    assert.deepEqual(words(language).newChurchServices, rules.defaultServices[language], language);
  }
});

describe('unavailableJoin', () => {
  for (const r of rows('unavailableJoin')) {
    test(r.why, () => assert.deepEqual(joinedSpans(r.member, r.pending), r.after));
  }
});

describe('canRename', () => {
  for (const r of rows('canRename')) {
    test(r.why, () => assert.deepEqual(renamedCanSpans(r.spans, r.service, r.from, r.to), r.after));
  }
});

describe('serviceShape', () => {
  for (const r of rows('serviceShape')) {
    test(r.why, () => assert.equal(validServiceShape(r.duties, r.events, r.manyDuties, r.color), r.ok));
  }
});

describe('serviceTime', () => {
  for (const r of rows('serviceTime')) {
    test(r.why, () => assert.equal(validServiceTime(r.weekdays, r.every, r.startsOn, r.monthWeeks), r.ok));
  }
});

describe('meetingTime', () => {
  for (const r of rows('meetingTime')) {
    test(r.why, () => assert.deepEqual(meetingTimeFields(r.time), r.smallGroup));
  }
});

describe('dutyRename', () => {
  for (const r of rows('dutyRename')) {
    test(r.why, () => assert.equal(validDutyRename(r.before, r.after, r.from, r.to), r.ok));
  }
});

describe('rosterIdentity', () => {
  // 服事交給小組: one held as one of a 小組 (groupDuty) is that duty.
  const duty = (held: string) => held.split('\u001f')[0];
  for (const r of rows('rosterIdentity')) {
    test(r.why, () => {
      const groups = new Map(((r.smallGroups as string[] | undefined) ?? []).map((id) => [id, [r.uid as string]]));
      assert.deepEqual((dutiesByUid(r.duties, groups).get(r.uid) ?? []).map(duty), r.holds);
      // The one rule every reader asks: who holds a duty by name.
      const byName = (r.duties as { role: string }[]).filter((d) => holders(d).some((h) => h.uid === r.uid)).map((d) => d.role);
      if (!r.smallGroups) assert.deepEqual(byName, r.holds);
    });
  }
});

describe('movedMembers', () => {
  for (const r of rows('movedMembers')) {
    test(r.why, () => {
      const m = mapMember('uid', { name: '李美玉', ...r.in }, null);
      assert.deepEqual(
        { role: m.role, groups: m.groups, zones: m.zones, muted: m.notificationPrefs.muted },
        r.out,
      );
    });
  }
});

describe('memberIdentities', () => {
  for (const r of rows('memberIdentities')) test(r.why, () => assert.deepEqual(identitiesOf(r.doc), r.identities));
});

describe('identityProjection', () => {
  for (const r of rows('identityProjection')) {
    test(r.why, () => {
      const out: Record<string, unknown> = withIdentities({ role: r.role }, r.identities as Identity[]);
      assert.deepEqual(Object.fromEntries(Object.keys(r.out).map((k) => [k, out[k]])), r.out);
    });
  }
});

describe('leadStaff', () => {
  // 負責人 is a 同工 of what they newly lead (2026-12-08).
  for (const r of rows('leadStaff')) {
    test(r.why, () => {
      const out: Record<string, unknown> = { zones: [], zoneTypes: [], ministryStaff: [], smallGroups: [], ...r.doc, ...withIdentities(r.doc, r.identities as Identity[]) };
      assert.deepEqual(Object.fromEntries(Object.keys(r.out).map((k) => [k, out[k]])), r.out);
    });
  }
});

describe('rosterEditing', () => {
  // The backend gates only services' rosters (photo recognition); an event's is the app's and the rules'.
  for (const r of rows('rosterEditing').filter((r) => r.roster !== 'event')) {
    test(r.why, async () => {
      await seedChurch('Rules', { u: r.role });
      await db
        .doc('churches/Rules/members/u')
        .update({ groups: r.groups, zoneTypes: r.zoneTypes, leadTypes: r.leadTypes, leadMinistries: r.leadMinistries });
      await db.doc('churches/Rules/settings/services').set({ services: [], ids: ['sunday', 'youth'] });
      const may = await churchAccess(deps, caller('u'), { churchId: 'Rules' }, { rosterEditor: r.roster }).then(
        () => true,
        () => false,
      );
      assert.equal(may, r.may);
    });
  }
});

describe('ledDuties', () => {
  const day = (duties: unknown, events: unknown) => (duties === null ? null : { type: 'sunday', dateKey: '2030-10-06', duties, events });
  for (const r of rows('ledDuties')) {
    test(r.why, () => assert.equal(ledChangeAllowed(new Set(r.roles), day(r.before, r.beforeEvents), day(r.after, r.afterEvents)), r.may));
  }
});

describe('ledDutyAdding', () => {
  const day = (duties: unknown) => (duties === null ? null : { type: 'sunday', dateKey: '2030-10-06', duties, events: [] });
  for (const r of rows('ledDutyAdding')) {
    test(r.why, () => assert.equal(ledAddAllowed(r.ministryLead, new Set(r.roles), r.template, day(r.before), day(r.after)), r.may));
  }
});

describe('askedToFill', () => {
  for (const r of rows('askedToFill')) test(r.why, () => assert.deepEqual(askedToFill(r.caller, r.service, r.members), r.asked));
});

describe('askedMonths', () => {
  for (const r of rows('askedMonths')) test(r.why, () => assert.deepEqual(askedMonths(r.ask, r.before, r.sent, r.thisMonth), r.months));
});

describe('sentOnSend', () => {
  for (const r of rows('sentOnSend')) test(r.why, () => assert.deepEqual(sentOnSend(r.asked, r.sent), r.after));
});

describe('sentCovers', () => {
  for (const r of rows('sentCovers')) test(r.why, () => assert.equal(sentCovers(r.sent, r.from, r.to), r.covers));
});

describe('sentMonthsRead', () => {
  const doc = (r: Row) => ({ get: (field: string) => (r as Record<string, unknown>)[field] ?? undefined });
  for (const r of rows('sentMonthsRead')) test(r.why, () => assert.deepEqual(sentIn(doc(r)), r.sent));
});

describe('unavailableWriting', () => {
  for (const r of rows('unavailableWriting')) test(r.why, () => assert.equal(powersOf(r.member, []).writesUnavailable(r.target), r.writes));
});

describe('groupMembership', () => {
  const group = (g: Row): ChurchGroup =>
    g.smallGroup
      ? { kind: 'small', id: g.smallGroup, service: g.service }
      : g.ministry
        ? { kind: 'ministry', id: g.ministry }
        : { kind: 'service', id: g.service };
  for (const r of rows('groupMembership')) test(r.why, () => assert.equal(powersOf(r.caller, []).mayMove(r.target, group(r.group)), r.may));
});

describe('dutyListEditing', () => {
  for (const r of rows('dutyListEditing')) {
    test(r.why, () => assert.equal(powersOf(r.caller, []).editsDutyList(r.service, r.duty), r.may));
  }
});

describe('serviceDutyEditing', () => {
  for (const r of rows('serviceDutyEditing')) {
    test(r.why, () => assert.equal(powersOf(r.caller, []).editsService(r.service, r.changes), r.may));
  }
});

describe('eventWriting', () => {
  // A string is the one group's list, '' the church's, none (#87).
  const groupsOf = (v: string | string[] | null) => (v === null ? null : Array.isArray(v) ? v : v === '' ? [] : [v]);
  for (const r of rows('eventWriting')) test(r.why, () => assert.equal(powersOf(r.member, []).mayWriteEvent(groupsOf(r.before), groupsOf(r.after)), r.may));
});

describe('smallGroupEditing', () => {
  for (const r of rows('smallGroupEditing')) test(r.why, () => assert.equal(powersOf(r.member, []).mayEditSmallGroup(r.before, r.after), r.may));
});

describe('smallGroupScheduling', () => {
  for (const r of rows('smallGroupScheduling')) {
    test(r.why, () => assert.equal(powersOf(r.member, []).schedulesSmallGroup({ kind: 'small', id: r.smallGroup, service: r.service }), r.may));
  }
});

describe('attendanceAccess', () => {
  for (const r of rows('attendanceAccess')) {
    test(r.why, () => {
      const group = attendanceGroupOf(r.group, r.smallGroupService ?? null)!;
      const powers = powersOf({ ...r.member, uid: 'u' }, []);
      const fillers = r.filler ? ['u'] : [];
      assert.equal(powers.fillsAttendance(group, fillers), r.writes, 'writes');
      assert.equal(powers.readsAttendance(group, fillers), r.reads, 'reads');
      assert.equal(powers.writesAttendance(group), r.manages ?? r.writes, 'manages');
    });
  }
});

describe('offeringAccess', () => {
  for (const r of rows('offeringAccess')) {
    test(r.why, () => {
      const powers = powersOf({ ...r.member, uid: 'u' }, []);
      const config = { finance: r.finance ? ['u'] : [], officeSees: r.officeSees === true };
      assert.equal(powers.seesOffering(config, 'sunday'), r.sees, 'sees');
      assert.equal(powers.writesOffering(config, 'sunday', r.filler ? ['u'] : []), r.writes, 'writes');
    });
  }
});

describe('offeringChange', () => {
  for (const r of rows('offeringChange')) {
    test(r.why, () => assert.equal(mayChangeOffering(r.sees, r.today, r.day, r.wasBy, r.uid), r.ok));
  }
});

describe('dutyFillers', () => {
  for (const r of rows('dutyFillers')) {
    test(r.why, () => assert.deepEqual(holdersOf(r.duties, r.roles).sort(), r.holders));
  }
});

describe('attendanceFillersOn', () => {
  for (const r of rows('attendanceFillersOn')) {
    test(r.why, () => {
      const group = attendanceGroupOf(r.group, r.smallGroupService ?? null)!;
      const powers = powersOf({ ...r.member, uid: 'u' }, []);
      // fillAttendanceByDuty takes who is on the duty that day; the rest is fillsAttendance's.
      const day = r.day ?? '2030-10-06';
      const duties = r.rosterDay === day ? r.duties : undefined;
      const fillsOn = powers.fillsAttendance(group, r.filler ? ['u'] : [])
        || onDutyFillers(group, r.fillerDuties ?? [], duties).includes('u');
      assert.equal(fillsOn, r.fillsOn, 'fillsOn');
    });
  }
});

describe('attendanceReminded', () => {
  for (const r of rows('attendanceReminded')) {
    test(r.why, () =>
      assert.equal(
        powersOf({ ...r.member, uid: 'u' }, []).remindedOfAttendance(attendanceGroupOf(r.group)!, r.filler ? ['u'] : [], r.leadOff ? ['u'] : []),
        r.reminded,
      ));
  }
});

describe('attendanceDue', () => {
  for (const r of rows('attendanceDue')) {
    test(r.why, () => assert.equal(attendanceDue(r.meets, { since: r.since, pauses: r.pauses ?? [], moves: r.moves }, r.day), r.due));
  }
});

describe('serviceMeets', () => {
  for (const r of rows('serviceMeets')) {
    test(r.why, () => assert.equal(attendanceDue(serviceMeets(r.weekdays, r.roster, r.time, r.service, r.noService === true, r.movedOut ? 'out' : r.movedIn ? 'in' : undefined), { since: r.since, pauses: [] }, r.day), r.due));
  }
});

describe('joinRequestState', () => {
  for (const r of rows('joinRequestState')) test(r.why, () => assert.equal(standing(r.daysAgo, r.rejected), r.state));
});

describe('unreadNotifications', () => {
  for (const r of rows('unreadNotifications')) test(r.why, () => assert.equal(unreadCount(r.items, r.seen), r.unread));
});
