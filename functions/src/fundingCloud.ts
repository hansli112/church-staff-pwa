import type { Timestamp } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions/v2';

import type { Deps } from './common.js';
import { monthOf, publishFunding } from './funding.js';

/**
 * What the cloud really costs, for the balance on 雲端費用進度: Cloud
 * Billing budgets (prod's and dev's) publish their spending so far this
 * month to one Pub/Sub topic, and this keeps it in `fundingMonths/{YYYY-MM}`:
 *
 * - `cloud.{budgetId}`: { amount, at } the latest notice of each budget, in
 *   whole NT$; `at` is when it was published, so a late one does not
 *   replace a newer one. `costAmount` can go down (credits), so the newest
 *   wins, not the largest. It can even be below zero for a while, when
 *   Google books a credit before the cost it pays for: that is kept as 0.
 * - `cloudSpent`: those added up.
 *
 * Budgets only report from the month they were connected; earlier months
 * are put in by hand (`cloudSpent`).
 */

/** The payload of a budget notice: only what is used here. */
interface BudgetNotice {
  costAmount?: unknown;
  costIntervalStart?: unknown;
  currencyCode?: unknown;
}

/**
 * Keeps one notice. [data] is its decoded JSON, [attributes] those of the
 * message (`budgetId`), [publishedAt] when it was published. A notice
 * that cannot be used (not NT$, no figure) is logged and dropped: sending
 * it again would not help. Only a Firestore error throws.
 */
export async function budgetNotification(
  deps: Deps,
  data: unknown,
  attributes: Record<string, string> | undefined,
  publishedAt: Date,
) {
  const notice = (data && typeof data === 'object' ? data : {}) as BudgetNotice;
  const budgetId = attributes?.budgetId;
  const amount = notice.costAmount;
  const start = typeof notice.costIntervalStart === 'string' ? new Date(notice.costIntervalStart) : null;
  if (notice.currencyCode !== 'TWD') {
    logger.error('Budget notice not in TWD; left out', { currencyCode: String(notice.currencyCode), budgetId, costAmount: amount });
    return;
  }
  if (!budgetId || typeof amount !== 'number' || !Number.isFinite(amount) || !start || Number.isNaN(start.getTime())) {
    logger.error('Budget notice unusable; left out', {
      budgetId,
      hasAmount: typeof amount === 'number',
      costAmount: amount,
      start: String(notice.costIntervalStart),
    });
    return;
  }
  const month = monthOf(start);
  const { db } = deps;
  const kept = await db.runTransaction(async (tx) => {
    const ref = db.doc(`fundingMonths/${month}`);
    const doc = await tx.get(ref);
    const budgets = (doc.get('cloud') as Record<string, { amount: number; at: Timestamp }> | undefined) ?? {};
    const was = budgets[budgetId]?.at.toMillis();
    if (was !== undefined && was > publishedAt.getTime()) return false;
    // Math.max also turns the -0 that rounding -0.3 gives into 0.
    const rounded = Math.max(0, Math.round(amount));
    const cloudSpent = Object.entries({ ...budgets, [budgetId]: { amount: rounded } }).reduce(
      (sum, [, b]) => sum + b.amount,
      0,
    );
    tx.set(ref, { cloud: { [budgetId]: { amount: rounded, at: publishedAt } }, cloudSpent }, { merge: true });
    return true;
  });
  if (kept) await publishFunding(deps);
}
