import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { describe, test } from 'node:test';

import type { DocumentSnapshot } from 'firebase-admin/firestore';

import { askWrite, candidateOf } from '../src/claimAsks.js';
import { claimWrite, mergeWrite, type TakeWrite } from '../src/claim.js';
import { fail, text } from '../src/common.js';
import { familyAdd, familyAnswer, familyRemove, heardBy, household, householdRemove, type Household } from '../src/family.js';
import { joinerName, keptZoneTypes, newStaff } from '../src/invites.js';
import { joinAnswer } from '../src/joinRequests.js';
import { TEXT_LIMITS } from '../src/limits.js';
import { renameWrite } from '../src/renames.js';
import { parseServiceEdit, serviceEditCurrent, serviceEditPermitted } from '../src/serviceSettings.js';
import { webhookKept, webhookSet } from '../src/webhook.js';
import { askerName, answerOf, coverFields, noneOpen, swapFields, takenBy, undoOf, withdrawOf } from '../src/swaps.js';
import { eventDayOf, noteLastDay, rosterNoteOf } from '../src/rosterNotes.js';
import { Timestamp, type DocumentSnapshot as Snap } from 'firebase-admin/firestore';
import { askWrites, sendWrite, sentIn, unavailableSave } from '../src/unavailable.js';
import { dutyWrite, groupMemberWrite, namedStaff } from '../src/groupMembers.js';
import { emailKey } from '../src/pendingMembers.js';
import { powersOf } from '../src/powers.js';
import { ledSmallGroup, smallGroupsByName, smallGroupWrite } from '../src/smallGroups.js';

/** The rows app/test/data/callables_test.dart runs too: both sides must decide alike. */
const table = JSON.parse(readFileSync(new URL('../../testdata/callables.json', import.meta.url), 'utf8'));

type Doc = Record<string, any>;
const rows = (name: string) => table[name] as Doc[];

const services = { services: table.services, ids: table.services.map((s: Doc) => s.id) };
const ministries = { ministries: table.ministries };
const smallGroups = Object.entries(table.smallGroups as Record<string, Doc>);
const small = (id: string | undefined) => (id === undefined ? undefined : (table.smallGroups as Record<string, Doc>)[id]);
const byName = smallGroupsByName(
  smallGroups.map(([id, data]) => ({ id, get: (k: string) => data[k] }) as unknown as DocumentSnapshot),
);

/** Them, as the callable reads them: their member doc, else their pending member. */
const them = (r: Doc) => (r.member ? { doc: r.member, pending: false } : r.pending ? { doc: r.pending, pending: true } : null);

/** A pending member as stored: the hash of its email, not the email. */
const stored = (p: Doc | undefined) => {
  if (!p) return null;
  const { email, ...rest } = p;
  return { ...rest, email: email ?? null, emailHash: email ? emailKey(email) : null };
};

/** [doc] with [update] written on it, a dotted field into its map. */
function written(doc: Doc, update: Doc) {
  const out: Doc = structuredClone(doc);
  for (const [k, v] of Object.entries(update)) {
    const [head, ...rest] = k.split('.');
    if (rest.length) out[head] = { ...(out[head] ?? {}), [rest.join('.')]: v };
    else out[k] = v;
  }
  return out;
}

const sets = new Set(['smallGroups', 'ministryStaff', 'muted']);

/** Those fields of [doc] that [after] says. */
function fields(doc: Doc, after: Doc) {
  const out: Doc = {};
  for (const k of Object.keys(after)) {
    const v = k === 'muted' ? (doc.notificationPrefs?.muted ?? []) : doc[k];
    out[k] = sets.has(k) ? [...(v ?? [])].sort() : v;
  }
  return out;
}

const expected = (after: Doc) =>
  Object.fromEntries(Object.entries(after).map(([k, v]) => [k, sets.has(k) ? [...(v as string[])].sort() : v]));

