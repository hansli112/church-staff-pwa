import { Timestamp } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions/v2';

import type { Deps } from './common.js';
import type { Language } from './languages.js';
import { deliver, type NotificationKind, type PushDeps, type PushMessage } from './push.js';
import { loggable } from './redact.js';

/**
 * Pushes the church's quiet hours held (2026-12-06: 22:00 to 7:00 on its
 * clock, for every kind but 服事提醒 and 回報人數, which keep their own
 * times; notifyMembers in push.ts holds them). A held push is
 * heldNotifications/{id}, which only the backend reads and writes: `cid`,
 * `uids`, `kind`, `texts` (title, body and link in each language, written
 * when it was held) and `sendAt` (7:00 on the church's clock). It is in
 * the 通知列表 from when it goes out. Sent every 15 minutes (index.ts).
 */

type HeldDeps = PushDeps & Pick<Deps, 'now'>;

/** Sends what is due, once each. Returns how many devices it reached. */
export async function sendHeldNotifications(deps: HeldDeps) {
  const due = await deps.db.collection('heldNotifications').where('sendAt', '<=', Timestamp.fromDate(deps.now())).get();
  let sent = 0;
  for (const d of due.docs) {
    try {
      // Taken first, so a run that overlaps this one sends nothing twice.
      const taken = await deps.db.runTransaction(async (tx) => {
        if (!(await tx.get(d.ref)).exists) return false;
        tx.delete(d.ref);
        return true;
      });
      if (!taken) continue;
      const texts = d.get('texts') as Record<Language, PushMessage>;
      sent += await deliver(deps, d.get('cid') as string, d.get('uids') as string[], d.get('kind') as NotificationKind, (l) => texts[l]);
    } catch (e) {
      logger.error('Held notification failed', { cid: d.get('cid'), error: loggable(e).message });
    }
  }
  return sent;
}

/** Forgets what church [cid] has held: it is purged. */
export async function forgetHeldNotifications(deps: Pick<Deps, 'db'>, cid: string) {
  const held = await deps.db.collection('heldNotifications').where('cid', '==', cid).get();
  for (const d of held.docs) await d.ref.delete();
}
