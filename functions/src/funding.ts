import { FieldValue, type DocumentSnapshot, type Timestamp } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions/v2';

import { DAY_MS, dateKeyUtc8, fail, requireOperator, serverTime, text, type Caller, type Deps } from './common.js';
import { type Language } from './languages.js';
import { TEXT_LIMITS } from './limits.js';
import { loggable } from './redact.js';

/**
 * 雲端費用進度: what supporters gave this month against what the platform
 * costs. Payments come in on their own: the stores' notices (fundingApple.ts,
 * fundingPlay.ts) and the website's ECPay notices (fundingEcpay.ts)
 * all go through [recordPayment]. The platform operator only enters the
 * costs. Everyone reads `platform/funding` (the website, without signing in).
 *
 * A payment keeps its amount, product and time, not the account or name
 * of whoever paid (its ID is the store's transaction or order ID, which
 * the store's own console can trace; for ECPay, our order number).
 *
 * - `platform/fundingCosts`: { items: CostItem[] }, the operator's list;
 *   `platform/funding` shows each monthly or yearly item in NT$ a month
 *   ([PublicCost]), and a one-time item in full in the month it was paid,
 *   part of that month's target only. The cloud has a
 *   line of its own after them ([cloudCost]), worked out from what the
 *   budgets reported: it is not an item, so it is never saved among them.
 * - `fundingMonths/{YYYY-MM}`: { received, target, cloud, cloudSpent } in
 *   NT$. A month keeps the target it had last; changing the costs, or a
 *   cloud figure, only moves this month's. A month without a doc (before any costs, or with
 *   no exchange rate) counts as target 0, so whatever came in carries on.
 *   `cloud` and `cloudSpent` are what the GCP budgets reported
 *   (fundingCloud.ts).
 * - The balance since [FUNDING_START] ([ledger]): everything received less
 *   the cloud spending and the costs so far (a yearly one spread by the month), on `platform/funding`.
 * - `fundingPayments/{store_id}`: one per payment (`apple_`, `google_`,
 *   `ecpay_`), so a notice sent twice counts once and a refund knows
 *   what to take off. A refund that comes before its payment leaves a
 *   placeholder, so the payment is not counted when it arrives later.
 * - `platform/fxRates`: today's rates, kept for days the rate service is down.
 */

export const BUNDLE_ID = 'app.marthasit';

/** Exchange Rate API's open endpoint; the support page credits it. */
export const RATES_URL = 'https://open.er-api.com/v6/latest/TWD';

/** Rates older than this are still used, but logged as an error. */
const STALE_RATE_DAYS = 7;

export const COST_CURRENCIES = ['TWD', 'USD'] as const;
export type CostCurrency = (typeof COST_CURRENCIES)[number];

/** A cost's name in the languages besides Traditional Chinese ([CostItem.name]). */
export type CostNames = Partial<Record<Exclude<Language, 'zh-Hant'>, string>>;

/**
 * The month the balance starts from: what came in and went out before it
 * is not counted, and a cost that began before it counts from this month.
 */
export const FUNDING_START = '2026-10';

export interface CostItem {
  name: string;
  /** What was actually paid (what is paid each time, for a yearly one). */
  amount: number;
  currency: CostCurrency;
  /** `once` is paid one time and is not a monthly cost. */
  per: 'month' | 'year' | 'once';
  /**
   * `YYYY-MM` of the first month it counts in: a monthly one counts in full
   * each month from it, a yearly one a twelfth each month from it, a
   * one-time one once, in it. Without one (saved before there was one):
   * [FUNDING_START].
   */
  paidMonth?: string;
}

/** How much of each currency one NT$ buys. */
export type Rates = Record<string, number>;

export interface MonthTotal {
  month: string;
  received: number;
  target: number;
  /** Spent on the cloud, when known; a month without a figure is not a 0. */
  cloud?: number;
}