/** Runs [decide] for row [r]: refused for the reason it says, or [after] written. */
function check(r: Doc, decide: () => Doc) {
  if (r.refused) {
    assert.throws(decide, (e: { details?: { reason?: string } }) => e.details?.reason === r.refused);
    return;
  }
  assert.deepEqual(fields(decide(), r.after), expected(r.after));
}

describe('setGroupMember', () => {
  for (const r of rows('setGroupMember')) {
    test(r.why, () =>
      check(r, () => {
        const t = them(r);
        const update = groupMemberWrite(
          powersOf(r.caller, []),
          { them: t, services, small: small(r.request.smallGroup), ministries },
          { duties: [], smallGroups: [], ...r.request },
        );
        return written(t!.doc, update);
      }),
    );
  }
});

describe('setDuty', () => {
  for (const r of rows('setDuty')) {
    test(r.why, () =>
      check(r, () => {
        const t = them(r);
        const update = dutyWrite(powersOf(r.caller, []), { them: t, services }, r.request);
        return written(t!.doc, update ?? {});
      }),
    );
  }
});

describe('addByName', () => {
  for (const r of rows('addByName')) {
    test(r.why, () =>
      check(r, () =>
        namedStaff(
          powersOf(r.caller, []),
          { services, ministries, small: small(r.request.smallGroup), names: [...(r.names?.members ?? []), ...(r.names?.pending ?? [])] },
          r.request,
        ),
      ),
    );
  }
});

const applied = (member: Doc | null, w: TakeWrite | null) =>
  w === null ? member! : 'create' in w ? w.create : written(member!, w.update);

describe('claimPending', () => {
  for (const r of rows('claimPending')) {
    test(r.why, () =>
      check(r, () => {
        const keys = r.verified === false ? [] : [emailKey(r.email)];
        const member = r.member ?? null;
        return applied(member, claimWrite(member, stored(r.pending), keys, byName, { uid: 'me', email: r.email }));
      }),
    );
  }
});

describe('mergePending', () => {
  for (const r of rows('mergePending')) {
    test(r.why, () =>
      check(r, () => {
        const member = r.member ?? null;
        return written(member ?? {}, mergeWrite(r.caller, member, stored(r.pending), byName));
      }),
    );
  }
});

/** Refused as row [r] says (its `detail` too, when it names one), else [decide]'s answer checked by [then]. */
function decided<T>(r: Doc, decide: () => T, then: (t: T) => void) {
  if (r.refused) {
    assert.throws(decide, (e: { details?: { reason?: string; detail?: unknown } }) =>
      e.details?.reason === r.refused && (r.detail === undefined || e.details?.detail === r.detail));
    return;
  }
  then(decide());
}

const names = (r: Doc) => [...(r.names?.members ?? []), ...(r.names?.pending ?? [])];

describe('renamePending', () => {
  for (const r of rows('renamePending')) {
    test(r.why, () => check(r, () => renameWrite(powersOf(r.caller, []), { target: r.pending ?? null, names: names(r) }, r.request.name)));
  }
});

describe('renameMember', () => {
  for (const r of rows('renameMember')) {
    test(r.why, () => check(r, () => renameWrite(powersOf(r.caller, []), { target: r.member ?? null, names: names(r) }, r.request.name)));
  }
});

describe('claimCandidates', () => {
  const groupName = new Map(smallGroups.map(([id, g]) => [id, String(g.name ?? '')]));
  for (const r of rows('claimCandidates')) {
    test(r.why, () => {
      const out = Object.entries(r.pendingMembers as Record<string, Doc>).flatMap(([pendingId, p]) => {
        const c = candidateOf(p, groupName);
        return c ? [{ pendingId, ...c }] : [];
      });
      assert.deepEqual(out, r.candidates);
    });
  }
});

describe('askClaim', () => {
  for (const r of rows('askClaim')) {
    test(r.why, () =>
      decided(r, () => askWrite({ uid: 'me', doc: r.caller }, r.request.pendingId, r.pending ?? null), (ask) =>
        assert.deepEqual(ask, r.after.ask)));
  }
});

