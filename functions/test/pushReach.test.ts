import assert from 'node:assert/strict';
import { beforeEach, test } from 'node:test';

import { countPushReach } from '../scripts/push-reach.js';
import { clearFirestore, db } from './support.js';

beforeEach(clearFirestore);

test('active users are counted by permission and whether they have a token', async () => {
  const status = (permission: string) => ({ permission, platform: 'iOS', tokenSaved: false });
  await db.doc('users/a').set({ seenOn: '2026-12-09', fcm: { d1: 't' }, pushStatus: status('granted') });
  await db.doc('users/b').set({ seenOn: '2026-12-09', fcm: {}, pushStatus: status('granted') });
  await db.doc('users/c').set({ seenOn: '2026-12-10', pushStatus: status('denied') });
  await db.doc('users/d').set({ seenOn: '2026-12-10', pushStatus: status('notAsked') });
  await db.doc('users/e').set({ seenOn: '2026-12-10', fcm: { d1: 't' } });
  await db.doc('users/old').set({ seenOn: '2026-11-01', pushStatus: status('granted') });

  assert.deepEqual(await countPushReach(db, '2026-12-04'), {
    granted: { withToken: 1, noToken: 1 },
    denied: { withToken: 0, noToken: 1 },
    notAsked: { withToken: 0, noToken: 1 },
    unknown: { withToken: 1, noToken: 0 },
  });
});