export const monthOf = (d: Date) => dateKeyUtc8(d).slice(0, 7);

/** What the budgets' notices add up to, else the figure the operator put in by hand. */
function cloudSpentOf(d: DocumentSnapshot): number | undefined {
  const budgets = Object.values((d.get('cloud') as Record<string, { amount: number }> | undefined) ?? {});
  if (budgets.length) return budgets.reduce((sum, b) => sum + b.amount, 0);
  return d.get('cloudSpent') as number | undefined;
}

const monthTotal = (d: DocumentSnapshot): MonthTotal => {
  const cloud = cloudSpentOf(d);
  return {
    month: d.id,
    received: (d.get('received') as number | undefined) ?? 0,
    target: (d.get('target') as number | undefined) ?? 0,
    ...(cloud === undefined ? {} : { cloud }),
  };
};

export function toTwd(amount: number, currency: string, rates: Rates): number | null {
  if (currency === 'TWD') return amount;
  const rate = rates[currency];
  return rate ? amount / rate : null;
}

/** One line of the costs as everyone sees it: NT$ a month, or all of a one-time one. */
export interface PublicCost {
  name: string;
  names?: CostNames;
  perMonth: number;
  per: CostItem['per'];
  /** The cloud's line ([cloudCost]): worked out, not one of the operator's items. */
  cloud?: true;
}

const CLOUD_NAME = 'Google 雲端';

/**
 * The lines the support pages show translated, by the name as typed
 * (Traditional Chinese); any other name is shown as it is in every language.
 * Renaming an item away from one of these loses its translations.
 */
const COST_NAMES = new Map<string, Required<CostNames>>([
  [CLOUD_NAME, {
    'zh-Hans': 'Google 云端', en: 'Google Cloud', ja: 'Google Cloud', ko: 'Google Cloud',
    it: 'Google Cloud', de: 'Google Cloud', es: 'Google Cloud', 'pt-PT': 'Google Cloud',
  }],
  ['Claude 開發', {
    'zh-Hans': 'Claude 开发', en: 'Claude for development', ja: 'Claude（開発用）', ko: 'Claude 개발용',
    it: 'Claude per lo sviluppo', de: 'Claude für die Entwicklung', es: 'Claude para desarrollo', 'pt-PT': 'Claude para desenvolvimento',
  }],
  ['Apple 開發者年費', {
    'zh-Hans': 'Apple 开发者年费', en: 'Apple Developer annual fee', ja: 'Apple Developer 年会費', ko: 'Apple 개발자 연회비',
    it: 'Quota annuale Apple Developer', de: 'Apple Developer Jahresgebühr', es: 'Cuota anual de Apple Developer', 'pt-PT': 'Taxa anual do Apple Developer',
  }],
  ['Google Play 註冊費（一次性）', {
    'zh-Hans': 'Google Play 注册费（一次性）', en: 'Google Play registration fee (one-time)', ja: 'Google Play 登録料（1回のみ）', ko: 'Google Play 등록비 (1회)',
    it: 'Quota di registrazione Google Play (una tantum)', de: 'Google Play-Registrierungsgebühr (einmalig)', es: 'Cuota de registro de Google Play (única)', 'pt-PT': 'Taxa de inscrição no Google Play (única)',
  }],
  // As above, for the operator who leaves （一次性） to the line's own label.
  ['Google Play 註冊費', {
    'zh-Hans': 'Google Play 注册费', en: 'Google Play registration fee', ja: 'Google Play 登録料', ko: 'Google Play 등록비',
    it: 'Quota di registrazione Google Play', de: 'Google Play-Registrierungsgebühr', es: 'Cuota de registro de Google Play', 'pt-PT': 'Taxa de inscrição no Google Play',
  }],
  ['網域', {
    'zh-Hans': '域名', en: 'Domain name', ja: 'ドメイン', ko: '도메인',
    it: 'Dominio', de: 'Domain', es: 'Dominio', 'pt-PT': 'Domínio',
  }],
]);

