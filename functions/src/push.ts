import type { Messaging } from 'firebase-admin/messaging';
import { FieldValue, Timestamp, type DocumentSnapshot, type Firestore } from 'firebase-admin/firestore';

import { notificationsOf, unreadOf } from './notificationList.js';
import { languageOf, LANGUAGES, words, type Language, type Words } from './languages.js';
import { quietUntil } from './heldPushes.js';
import { timeZoneOf } from './timeZones.js';

/** Matches NotificationKind in app/lib/domain/models.dart and firestore.rules (test/parity.test.ts). */
export const NOTIFICATION_KINDS = ['reminder', 'rosterChange', 'memberLeft', 'attendance', 'joinRequest', 'identity', 'swap', 'memberJoined', 'family', 'rosterOversight', 'event', 'calendar', 'offering'] as const;
export type NotificationKind = (typeof NOTIFICATION_KINDS)[number];

export interface PushMessage {
  title: string;
  body: string;
  /** App route to open, e.g. `/rosters`. */
  link?: string;
}

export interface PushDeps {
  db: Firestore;
  messaging: Pick<Messaging, 'sendEachForMulticast'>;
  /** The hosted web app, for the link a web notification opens. */
  appUrl: string;
  /**
   * The clock, for the quiet hours (22:00 to 7:00 on the church's clock):
   * what is pushed then waits for 7:00 (nightHold.ts). Without it nothing waits.
   */
  now?: () => Date;
}

/**
 * What goes out at its own time whatever the hour: 服事提醒 at the hour its
 * reader picked, 人數統計 at its fixed times.
 */
export const NEVER_HELD: readonly NotificationKind[] = ['reminder', 'attendance', 'offering'];

/** One device of one member. */
interface Target {
  uid: string;
  device: string;
  token: string;
}

const DEAD_TOKEN_CODES = new Set([
  'messaging/registration-token-not-registered',
  'messaging/invalid-registration-token',
]);

// FCM answers a garbled token with invalid-argument, but also a bad
// message, which every token gets. So it means a dead device only when
// another token in the same send went through.
const INVALID_ARGUMENT = 'messaging/invalid-argument';

/** Whether [member] (a member doc) turned [kind] off in their church: it goes in their list only. */
export const mutes = (member: DocumentSnapshot, kind: NotificationKind) =>
  ((member.get('notificationPrefs.muted') as string[] | undefined) ?? []).includes(kind);

/** The devices pushes to [user] (a users doc) go to, each with its token. */
export const devicesOf = (user: DocumentSnapshot) =>
  Object.entries((user.get('fcm') as Record<string, unknown> | undefined) ?? {}).flatMap(([device, token]) =>
    typeof token === 'string' && token ? [{ device, token }] : [],
  );

/**
 * Sends [message] to every device of [uids] in church [cid], written with
 * [Words] in each one's language (users/{uid}.appLocale), and keeps it in
 * their 通知列表 (#89). Members who muted [kind] there get it in the list
 * only. The app icon shows what is unread in all their churches. Tokens FCM
 * reports as dead are removed from users/{uid}.fcm. In the church's quiet
 * hours it is kept until 7:00 instead (except [NEVER_HELD] kinds): it then
 * returns 0. Returns how many devices it was sent to.
 */
export async function notifyMembers(
  deps: PushDeps,
  cid: string,
  uids: string[],
  kind: NotificationKind,
  message: (w: Words) => PushMessage,
): Promise<number> {
  const { db } = deps;
  if (deps.now && uids.length > 0 && !NEVER_HELD.includes(kind)) {
    const until = quietUntil(timeZoneOf(await db.doc(`churches/${cid}`).get()), deps.now());
    if (until) {
      const texts: Record<string, PushMessage> = {};
      for (const language of LANGUAGES) {
        const m = message(words(language));
        texts[language] = { title: m.title, body: m.body, link: m.link ?? '/home' };
      }
      await db.collection('heldNotifications').add({ cid, uids: [...new Set(uids)], kind, texts, sendAt: Timestamp.fromDate(until) });
      return 0;
    }
  }
  return deliver(deps, cid, uids, kind, (language) => message(words(language)));
}