describe('redeemInvite', () => {
  for (const r of rows('redeemInvite')) {
    test(r.why, () => {
      const zoneTypes = keptZoneTypes(r.invite.zoneTypes, services.ids);
      const doc = newStaff('me', joinerName(r.profileName, r.accountName), 'me@example.com', zoneTypes);
      assert.deepEqual(fields(doc, r.after), expected(r.after));
    });
  }
});

describe('answerJoinRequest', () => {
  for (const r of rows('answerJoinRequest')) {
    test(r.why, () =>
      decided(r, () => {
        if (r.caller.role !== 'admin') fail('permission-denied', 'permissionDenied');
        const state = r.request ? (r.request.rejected ? 'rejected' : 'pending') : null;
        return joinAnswer(r.allow, { takes: !r.closed, state, member: !!r.member, request: r.request ?? null }, 'them');
      }, (answer) => {
        const member = answer.create ?? r.member ?? null;
        assert.equal(member === null, r.after.member === null, 'member');
        if (member) assert.deepEqual(fields(member, r.after.member), expected(r.after.member));
        const request = !r.request || answer.request === 'delete' ? null : answer.request === 'reject' || r.request.rejected ? 'rejected' : 'pending';
        assert.equal(request, r.after.request);
      }));
  }
});

describe('saveUnavailable', () => {
  for (const r of rows('saveUnavailable')) {
    test(r.why, () =>
      decided(r, () => {
        const uid = r.request?.uid ?? 'me';
        const owner = uid === 'me' ? { uid, pending: false } : r.member ? { uid, pending: false } : r.pending ? { uid, pending: true } : null;
        const before = r.before ? { spans: r.before.spans, updatedAt: r.before.updatedAt ?? null } : null;
        return unavailableSave({ name: '我', ...(r.caller ?? {}), uid: 'me' }, owner, before, { spans: r.spans, since: r.request?.since ?? null });
      }, (spans) => assert.deepEqual(spans, r.after.spans)));
  }
});

describe('sendUnavailable', () => {
  for (const r of rows('sendUnavailable')) {
    test(r.why, () =>
      decided(r, () => {
        const before = { get: (field: string) => (r.before ?? {})[field] };
        return sendWrite(r.asked ?? null, sentIn(before), r.month, r.before?.sentThrough ?? null, r.thisMonth) as { sentMonths?: unknown; sentThrough?: string };
      }, (w) => {
        assert.deepEqual(w.sentMonths ?? [], r.after.sentMonths);
        assert.equal(w.sentThrough ?? null, r.after.sentThrough);
      }));
  }
});

describe('askUnavailable', () => {
  for (const r of rows('askUnavailable')) {
    test(r.why, () =>
      decided(r, () => {
        const members = Object.entries(r.members as Record<string, Doc>).map(([uid, m]) => ({ ...m, uid }));
        const theirs = new Map(Object.entries((r.theirs ?? {}) as Record<string, Doc>).map(([uid, t]) => [uid, { asked: t.asked ?? null, sent: sentIn({ get: (field: string) => t[field] }) }]));
        return askWrites({ ...r.caller, uid: 'me' }, services.ids, members, theirs, { serviceId: r.request.service, from: r.request.from, to: r.request.to }, '2026-11');
      }, (months) => {
        assert.equal(months.size, r.after.people);
        assert.deepEqual(Object.fromEntries(months), r.after.asked);
      }));
  }
});

