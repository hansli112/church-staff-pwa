import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { describe, test } from 'node:test';

import type { DocumentSnapshot } from 'firebase-admin/firestore';

import { claimWrite, mergeWrite, type TakeWrite } from '../src/claim.js';
import { dutyWrite, groupMemberWrite, namedStaff } from '../src/groupMembers.js';
import { emailKey } from '../src/pendingMembers.js';
import { powersOf } from '../src/powers.js';
import { smallGroupsByName } from '../src/smallGroups.js';

/** The rows app/test/data/callables_test.dart runs too: both sides must decide alike. */
const table = JSON.parse(readFileSync(new URL('../../testdata/callables.json', import.meta.url), 'utf8'));

type Doc = Record<string, any>;
const rows = (name: string) => table[name] as Doc[];

const services = { services: table.services, ids: table.services.map((s: Doc) => s.id) };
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

const sets = new Set(['smallGroups', 'muted']);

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
          powersOf(r.caller),
          { them: t, services, small: small(r.request.smallGroup) },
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
        const update = dutyWrite(powersOf(r.caller), { them: t, services }, r.request);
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
          powersOf(r.caller),
          { services, names: [...(r.names?.members ?? []), ...(r.names?.pending ?? [])] },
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
