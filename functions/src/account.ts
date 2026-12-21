import type { Auth } from 'firebase-admin/auth';
import { Timestamp } from 'firebase-admin/firestore';
import { createRemoteJWKSet, jwtVerify } from 'jose';

import { forgetActivity } from './activity.js';
import { isChurchOpen } from './access.js';
import { forgetCalendarFeeds } from './calendarFeed.js';
import { PROD_PROJECT, fail, requireCaller, type Caller, type Deps } from './common.js';
import { notificationsOf } from './notificationList.js';
import { forgetJoinRequestsOf } from './joinRequests.js';

/**
 * Deletes the caller's account (App Store guideline 5.1.1(v)): their
 * requests to join, every membership, users/{uid} with their 通知列表, then
 * the Auth user.
 * Names already on rosters stay, as plain text.
 *
 * The only admin of a church others are in must hand it over first, so no
 * church is left without someone who can manage it. The error lists those
 * churches. A church with no one else in it is deleted along with the
 * account, as deleteChurch would, and cleaned up after RESTORE_DAYS. Its
 * name goes at once: no one is left to restore it, and its maker, signed
 * up again, may want it for a new church.
 */
export async function deleteAccount(deps: Deps & { auth: Auth }, caller: Caller | null) {
  const c = requireCaller(caller);
  const { db } = deps;
  const memberships = await db.collectionGroup('members').where('uid', '==', c.uid).get();

  const blocking: string[] = [];
  const alone: FirebaseFirestore.DocumentSnapshot[] = [];
  for (const m of memberships.docs) {
    if (m.get('role') !== 'admin') continue;
    const church = m.ref.parent.parent!;
    const churchSnap = await church.get();
    if (churchSnap.get('status') === 'deleted') continue;
    const admins = await church.collection('members').where('role', '==', 'admin').limit(2).get();
    if (admins.size >= 2) continue;
    const members = await church.collection('members').limit(2).get();
    if (members.size >= 2) blocking.push(churchSnap.get('name') as string);
    else if (isChurchOpen(churchSnap)) alone.push(churchSnap);
  }
  if (blocking.length > 0) fail('failed-precondition', 'lastAdmin', blocking);
  // First: should it fail, nothing else is gone yet.
  await forgetJoinRequestsOf(deps, c.uid);

  const writer = db.bulkWriter();
  const deletedAt = Timestamp.fromDate(deps.now());
  for (const church of alone) void writer.update(church.ref, { status: 'deleted', deletedAt });
  for (const m of memberships.docs) void writer.delete(m.ref);
  void writer.delete(db.doc(`users/${c.uid}`));
  await writer.close();
  await db.recursiveDelete(notificationsOf(db, c.uid));
  await forgetActivity(deps, c.uid);
  await forgetCalendarFeeds(deps, { uid: c.uid });
  await deps.auth.deleteUser(c.uid);
  return {};
}

/** The sign-in providers [adoptLink] takes an account over for. */
export type LinkProvider = 'apple.com' | 'google.com';

/**
 * Checks [idToken] was signed by [provider] for this app, and gives whom it
 * is for: Apple's or Google's own user ID. Throws when it was not.
 */
export type ProviderTokenCheck = (provider: LinkProvider, idToken: string) => Promise<{ sub: string }>;

/**
 * Checks [token] is a Firebase ID token of this project, and gives the
 * account it is for and the provider it signed in with (admin
 * verifyIdToken). Throws when it is not.
 */
export type FirebaseTokenCheck = (token: string) => Promise<{ uid: string; signInProvider: string }>;

export type AdoptDeps = Deps & { auth: Auth; checkToken: ProviderTokenCheck; checkFirebaseToken: FirebaseTokenCheck };

/** [FirebaseTokenCheck] with [auth]'s verifyIdToken. */
export const firebaseTokens =
  (auth: Auth): FirebaseTokenCheck =>
  async (token) => {
    const decoded = await auth.verifyIdToken(token);
    return { uid: decoded.uid, signInProvider: decoded.firebase.sign_in_provider };
  };

type AuthUser = Awaited<ReturnType<Auth['getUser']>>;

/**
 * Links a Google or Apple account to the caller's although it is already an
 * account of its own (credential-already-in-use): signed in that way by
 * mistake, say, before signing in the usual way. The app shows the caller
 * holds that Google or Apple account with one of:
 *
 * - idToken: the provider's own ID token the failed link came back with
 *   (the web), or the one Google's picker gave the app.
 * - firebaseIdToken: on a phone, where Firebase keeps the provider's token
 *   to itself, the app signs in to that other account with the credential
 *   the failed link came back with, on a second FirebaseApp, and sends that
 *   account's Firebase ID token. It must have signed in with [provider].
 *
 * Only an empty account goes: in no church and asking to join none. Its
 * users/{uid} and 通知列表 go with it, then the Auth user, and only then is
 * the provider free to link. Anything else is failed-precondition (conflict),
 * and the app says the account is already an account of its own, as before.
 */