describe('editSmallGroup', () => {
  for (const r of rows('editSmallGroup')) {
    test(r.why, () => {
      const ask = r.request;
      const id: string = ask.op === 'delete' ? ask.id : (ask.group.id ?? 'new');
      const members = (r.members ?? {}) as Record<string, Doc>;
      const pending = (r.pendingMembers ?? {}) as Record<string, Doc>;
      const inIt = (docs: Record<string, Doc>, field: string) => Object.keys(docs).filter((u) => (docs[u][field] ?? []).includes(id));
      decided(r, () => {
        const { id: _, ...group } = ask.group ?? {};
        return smallGroupWrite(powersOf(r.caller, []), {
          id,
          was: (table.smallGroups as Record<string, Doc>)[id] ?? null,
          services,
          leadsNow: inIt(members, 'leadSmallGroups'),
          staff: inIt(members, 'smallGroups'),
          staffWithout: inIt(pending, 'smallGroups'),
          members: new Set(Object.keys(members)),
        }, {
          op: ask.op,
          isNew: ask.op === 'save' && ask.group.id === undefined,
          group: ask.op === 'save' ? group : undefined,
          before: ask.before,
          leads: ask.leads ?? null,
          leadsBefore: ask.leadsBefore ?? null,
        });
      }, (w) => {
        if (r.after.group === null) assert.equal(w.group, null);
        else assert.deepEqual(w.group, r.after.group);
        const after = structuredClone(members);
        for (const l of w.leads) {
          Object.assign(after[l.uid], ledSmallGroup(after[l.uid], id, l.lead));
          if (l.leave) after[l.uid].smallGroups = (after[l.uid].smallGroups ?? []).filter((g: string) => g !== id);
        }
        for (const u of w.leave.members) after[u].smallGroups = after[u].smallGroups.filter((g: string) => g !== id);
        const afterPending = structuredClone(pending);
        for (const p of w.leave.pending) afterPending[p].smallGroups = afterPending[p].smallGroups.filter((g: string) => g !== id);
        for (const [who, want] of Object.entries((r.after.members ?? {}) as Record<string, Doc>)) {
          assert.deepEqual(fields(after[who], want), expected(want), who);
        }
        for (const [who, want] of Object.entries((r.after.pendingMembers ?? {}) as Record<string, Doc>)) {
          assert.deepEqual(fields(afterPending[who], want), expected(want), who);
        }
      });
    });
  }
});

describe('family', () => {
  for (const r of rows('family')) {
    test(r.why, () => {
      const before = (r.households ?? {}) as Record<string, Doc>;
      const all = Object.entries(before).map(([id, h]) => [id, household(h)] as [string, Household]);
      const mine = (who: string) => all.filter(([, h]) => h.people.includes(who));
      const ask = r.request;
      decided(r, () => {
        switch (ask.op) {
          case 'add': {
            const member = r.members?.[ask.id] ?? (ask.id === 'me' ? r.caller : undefined);
            return familyAdd(
              { uid: 'me', name: r.caller.name ?? '' },
              ask.id,
              { member: member ? member.name : null, pending: r.pendingMembers?.[ask.id] ? r.pendingMembers[ask.id].name : null },
              mine('me'),
              'new',
            );
          }
          case 'answer': {
            const asked = before[ask.householdId] ? household(before[ask.householdId]) : null;
            return familyAnswer('me', ask.householdId, asked, mine('me').filter(([id]) => id !== ask.householdId), ask.yes);
          }
          case 'remove':
            return familyRemove(ask.id, mine('me'));
          default:
            if (r.caller.role !== 'admin') fail('permission-denied', 'permissionDenied');
            return householdRemove(ask.householdId, before[ask.householdId] ? household(before[ask.householdId]) : null, ask.id);
        }
      }, (w) => {
        const after = new Map(all);
        for (const [id, h] of w?.set ?? []) after.set(id, h);
        for (const id of w?.delete ?? []) after.delete(id);
        assert.deepEqual(Object.fromEntries(after), r.after.households);
      });
    });
  }
});

describe('heardBy', () => {
  for (const r of rows('heardBy')) {
    test(r.why, () => {
      const all = Object.values(r.households as Record<string, Doc>).map(household);
      assert.deepEqual(Object.fromEntries(heardBy(all, r.pendingMembers)), r.heardBy);
    });
  }
});

