import type { DocumentSnapshot } from 'firebase-admin/firestore';

import { accessIn, churchAccess } from './access.js';
import { fail, record, serverTime, type Caller, type Deps } from './common.js';

/**
 * 事工 (#82): settings/ministries. A team with its 負責人 and its own
 * events on the calendar (`ministry:<id>`), at no fixed time; it links no
 * duties (2026-11-26: a 服事項目's 負責人 is held on the duty itself,
 * `leadDuties`). Ministries saved before then may still carry `duties`;
 * nothing reads them. Its `color` (0-9, the app's ten from 2026-12-13, six before; 2026-12-06) is what
 * its events show; ministries without one take theirs from the order of
 * `ids`, in the app.
 */
export interface Ministry {
  id: string;
  name: string;
  color?: number;
}

/** How many colors a 事工 can take. */
export const MINISTRY_COLORS = 10;

/** The 事工 in settings/ministries as it is now (deleted ones are gone; their IDs stay in `ids`). */
export function ministriesOf(settings: DocumentSnapshot): Ministry[] {
  const list = settings.get('ministries');
  return (Array.isArray(list) ? list : []).filter(
    (m): m is Ministry => typeof m?.id === 'string' && typeof m?.name === 'string',
  );
}

/**
 * 顏色 on a 事工's page (2026-12-06): its 負責人 or an admin picks the color
 * its events show. The rules let only admins write settings/ministries, so
 * a 負責人's pick comes through here; nothing else of the 事工 changes.
 */
export async function setMinistryColor(deps: Deps, caller: Caller | null, data: unknown) {
  const access = await churchAccess(deps, caller, data, 'member');
  const { cid } = access;
  const input = record(data);
  if (Object.keys(input).some((k) => !['churchId', 'id', 'color'].includes(k))) fail('invalid-argument', 'unknown');
  const { id, color } = input;
  if (typeof id !== 'string' || !/^[A-Za-z0-9_-]{1,64}$/.test(id)
      || typeof color !== 'number' || !Number.isInteger(color) || color < 0 || color >= MINISTRY_COLORS) {
    fail('invalid-argument', 'unknown');
  }
  await deps.db.runTransaction(async (tx) => {
    const { powers, docs: [settings] } = await accessIn(tx, deps, access, deps.db.doc(`churches/${cid}/settings/ministries`));
    if (!powers.admin && !powers.leads({ kind: 'ministry', id })) fail('permission-denied', 'permissionDenied');
    const list = ministriesOf(settings);
    if (!list.some((m) => m.id === id)) fail('not-found', 'notFound');
    tx.update(settings.ref, {
      ministries: list.map((m) => (m.id === id ? { ...m, color } : m)),
      updatedAt: serverTime(),
    });
  });
}