/** [notifyMembers] now, whatever the hour, each one's text written by [textFor]. */
export async function deliver(
  deps: PushDeps,
  cid: string,
  uids: string[],
  kind: NotificationKind,
  textFor: (language: Language) => PushMessage,
): Promise<number> {
  const { db } = deps;
  const unique = [...new Set(uids)];
  if (unique.length === 0) return 0;
  const memberDocs = await db.getAll(
    ...unique.map((uid) => db.doc(`churches/${cid}/members/${uid}`)),
  );
  const members = memberDocs.filter((m) => m.exists);
  if (members.length === 0) return 0;
  const muted = new Set(members.filter((m) => mutes(m, kind)).map((m) => m.id));
  const users = await db.getAll(...members.map((m) => db.doc(`users/${m.id}`)));
  const texts = new Map<Language, Required<PushMessage>>();
  const textIn = (language: Language) => {
    if (!texts.has(language)) {
      const m = textFor(language);
      texts.set(language, { ...m, link: m.link ?? '/home' });
    }
    return texts.get(language)!;
  };

  // In the lists first, so the app icon's number counts this one. One id
  // in every list, so the push can name it: tapped, it counts as read.
  const id = notificationsOf(db, users[0].id).doc().id;
  for (let i = 0; i < users.length; i += 500) {
    const batch = db.batch();
    for (const u of users.slice(i, i + 500)) {
      const { title, body, link } = textIn(languageOf(u.get('appLocale')));
      batch.create(notificationsOf(db, u.id).doc(id), {
        cid,
        kind,
        title,
        body,
        link,
        at: FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }

  // A send each for the people of one language and one number.
  const groups = new Map<string, { language: Language; badge: number; targets: Target[] }>();
  await Promise.all(
    users
      .filter((u) => !muted.has(u.id))
      .map(async (u) => {
        const targets = devicesOf(u).map((d) => ({ uid: u.id, ...d }));
        if (targets.length === 0) return;
        const language = languageOf(u.get('appLocale'));
        const badge = await unreadOf(db, u.id, u.get('notificationsSeenAt'));
        const key = `${language} ${badge}`;
        const group = groups.get(key) ?? { language, badge, targets: [] };
        group.targets.push(...targets);
        groups.set(key, group);
      }),
  );
  let sent = 0;
  for (const { language, badge, targets } of groups.values()) {
    sent += await send(deps, cid, kind, id, textIn(language), badge, targets);
  }
  return sent;
}

/**
 * Sends [message], notification [id] in the 通知列表, to [targets], 500 at
 * a time, with [badge] on the app icon, dropping the tokens FCM says are
 * dead.
 */
async function send(
  deps: PushDeps,
  cid: string,
  kind: NotificationKind,
  id: string,
  message: Required<PushMessage>,
  badge: number,
  targets: Target[],
) {
  const { db } = deps;
  // Through the church URL, which switches to this church first: someone in
  // two churches lands on the right one. Naming the notification, which the
  // app then counts as read (deep_link.dart).
  const link = `/c/${cid}?to=${encodeURIComponent(message.link)}&notification=${id}`;
  let sent = 0;
  for (let i = 0; i < targets.length; i += 500) {
    const batch = targets.slice(i, i + 500);
    const result = await deps.messaging.sendEachForMulticast({
      tokens: batch.map((t) => t.token),
      notification: { title: message.title, body: message.body },
      // The web's service worker puts badge on the icon itself. Android's
      // launchers count the notifications showing, so none for them: theirs
      // add up across notifications.
      data: { cid, kind, link, badge: String(badge) },
      apns: { payload: { aps: { sound: 'default', badge } } },
      // FCM documents this link as HTTPS only, so not a bare route.
      webpush: { fcmOptions: { link: `${deps.appUrl}${link}` } },
    });
    const anySent = result.responses.some((r) => r.success);
    const dead: typeof batch = [];
    result.responses.forEach((r, j) => {
      const code = r.error?.code ?? '';
      if (r.success) sent++;
      else if (DEAD_TOKEN_CODES.has(code) || (anySent && code === INVALID_ARGUMENT)) dead.push(batch[j]);
    });
    await Promise.all(
      dead.map((t) =>
        db.doc(`users/${t.uid}`).update({ [`fcm.${t.device}`]: FieldValue.delete() }),
      ),
    );
  }
  return sent;
}

/** uids of the church's admins. */
export async function adminUids(db: Firestore, cid: string): Promise<string[]> {
  const admins = await db.collection(`churches/${cid}/members`).where('role', '==', 'admin').get();
  return admins.docs.map((d) => d.id);
}