/** The day the swap rows are asked on, on the church's clock. */
const today = '2026-11-01';

/** What asking as in row [r] keeps: the request, as asker and [fields] make it. */
function asked(r: Doc, fields: (day: { serviceId: string; dateKey: string; duty: string }, list: unknown) => Doc) {
  const ask = r.request;
  const rosterId = `${ask.dateKey}_sunday`;
  const list = r.rosters[rosterId];
  const fromName = askerName(today, ask.dateKey, list, ask.duty, 'me');
  const made = fields({ serviceId: 'sunday', dateKey: ask.dateKey, duty: ask.duty }, list);
  const open = Object.values((r.requests ?? {}) as Record<string, Doc>).filter((o) => o.from === 'me' && o.status === 'open');
  noneOpen(open, rosterId, ask.duty);
  return { serviceId: 'sunday', dateKey: ask.dateKey, rosterId, duty: ask.duty, from: 'me', fromName, status: 'open', ...made };
}

describe('askCover', () => {
  for (const r of rows('askCover')) {
    test(r.why, () =>
      decided(r, () => asked(r, (day, list) => {
        const members = [{ ...r.caller, uid: 'me' }, ...Object.entries(r.members as Record<string, Doc>).map(([uid, m]) => ({ ...m, uid }))];
        return coverFields(members, day, list, 'me', r.unavailable ?? {}, r.request.to ?? null);
      }), (doc) => assert.deepEqual(fields(doc, r.after.request), expected(r.after.request))));
  }
});

describe('askSwap', () => {
  for (const r of rows('askSwap')) {
    test(r.why, () =>
      decided(r, () => asked(r, (day, list) => {
        const id = `${r.request.withDateKey}_sunday`;
        const to = r.request.with;
        return swapFields(day.duty, 'me', { serviceId: 'sunday', dateKey: day.dateKey, duties: list }, { to, withDateKey: r.request.withDateKey, id, duties: r.rosters[id] }, to in r.members,
          { from: r.unavailable?.me, to: r.unavailable?.[to] });
      }), (doc) => assert.deepEqual(fields(doc, r.after.request), expected(r.after.request))));
  }
});

describe('answerSwap', () => {
  for (const r of rows('answerSwap')) {
    test(r.why, () => {
      const req = r.requests[r.request.id];
      const rosters = structuredClone(r.rosters);
      decided(r, () => {
        const answer = answerOf('me', req, r.request.yes);
        if (answer === 'passed') return { ...req, passed: [...req.passed, 'me'] };
        if (answer === 'declined') return { ...req, status: 'declined' };
        const took = takenBy('me', req, today, {
          roster: rosters[req.rosterId],
          other: rosters[req.toRosterId],
          member: r.caller,
          spans: r.unavailable?.me,
        });
        // Void: written so, and refused.
        if (!took) fail('failed-precondition', 'unknown', 'swapClosed');
        rosters[req.rosterId] = took.roster;
        if (took.other) rosters[req.toRosterId] = took.other;
        return { ...req, status: 'taken', taker: 'me', takerName: took.takerName };
      }, (doc) => {
        assert.deepEqual(fields(doc, r.after.request), expected(r.after.request));
        for (const [id, duties] of Object.entries((r.after.rosters ?? {}) as Record<string, unknown>)) assert.deepEqual(rosters[id], duties, id);
      });
    });
  }
});

describe('withdrawSwap', () => {
  for (const r of rows('withdrawSwap')) {
    test(r.why, () => {
      const req = r.requests[r.request.id];
      decided(r, () => ({ ...req, status: withdrawOf('me', req) }),
        (doc) => assert.deepEqual(fields(doc, r.after.request), expected(r.after.request)));
    });
  }
});