/**
 * [line] with the built-in translations of its name, and no others: `names`
 * saved before there was a table are dropped.
 */
function translated<T extends { name: string; names?: CostNames }>(line: T): T {
  const { names: _saved, ...rest } = line;
  const names = COST_NAMES.get(line.name);
  return { ...rest, ...(names ? { names } : {}) } as T;
}

/**
 * A month of the cloud, in NT$: the average of those of the three months
 * before this one that cost something (none from before [FUNDING_START];
 * a month at 0, as under the trial credit, would pull it down), else this
 * month's so far, else 0.
 */
function cloudAverage(months: MonthTotal[], current: string): number {
  const counted = months.filter((m) => m.month >= FUNDING_START && m.month <= current);
  const recent = counted.filter(
    (m) => m.month < current && monthIndex(m.month) >= monthIndex(current) - 3 && (m.cloud ?? 0) > 0,
  );
  if (!recent.length) return counted.find((m) => m.month === current)?.cloud ?? 0;
  return recent.reduce((sum, m) => sum + (m.cloud ?? 0), 0) / recent.length;
}

/** The cloud's line in the costs everyone sees; none when it rounds to 0. */
function cloudCost(months: MonthTotal[], current: string): PublicCost[] {
  const perMonth = Math.round(cloudAverage(months, current));
  return perMonth > 0 ? [translated<PublicCost>({ name: CLOUD_NAME, perMonth, per: 'month', cloud: true })] : [];
}

/**
 * The lines of the month [current] in NT$: monthly items in full, yearly ones
 * a twelfth, and in full the one-time ones paid in it (none without a
 * [CostItem.paidMonth]). Null when a rate is missing.
 */
export function monthlyCosts(items: CostItem[], rates: Rates, current: string): PublicCost[] | null {
  const costs: PublicCost[] = [];
  for (const item of items) {
    if (item.per === 'once' && item.paidMonth !== current) continue;
    const twd = toTwd(item.amount, item.currency, rates);
    if (twd === null) return null;
    const perMonth = Math.round(item.per === 'year' ? twd / 12 : twd);
    costs.push(translated<PublicCost>({ name: item.name, perMonth, per: item.per }));
  }
  return costs;
}

/**
 * This month against its target. What a month gets over its target
 * carries on; a shortfall does not (the platform operator covers it).
 * [monthsLeft] is how many whole months beyond this one the money covers,
 * a month being [standing]: this month's target without its one-time costs,
 * the target itself unless given.
 */
export function summarize(months: MonthTotal[], current: string, standing?: number) {
  let carried = 0;
  for (const m of [...months].sort((a, b) => a.month.localeCompare(b.month))) {
    if (m.month >= current) continue;
    carried = Math.max(0, carried + m.received - m.target);
  }
  const now = months.find((m) => m.month === current);
  const target = now?.target ?? 0;
  const received = now?.received ?? 0;
  const over = carried + received - target;
  const month = standing ?? target;
  const monthsLeft = month > 0 && over > 0 ? Math.floor(over / month) : 0;
  return { target, received, carried, monthsLeft };
}

const monthIndex = (month: string) => Number(month.slice(0, 4)) * 12 + Number(month.slice(5, 7)) - 1;

const MONTH_FORMAT = /^\d{4}-(0[1-9]|1[0-2])$/;

/**
 * How many times a cost has come due from [FUNDING_START] to [current]: a
 * monthly or yearly one every month from its first (a yearly one spread,
 * a twelfth of it each month), a one-time one once. One that began before
 * the start counts from the start month.
 */
function monthsCounted(item: CostItem, current: string): number {
  const start = monthIndex(FUNDING_START);
  const now = monthIndex(current);
  if (now < start) return 0;
  const first = item.paidMonth ? monthIndex(item.paidMonth) : start;
  if (item.per === 'once') return Math.max(first, start) <= now ? 1 : 0;
  return Math.max(0, now - Math.max(first, start) + 1);
}