export async function adoptLink(deps: AdoptDeps, caller: Caller | null, data: unknown) {
  const c = requireCaller(caller);
  const { provider, idToken, firebaseIdToken } = (data ?? {}) as {
    provider?: unknown;
    idToken?: unknown;
    firebaseIdToken?: unknown;
  };
  const token = typeof idToken === 'string' ? idToken : firebaseIdToken;
  if (
    (provider !== 'apple.com' && provider !== 'google.com') ||
    (idToken === undefined) === (firebaseIdToken === undefined) ||
    typeof token !== 'string' ||
    token.length > 8192
  ) {
    fail('invalid-argument', 'unknown');
  }
  const { auth, db } = deps;

  // Whom on [provider] the token shows the caller to be, and the account
  // that signs in that way, if any.
  let sub: string;
  let other: AuthUser | null = null;
  if (typeof idToken === 'string') {
    try {
      ({ sub } = await deps.checkToken(provider, idToken));
    } catch {
      fail('permission-denied', 'permissionDenied');
    }
    try {
      other = await auth.getUserByProviderUid(provider, sub);
    } catch (e) {
      if ((e as { code?: string }).code !== 'auth/user-not-found') throw e;
    }
  } else {
    let checked: { uid: string; signInProvider: string };
    try {
      checked = await deps.checkFirebaseToken(token);
    } catch {
      fail('permission-denied', 'permissionDenied');
    }
    if (checked.signInProvider !== provider || checked.uid === c.uid) fail('permission-denied', 'permissionDenied');
    other = await auth.getUser(checked.uid).catch(() => null);
    const held = other?.providerData.find((p) => p.providerId === provider);
    if (!held) fail('permission-denied', 'permissionDenied');
    sub = held.uid;
  }

  const me = await auth.getUser(c.uid);
  const mine = me.providerData.find((p) => p.providerId === provider);
  if (mine) {
    if (mine.uid === sub) return {};
    // One Google and one Apple account at a time: unlink the other first.
    fail('failed-precondition', 'conflict');
  }

  const theirs = other?.providerData.find((p) => p.providerId === provider);
  if (other) {
    const [members, asked] = await Promise.all([
      db.collectionGroup('members').where('uid', '==', other.uid).limit(1).get(),
      db.collectionGroup('joinRequests').where('uid', '==', other.uid).limit(1).get(),
    ]);
    if (!members.empty || !asked.empty) fail('failed-precondition', 'conflict');
    await forgetJoinRequestsOf(deps, other.uid);
    await db.doc(`users/${other.uid}`).delete();
    await db.recursiveDelete(notificationsOf(db, other.uid));
    // First: the provider is the other account's until it is gone.
    await auth.deleteUser(other.uid);
  }
  await auth.updateUser(c.uid, {
    providerToLink: {
      providerId: provider,
      uid: sub,
      ...(theirs?.email ? { email: theirs.email } : {}),
      ...(theirs?.displayName ? { displayName: theirs.displayName } : {}),
      ...(theirs?.photoURL ? { photoURL: theirs.photoURL } : {}),
    },
  });
  return {};
}

/** Our Google Cloud project numbers: every OAuth client ID of ours starts with one. */
const GOOGLE_PROJECT_NUMBERS: Record<string, string> = {
  [PROD_PROJECT]: '493104398300',
  'marthasit-dev': '578090575030',
};

/**
 * The app's Apple IDs: the iOS bundle ID (signing in on the phone) and the
 * Services ID (the web and Android, docs/firebase-setup.md); the same in
 * dev and prod.
 */
const APPLE_AUDIENCES = ['app.marthasit', 'app.marthasit.signin'];

const appleKeys = createRemoteJWKSet(new URL('https://appleid.apple.com/auth/keys'));
const googleKeys = createRemoteJWKSet(new URL('https://www.googleapis.com/oauth2/v3/certs'));

/**
 * Checks ID tokens against Apple's and Google's published keys. A Google
 * token must be for one of [project]'s OAuth clients: the web one Firebase
 * and the Android app sign in with, or the iOS one.
 */
export function providerTokens(project: string): ProviderTokenCheck {
  return async (provider, idToken) => {
    if (provider === 'apple.com') {
      const { payload } = await jwtVerify(idToken, appleKeys, { issuer: 'https://appleid.apple.com', audience: APPLE_AUDIENCES });
      if (!payload.sub) throw new Error('no sub');
      return { sub: payload.sub };
    }
    const number = GOOGLE_PROJECT_NUMBERS[project];
    if (!number) throw new Error(`no Google project number for ${project}`);
    const { payload } = await jwtVerify(idToken, googleKeys, { issuer: ['https://accounts.google.com', 'accounts.google.com'] });
    const auds = typeof payload.aud === 'string' ? [payload.aud] : (payload.aud ?? []);
    const ours = (aud: string) => aud.startsWith(`${number}-`) && aud.endsWith('.apps.googleusercontent.com');
    if (!auds.some(ours) || !payload.sub) throw new Error('not for this app');
    return { sub: payload.sub };
  };
}