describe('undoSwap', () => {
  for (const r of rows('undoSwap')) {
    test(r.why, () => {
      const req = { ...r.requests[r.request.id] };
      const rosters = structuredClone(r.rosters);
      // Taken [takenAgo] seconds before now, when the row says.
      if (r.request.takenAgo !== undefined) req.answeredAt = Timestamp.fromMillis(Date.parse('2026-11-01T00:00:00Z') - r.request.takenAgo * 1000);
      decided(r, () => {
        const undone = undoOf('me', req, Date.parse('2026-11-01T00:00:00Z'), { roster: rosters[req.rosterId], other: rosters[req.toRosterId] });
        rosters[req.rosterId] = undone.roster;
        if (undone.other) rosters[req.toRosterId] = undone.other;
        const { taker, takerName, ...kept } = req;
        return undone.then === 'open' ? { ...kept, status: 'open', passed: [...req.passed, 'me'] } : { ...kept, status: 'declined' };
      }, (doc) => {
        assert.deepEqual(fields(doc, r.after.request), expected(r.after.request));
        for (const [id, duties] of Object.entries((r.after.rosters ?? {}) as Record<string, unknown>)) assert.deepEqual(rosters[id], duties, id);
      });
    });
  }
});

describe('saveRosterNote', () => {
  for (const r of rows('saveRosterNote')) {
    test(r.why, () => {
      decided(r, () => {
        const ask = r.request;
        // Files as the app sends them: with the address Storage gave.
        const note = rosterNoteOf({ churchId: 'C1', rosterId: ask.rosterId, text: ask.text, files: ask.files.map((f: Doc) => ({ ...f, url: 'u' })) });
        const doc = r.rosters?.[ask.rosterId];
        const roster = { exists: doc !== undefined, get: (k: string) => doc?.[k] } as unknown as Snap;
        noteLastDay(powersOf(r.caller, []), note, services.ids, note.service ? null : eventDayOf(roster), new Date('2026-11-01T00:00:00Z'));
        return { text: note.text, files: note.files.map((f) => ({ id: f.id, name: f.name })) };
      }, (kept) => assert.deepEqual(kept, { text: r.after.text, files: r.after.files }));
    });
  }
});

/** [doc] with [patch] over it: a null field is left off. */
function patched(doc: Doc, patch: Doc | undefined) {
  const out: Doc = structuredClone(doc);
  for (const [k, v] of Object.entries(patch ?? {})) {
    if (v === null) delete out[k];
    else out[k] = v;
  }
  return out;
}

describe('editService', () => {
  for (const r of rows('editService')) {
    test(r.why, () => {
      const before = patched(table.baseService, r.before);
      const after = patched(before, r.after);
      const stored = patched(before, r.stored);
      const powers = powersOf(r.caller, []);
      decided(r, () => {
        const edit = parseServiceEdit({ churchId: 'C1', before, after, ...(r.dutyRename && { dutyRename: r.dutyRename }) });
        serviceEditPermitted(powers, edit);
        serviceEditCurrent(edit, stored as never);
        return edit;
      }, (edit) => assert.deepEqual(edit.after, after));
    });
  }
});

describe('webhookSave', () => {
  for (const r of rows('webhookSave')) {
    test(r.why, () =>
      decided(r, () => {
        if (!powersOf(r.caller, []).admin) fail('permission-denied', 'permissionDenied');
        const stored = r.stored ?? {};
        const settings = {
          get: (k: string) => k.split('.').reduce((v: any, key) => v?.[key], stored),
        } as unknown as DocumentSnapshot;
        return webhookSet(r.request, () => webhookKept(settings));
      }, (set) => assert.deepEqual(set, r.after)),
    );
  }
});

describe('renameChurch', () => {
  for (const r of rows('renameChurch')) {
    test(r.why, () =>
      decided(r, () => {
        if (!powersOf(r.caller, []).admin) fail('permission-denied', 'permissionDenied');
        return { name: text(r.request.name, TEXT_LIMITS.churchName) };
      }, (written) => assert.deepEqual(written, r.after)),
    );
  }
});