export interface Ledger {
  /** NT$ to the ten: costs so far (a yearly one spread by the month) and cloud spending since the start; worked out as received minus balance, so a gap under NT$100 is counted in here. */
  spentSince: number;
  /** NT$ to the ten: everything received since the start. */
  receivedSince: number;
  /** NT$ to the ten, 0 within NT$100 of even; negative is short. */
  balance: number;
  /** Whole months of an average month's spending that a surplus covers; 0 under one. */
  balanceMonths: number;
}

/**
 * Everything received from [FUNDING_START] to [current] less the cloud
 * spending and the costs so far, a yearly cost spread by the month.
 * Null when a cost has no rate.
 *
 * An average month, for how long a surplus lasts: the cloud's
 * ([cloudAverage]), the monthly costs, and a twelfth of the yearly ones.
 * One-time costs are not part of it.
 */
export function ledger(months: MonthTotal[], items: CostItem[], rates: Rates, current: string): Ledger | null {
  const counted = months.filter((m) => m.month >= FUNDING_START && m.month <= current);
  let spent = 0;
  let monthly = 0;
  for (const item of items) {
    const twd = toTwd(item.amount, item.currency, rates);
    if (twd === null) return null;
    const n = monthsCounted(item, current);
    spent += item.per === 'year' ? (twd * n) / 12 : twd * n;
    if (item.per === 'month') monthly += n > 0 ? twd : 0;
    else if (item.per === 'year') monthly += twd / 12;
  }
  spent += counted.reduce((sum, m) => sum + (m.cloud ?? 0), 0);
  const received = counted.reduce((sum, m) => sum + m.received, 0);
  const raw = received - spent;
  const even = Math.abs(raw) < 100;
  const average = cloudAverage(months, current) + monthly;
  const balance = even ? 0 : Math.sign(raw) * Math.round(Math.abs(raw) / 10) * 10;
  const receivedShown = Math.round(received / 10) * 10;
  return {
    // Spent is what makes received less spent come to the balance shown.
    spentSince: receivedShown - balance,
    receivedSince: receivedShown,
    balance,
    balanceMonths: !even && raw > 0 && average > 0 ? Math.floor(raw / average) : 0,
  };
}

/** Today's rates: fetched once a day, the last ones when that fails. */
async function currentRates(deps: Deps): Promise<Rates> {
  const ref = deps.db.doc('platform/fxRates');
  const saved = await ref.get();
  const today = dateKeyUtc8(deps.now());
  if (saved.get('fetchedOn') === today) return saved.get('rates') as Rates;
  try {
    const res = await deps.fetch(RATES_URL, { signal: AbortSignal.timeout(10_000) });
    const body = (await res.json()) as { result?: string; rates?: Rates };
    if (!res.ok || body.result !== 'success' || !body.rates) throw new Error(`rates: ${res.status}`);
    await ref.set({ rates: body.rates, fetchedOn: today });
    return body.rates;
  } catch (e) {
    const fetchedOn = saved.get('fetchedOn') as string | undefined;
    const days = fetchedOn ? (Date.parse(today) - Date.parse(fetchedOn)) / DAY_MS : Infinity;
    const log = days > STALE_RATE_DAYS ? logger.error : logger.warn;
    log('Exchange rates unavailable; using the last ones', { error: loggable(e).message, fetchedOn: fetchedOn ?? null });
    return (saved.get('rates') as Rates | undefined) ?? {};
  }
}

/**
 * Sets this month's target from the costs, the cloud's line among them, and
 * republishes the summary everyone reads, with each cost, so everyone sees
 * where the money goes.
 * Runs after every change and once a day, so a month with no payments
 * still gets its target. Without a rate, this month's target is left
 * alone and the costs and the balance stay as last published.
 */
