import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';
import { inspect } from 'node:util';

import type { Firestore } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';

import { APP_SHELL, churchPage, clearTemplateCache } from '../src/churchPage.js';
import { forgetInvites, previewInvite, redeemInvite } from '../src/invites.js';
import { caller, clearFirestore, db, deps, fakeFetch, fakePush, seedChurch } from './support.js';

const CODE = 'SECRET2026';

/** An error as the Firestore SDK makes it, naming the document. */
const firestoreError = () => Object.assign(new Error(`Did not receive document for "invites/${CODE}".`), { code: 14 });

/** Firestore, where reading an invite, or deleting one found by church, fails. */
const failing = new Proxy(db, {
  get(target, key) {
    if (key === 'doc') {
      return (path: string) => (path.startsWith('invites/') ? { get: () => Promise.reject(firestoreError()) } : target.doc(path));
    }
    if (key === 'collection') {
      const found = { docs: [{ ref: { delete: () => Promise.reject(firestoreError()) } }] };
      return (path: string) => (path === 'invites' ? { where: () => ({ get: () => Promise.resolve(found) }) } : target.collection(path));
    }
    const value: unknown = Reflect.get(target, key);
    return typeof value === 'function' ? (value.bind(target) as unknown) : value;
  },
}) as Firestore;

beforeEach(async () => {
  await clearFirestore();
  clearTemplateCache();
});

// What a function throws is logged as it is by firebase-functions (#301).
describe('an invite Firestore fails on is thrown on without its code', () => {
  const app = 'https://martha.example';
  const failingDeps = { ...deps, db: failing };
  const entrances: Record<string, () => Promise<unknown>> = {
    churchPage: async () => {
      await seedChurch('Grace', {});
      const { fetch } = fakeFetch({ [`${app}${APP_SHELL}`]: { body: '<html><head></head><body><script src="flutter_bootstrap.js"></script></body></html>' } });
      const bucket = getStorage().bucket('demo-martha.appspot.com');
      return churchPage({ ...failingDeps, fetch, bucket, appUrl: app }, `/c/Grace/join/${CODE}`, 'zh-TW');
    },
    previewInvite: () => previewInvite(failingDeps, null, { code: CODE }),
    redeemInvite: () => redeemInvite({ ...failingDeps, messaging: fakePush().messaging }, caller('newbie'), { code: CODE }),
    forgetInvites: () => forgetInvites(failingDeps, 'Grace'),
  };
  for (const [name, run] of Object.entries(entrances)) {
    test(name, async () => {
      await assert.rejects(run(), (e: Error & { code?: unknown }) => {
        assert.doesNotMatch(inspect(e, { showHidden: true }), new RegExp(CODE));
        assert.equal(e.message, 'Did not receive document for "invites/_code_".');
        assert.equal(e.code, 14, 'still says what kind of failure');
        return true;
      });
    });
  }
});
