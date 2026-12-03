import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';

import { adoptLink, providerTokens, type ProviderTokenCheck } from '../src/account.js';
import { auth, caller, clearFirestore, db, deps, rejectsWith, seedChurch } from './support.js';

/** Takes `<provider>|<sub>` as a valid token for that provider; anything else is refused. */
const checkToken: ProviderTokenCheck = async (provider, idToken) => {
  const [p, sub] = idToken.split('|');
  if (p !== provider || !sub) throw new Error('bad token');
  return { sub };
};
const adopt = { ...deps, auth, checkToken };

let n = 0;

/** The account an Apple ID signed in to by mistake: Apple alone. */
async function appleAccount(sub: string) {
  const user = await auth.createUser({ email: `x${++n}@privaterelay.appleid.com` });
  await auth.updateUser(user.uid, {
    providerToLink: { providerId: 'apple.com', uid: sub, email: user.email! },
  });
  return user.uid;
}

/** The usual account: Google. */
async function googleAccount(sub: string) {
  const user = await auth.createUser({ email: `mei${++n}@gmail.com` });
  await auth.updateUser(user.uid, { providerToLink: { providerId: 'google.com', uid: sub, email: user.email! } });
  return user.uid;
}

const providersOf = async (uid: string) => (await auth.getUser(uid)).providerData.map((p) => `${p.providerId}:${p.uid}`).sort();

beforeEach(async () => {
  await clearFirestore();
});

describe('adoptLink', () => {
  test('an empty account goes, with its profile and notifications, and its Apple ID links to the caller', async () => {
    const empty = await appleAccount('apple-1');
    await db.doc(`users/${empty}`).set({ name: '' });
    await db.doc(`users/${empty}/notifications/n1`).set({ title: 't' });
    const me = await googleAccount('google-1');

    await adoptLink(adopt, caller(me), { provider: 'apple.com', idToken: 'apple.com|apple-1' });

    await assert.rejects(auth.getUser(empty));
    assert.equal((await db.doc(`users/${empty}`).get()).exists, false);
    assert.equal((await db.doc(`users/${empty}/notifications/n1`).get()).exists, false);
    assert.deepEqual(await providersOf(me), ['apple.com:apple-1', 'google.com:google-1']);
    assert.equal((await auth.getUserByProviderUid('apple.com', 'apple-1')).uid, me);
  });

  test('a Google account works the same', async () => {
    const empty = await googleAccount('google-2');
    const me = await appleAccount('apple-2');
    await adoptLink(adopt, caller(me), { provider: 'google.com', idToken: 'google.com|google-2' });
    await assert.rejects(auth.getUser(empty));
    assert.deepEqual(await providersOf(me), ['apple.com:apple-2', 'google.com:google-2']);
  });

  test('an account in a church stays, and nothing is linked', async () => {
    const other = await appleAccount('apple-3');
    await seedChurch('C1', { alice: 'admin', [other]: 'staff' });
    const me = await googleAccount('google-3');

    await rejectsWith(adoptLink(adopt, caller(me), { provider: 'apple.com', idToken: 'apple.com|apple-3' }), 'conflict');
    assert.ok(await auth.getUser(other));
    assert.deepEqual(await providersOf(me), ['google.com:google-3']);
  });

  test('an account asking to join a church stays', async () => {
    const other = await appleAccount('apple-4');
    await db.doc(`churches/C1/joinRequests/${other}`).set({ uid: other, name: '', createdAt: new Date() });
    const me = await googleAccount('google-4');

    await rejectsWith(adoptLink(adopt, caller(me), { provider: 'apple.com', idToken: 'apple.com|apple-4' }), 'conflict');
    assert.ok(await auth.getUser(other));
    assert.deepEqual(await providersOf(me), ['google.com:google-4']);
  });

  test('a token that does not check out is refused', async () => {
    const other = await appleAccount('apple-5');
    const me = await googleAccount('google-5');
    await rejectsWith(adoptLink(adopt, caller(me), { provider: 'apple.com', idToken: 'google.com|apple-5' }), 'permissionDenied');
    assert.ok(await auth.getUser(other));
  });

  test('a caller with another Apple ID already is refused', async () => {
    const other = await appleAccount('apple-6');
    const me = await googleAccount('google-6');
    await auth.updateUser(me, { providerToLink: { providerId: 'apple.com', uid: 'apple-mine' } });
    await rejectsWith(adoptLink(adopt, caller(me), { provider: 'apple.com', idToken: 'apple.com|apple-6' }), 'conflict');
    assert.ok(await auth.getUser(other));
  });

  test('its own Apple ID again, or one no account has, just links', async () => {
    const me = await googleAccount('google-7');
    await adoptLink(adopt, caller(me), { provider: 'apple.com', idToken: 'apple.com|apple-7' });
    await adoptLink(adopt, caller(me), { provider: 'apple.com', idToken: 'apple.com|apple-7' });
    assert.deepEqual(await providersOf(me), ['apple.com:apple-7', 'google.com:google-7']);
  });

  test('needs sign-in and a provider it knows', async () => {
    await rejectsWith(adoptLink(adopt, null, { provider: 'apple.com', idToken: 'apple.com|x' }), 'permissionDenied');
    await rejectsWith(adoptLink(adopt, caller('someone'), { provider: 'password', idToken: 'x' }), 'unknown');
  });
});

describe('providerTokens', () => {
  test('refuses what is not a signed token, and Google tokens on a project it does not know', async () => {
    const check = providerTokens('marthasit-dev');
    await assert.rejects(check('apple.com', 'not-a-jwt'));
    await assert.rejects(check('google.com', 'not-a-jwt'));
    await assert.rejects(providerTokens('demo-martha')('google.com', 'not-a-jwt'));
  });
});