export async function publishFunding(deps: Deps, rates?: Rates) {
  const { db } = deps;
  const items = ((await db.doc('platform/fundingCosts').get()).get('items') as CostItem[] | undefined) ?? [];
  const today = rates ?? (await currentRates(deps));
  const month = monthOf(deps.now());
  const itemCosts = monthlyCosts(items, today, month);
  await db.runTransaction(async (tx) => {
    const summary = db.doc('platform/funding');
    // The lines to keep without a rate: an earlier month's one-time ones are over.
    const published = itemCosts ? undefined : await tx.get(summary);
    const last = ((published?.get('costs') as PublicCost[] | undefined) ?? []).filter(
      (c) => c.per !== 'once' || published?.get('month') === month,
    );
    const months = (await tx.get(db.collection('fundingMonths'))).docs.map(monthTotal);
    const costs = itemCosts && [...itemCosts, ...cloudCost(months, month)];
    if (costs) {
      // The sum of the lines, so what everyone sees adds up.
      const target = costs.reduce((sum, c) => sum + c.perMonth, 0);
      tx.set(db.doc(`fundingMonths/${month}`), { target }, { merge: true });
      const now = months.find((m) => m.month === month);
      if (now) now.target = target;
      else months.push({ month, received: 0, target });
    }
    const balance = ledger(months, items, today, month);
    const lines = costs ?? last.map(translated);
    const standing = lines.filter((c) => c.per !== 'once').reduce((sum, c) => sum + c.perMonth, 0);
    // Merged, so the balance stays when a rate is missing.
    tx.set(summary, { month, ...summarize(months, month, standing), ...balance, costs: lines, updatedAt: serverTime() }, { merge: true });
  });
}

export interface Payment {
  /** `apple_<transactionId>`, `google_<orderId>` or `ecpay_<MerchantTradeNo>`. */
  id: string;
  store: 'apple' | 'google' | 'ecpay';
  productId: string;
  /** What we get, in [currency]. */
  amount: number;
  currency: string;
  at: Date;
}

/**
 * Adds a payment to its month, once, less any refund that came first: the
 * one place a payment becomes 雲端費用進度, whoever it came through.
 * Throws (so the store sends it again) when it cannot be changed into NT$.
 */
export async function recordPayment(deps: Deps, p: Payment) {
  const rates = await currentRates(deps);
  const twd = toTwd(p.amount, p.currency, rates);
  if (twd === null) throw new Error(`No exchange rate for ${p.currency}`);
  const amountTwd = Math.round(twd);
  const month = monthOf(p.at);
  const { db } = deps;
  const added = await db.runTransaction(async (tx) => {
    const ref = db.doc(`fundingPayments/${p.id}`);
    const existing = await tx.get(ref);
    if (existing.get('amountTwd') !== undefined) return false;
    const refundedTwd = Math.round(amountTwd * ((existing.get('refundShare') as number | undefined) ?? 0));
    tx.set(ref, {
      store: p.store,
      productId: p.productId,
      amount: p.amount,
      currency: p.currency,
      amountTwd,
      refundedTwd,
      month,
      at: p.at,
    });
    tx.set(
      db.doc(`fundingMonths/${month}`),
      { received: FieldValue.increment(amountTwd - refundedTwd) },
      { merge: true },
    );
    return true;
  });
  if (added) await publishFunding(deps, rates);
}

/**
 * Sets how much of a payment was refunded: [share] 1 for all of it, 0 when
 * a refund was reversed. Only the difference moves the month it was paid
 * in, so a notice sent twice changes nothing.
 */
