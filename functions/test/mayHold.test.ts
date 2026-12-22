import assert from 'node:assert/strict';
import { test } from 'node:test';

import { PASTORS } from '../src/identities.js';
import {
  mayBeRemindedOfAttendance,
  mayEditAnyRoster,
  mayLead,
  mayLeadDuties,
  powersOf,
  type AttendanceGroup,
  type ChurchGroup,
  type MemberFields,
  type MemberQuery,
} from '../src/powers.js';

/** What Firestore does with [q] on one member's fields. */
function matches(m: Record<string, unknown>, q: MemberQuery) {
  const v = m[q.field];
  if (q.op === '==') return v === q.value;
  const has = Array.isArray(v) ? (v as string[]) : [];
  return q.op === 'array-contains' ? has.includes(q.value as string) : (q.value as string[]).some((x) => has.includes(x));
}
const found = (m: MemberFields, qs: MemberQuery[]) => qs.some((q) => matches(m as Record<string, unknown>, q));

// Every way to hold a power, and some who hold none.
const members: Record<string, MemberFields> = {
  admin: { role: 'admin' },
  staffer: { role: 'staff' },
  editor: { role: 'staff', groups: ['roster-editors'] },
  calendar: { role: 'staff', groups: ['calendar-editors'] },
  pastor: { role: 'staff', groups: [PASTORS] },
  leadsSunday: { role: 'staff', leadTypes: ['sunday'], identities: [{ kind: 'lead', service: 'sunday' }] },
  leadsYouth: { role: 'staff', leadTypes: ['youth'], identities: [{ kind: 'lead', service: 'youth' }] },
  leadsMusic: { role: 'staff', leadMinistries: ['music'] },
  leadsCell: { role: 'staff', leadSmallGroups: ['cell'], identities: [{ kind: 'lead', smallGroup: 'cell' }] },
  leadsPlayer: { role: 'staff', leadDuties: ['sunday/司琴'] },
  leadsOtherDuty: { role: 'staff', leadDuties: ['youth/司琴', 'sunday/招待'] },
};

const groups: ChurchGroup[] = [
  { kind: 'service', id: 'sunday' },
  { kind: 'ministry', id: 'music' },
  { kind: 'small', id: 'cell', service: null },
];

test('mayEditAnyRoster finds everyone who edits the rosters of any service', () => {
  for (const [name, m] of Object.entries(members)) {
    if (powersOf(m, []).inGroup('roster-editors')) assert.ok(found(m, mayEditAnyRoster()), name);
  }
  assert.ok(!found(members.staffer, mayEditAnyRoster()));
});

test('mayLead finds everyone who leads the group, and the church-wide 牧者 for a service', () => {
  for (const g of groups) {
    for (const [name, m] of Object.entries(members)) {
      if (powersOf(m, []).leads(g)) assert.ok(found(m, mayLead(g)), `${name} leads ${g.kind}:${g.id}`);
    }
  }
  assert.ok(found(members.pastor, mayLead({ kind: 'service', id: 'made-later' })));
  assert.ok(!found(members.pastor, mayLead({ kind: 'ministry', id: 'music' })));
});

test("mayLeadDuties finds a duty's 負責人 of the duties asked for, in batches of 30", () => {
  for (const [name, m] of Object.entries(members)) {
    if (powersOf(m, []).ledDuties('sunday').has('司琴')) assert.ok(found(m, mayLeadDuties('sunday', ['司琴'])), name);
  }
  assert.ok(found(members.leadsPlayer, mayLeadDuties('sunday', ['司琴'])));
  assert.ok(!found(members.leadsOtherDuty, mayLeadDuties('sunday', ['司琴'])));
  const many = Array.from({ length: 61 }, (_, i) => `d${i}`);
  assert.equal(mayLeadDuties('sunday', [...many, ...many]).length, 3);
  assert.deepEqual(mayLeadDuties('sunday', []), []);
});

test('mayBeRemindedOfAttendance finds everyone the group reminds by what they lead', () => {
  const asked: AttendanceGroup[] = [
    { kind: 'service', id: 'sunday' },
    { kind: 'small', id: 'cell', service: null },
    { kind: 'gathering', id: 'prayer' },
  ];
  for (const g of asked) {
    for (const [name, m] of Object.entries(members)) {
      if (powersOf(m, []).remindedOfAttendance(g)) assert.ok(found(m, mayBeRemindedOfAttendance(g)), `${name} for ${g.kind}`);
    }
  }
  assert.deepEqual(mayBeRemindedOfAttendance({ kind: 'gathering', id: 'prayer' }), []);
  // A whole church's 牧者 is not reminded.
  assert.ok(!found(members.pastor, mayBeRemindedOfAttendance({ kind: 'service', id: 'sunday' })));
});