export async function setRefund(deps: Deps, id: string, store: Payment['store'], share: number) {
  const { db } = deps;
  const changed = await db.runTransaction(async (tx) => {
    const ref = db.doc(`fundingPayments/${id}`);
    const payment = await tx.get(ref);
    const amountTwd = payment.get('amountTwd') as number | undefined;
    if (amountTwd === undefined) {
      // The payment has not come in yet: remember the refund for it.
      tx.set(ref, { store, refundShare: share });
      return false;
    }
    const refundedTwd = Math.round(amountTwd * share);
    const delta = refundedTwd - ((payment.get('refundedTwd') as number | undefined) ?? 0);
    if (delta === 0) return false;
    tx.update(ref, { refundedTwd });
    tx.set(db.doc(`fundingMonths/${payment.get('month')}`), { received: FieldValue.increment(-delta) }, { merge: true });
    return true;
  });
  if (changed) await publishFunding(deps);
}

// Platform operator

function costItem(value: unknown): CostItem {
  const v = value as Partial<CostItem> | null;
  const name = text(v?.name, TEXT_LIMITS.costName);
  const amount = v?.amount;
  if (typeof amount !== 'number' || !Number.isFinite(amount) || amount <= 0 || amount > 10_000_000) {
    fail('invalid-argument', 'unknown');
  }
  const currency = COST_CURRENCIES.find((c) => c === v?.currency);
  if (!currency) fail('invalid-argument', 'unknown');
  if (v?.per !== 'month' && v?.per !== 'year' && v?.per !== 'once') fail('invalid-argument', 'unknown');
  const paidMonth = costMonth(v.paidMonth);
  return { name, amount, currency, per: v.per, ...(paidMonth ? { paidMonth } : {}) };
}

/** The month a cost was paid, if given: `YYYY-MM`. */
function costMonth(value: unknown): string | undefined {
  if (value === undefined || value === '') return undefined;
  if (typeof value !== 'string' || !MONTH_FORMAT.test(value)) fail('invalid-argument', 'unknown');
  return value;
}

/** How many payments 支持紀錄 lists, newest first: years of them, at a few a month. */
const PAYMENTS_SHOWN = 500;

/** The cost list, the last 12 months and the payments (支持紀錄), newest first. */
export async function adminFunding(deps: Deps, caller: Caller | null, _data: unknown) {
  requireOperator(caller);
  const { db } = deps;
  const [costs, months, summary, payments] = await Promise.all([
    db.doc('platform/fundingCosts').get(),
    // A few docs a year: sorting here beats a descending index on the ID.
    db.collection('fundingMonths').get(),
    db.doc('platform/funding').get(),
    // A refund waiting for its payment has no `at`, so it is not among them.
    db.collection('fundingPayments').orderBy('at', 'desc').limit(PAYMENTS_SHOWN).get(),
  ]);
  return {
    costs: ((costs.get('items') as CostItem[] | undefined) ?? []).map(translated),
    months: months.docs
      .map(monthTotal)
      .sort((a, b) => b.month.localeCompare(a.month))
      .slice(0, 12),
    funding: summary.exists ? { ...summary.data(), updatedAt: summary.get('updatedAt')?.toMillis() ?? null } : null,
    payments: payments.docs.map((p) => ({
      store: p.get('store') as Payment['store'],
      productId: String(p.get('productId') ?? ''),
      amount: p.get('amount') as number,
      currency: String(p.get('currency') ?? ''),
      amountTwd: p.get('amountTwd') as number,
      refundedTwd: (p.get('refundedTwd') as number | undefined) ?? 0,
      month: String(p.get('month') ?? ''),
      at: (p.get('at') as Timestamp).toMillis(),
    })),
  };
}

export async function adminSetFundingCosts(deps: Deps, caller: Caller | null, data: unknown) {
  requireOperator(caller);
  const raw = (data as { items?: unknown })?.items;
  if (!Array.isArray(raw) || raw.length > 30) fail('invalid-argument', 'unknown');
  const items = raw.map(costItem);
  await deps.db.doc('platform/fundingCosts').set({ items, updatedAt: serverTime() });
  await publishFunding(deps);
  return {};
}
