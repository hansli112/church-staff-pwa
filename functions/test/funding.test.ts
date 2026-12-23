import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';

import { adminFunding, adminSetFundingCosts, monthlyCosts, publishFunding, recordPayment, setRefund, summarize, type Payment } from '../src/funding.js';
import { appStoreNotification, type AppleVerifier } from '../src/fundingApple.js';
import { RATES, funding, op, withRates } from './fundingFixtures.js';
import { caller, clearFirestore, db, deps, fakeFetch, rejectsWith, setNow } from './support.js';

beforeEach(async () => {
  await clearFirestore();
  setNow(new Date('2026-10-06T09:00:00+08:00'));
});

describe('this month\'s costs', () => {
  test('monthly items count in full, yearly ones a twelfth, US dollars in NT dollars', () => {
    const costs = monthlyCosts(
      [
        { name: '雲端', amount: 300, currency: 'TWD', per: 'month' },
        { name: 'Apple 開發者', amount: 99, currency: 'USD', per: 'year' },
        { name: '網域', amount: 600, currency: 'TWD', per: 'year' },
      ],
      RATES.rates,
      '2026-10',
    );
    // 99 × 32 ÷ 12 = 264, 600 ÷ 12 = 50
    assert.deepEqual(costs, [
      { name: '雲端', perMonth: 300, per: 'month' },
      { name: 'Apple 開發者', perMonth: 264, per: 'year' },
      { name: '網域', names: { 'zh-Hans': '域名', en: 'Domain name', ja: 'ドメイン', ko: '도메인', it: 'Dominio', de: 'Domain', es: 'Dominio', 'pt-PT': 'Domínio' }, perMonth: 50, per: 'year' },
    ]);
  });

  test('a currency without a rate gives no costs, rather than wrong ones', () => {
    assert.equal(monthlyCosts([{ name: 'x', amount: 1, currency: 'USD', per: 'month' }], {}, '2026-10'), null);
  });
});

describe('carrying a surplus into later months', () => {
  const m = (month: string, received: number, target: number) => ({ month, received, target });

  test('what is over the target carries on; a shortfall does not', () => {
    const s = summarize([m('2026-08', 900, 500), m('2026-09', 100, 500), m('2026-10', 300, 500)], '2026-10');
    // August leaves 400; September uses it up and is 0 short, not -: 400 + 100 - 500 = 0.
    assert.deepEqual(s, { target: 500, received: 300, carried: 0, monthsLeft: 0 });
  });

  test('more than this month needs: how many more months it keeps the lights on', () => {
    const s = summarize([m('2026-08', 1600, 500), m('2026-10', 700, 500)], '2026-10');
    // August leaves 1100 (no doc for September: nothing came in, nothing counted).
    assert.deepEqual(s, { target: 500, received: 700, carried: 1100, monthsLeft: 2 });
  });

  test('nothing to pay yet: no months to count', () => {
    assert.deepEqual(summarize([m('2026-10', 50, 0)], '2026-10'), { target: 0, received: 50, carried: 0, monthsLeft: 0 });
  });
});

describe('the operator sets the costs', () => {
  const costs = [
    { name: '雲端', amount: 300, currency: 'TWD', per: 'month' },
    { name: 'Apple 開發者', amount: 99, currency: 'USD', per: 'year' },
  ];

  test('only the operator', async () => {
    await rejectsWith(adminSetFundingCosts(deps, caller('alice'), { items: costs }), 'permissionDenied');
    await rejectsWith(adminFunding(deps, caller('alice'), {}), 'permissionDenied');
  });

  test('saving the costs sets this month\'s target, and shows each cost, for everyone to see', async () => {
    const d = withRates();
    await adminSetFundingCosts(d, op, { items: costs });
    assert.deepEqual(
      { ...(await funding()), updatedAt: null },
      {
        month: '2026-10',
        target: 564,
        received: 0,
        carried: 0,
        monthsLeft: 0,
        // this month's costs, the year spread: 300 + 99 × 32 ÷ 12
        balance: -560,
        spentSince: 560,
        receivedSince: 0,
        balanceMonths: 0,
        costs: [
          { name: '雲端', perMonth: 300, per: 'month' },
          { name: 'Apple 開發者', perMonth: 264, per: 'year' },
        ],
        updatedAt: null,
      },
    );
    const back = await adminFunding(d, op, {});
    assert.deepEqual(back.costs, costs);
    assert.deepEqual(back.months, [{ month: '2026-10', received: 0, target: 564 }]);
  });

  test('bad items are refused', async () => {
    for (const bad of [
      { name: '', amount: 1, currency: 'TWD', per: 'month' },
      { name: 'x', amount: 0, currency: 'TWD', per: 'month' },
      { name: 'x', amount: 1, currency: 'JPY', per: 'month' },
      { name: 'x', amount: 1, currency: 'TWD', per: 'week' },
    ]) {
      await rejectsWith(adminSetFundingCosts(deps, op, { items: [bad] }), 'unknown');
    }
  });

  // As the support pages have always shown them; a literal, not the backend's table.
  const known = {
    'Claude 開發': {
      'zh-Hans': 'Claude 开发', en: 'Claude for development', ja: 'Claude（開発用）', ko: 'Claude 개발용',
      it: 'Claude per lo sviluppo', de: 'Claude für die Entwicklung', es: 'Claude para desarrollo', 'pt-PT': 'Claude para desenvolvimento',
    },
    'Apple 開發者年費': {
      'zh-Hans': 'Apple 开发者年费', en: 'Apple Developer annual fee', ja: 'Apple Developer 年会費', ko: 'Apple 개발자 연회비',
      it: 'Quota annuale Apple Developer', de: 'Apple Developer Jahresgebühr', es: 'Cuota anual de Apple Developer', 'pt-PT': 'Taxa anual do Apple Developer',
    },
    'Google Play 註冊費（一次性）': {
      'zh-Hans': 'Google Play 注册费（一次性）', en: 'Google Play registration fee (one-time)', ja: 'Google Play 登録料（1回のみ）', ko: 'Google Play 등록비 (1회)',
      it: 'Quota di registrazione Google Play (una tantum)', de: 'Google Play-Registrierungsgebühr (einmalig)', es: 'Cuota de registro de Google Play (única)', 'pt-PT': 'Taxa de inscrição no Google Play (única)',
    },
    '網域': {
      'zh-Hans': '域名', en: 'Domain name', ja: 'ドメイン', ko: '도메인',
      it: 'Dominio', de: 'Domain', es: 'Dominio', 'pt-PT': 'Domínio',
    },
  };

  test('the names the support pages translate go out in every language, any other as typed', async () => {
    const d = withRates();
    const typed = [...Object.keys(known), '咖啡', 'toString'];
    // Monthly, so that every line has the same amount and period.
    await adminSetFundingCosts(d, op, { items: typed.map((name) => ({ name, amount: 100, currency: 'TWD', per: 'month' })) });
    assert.deepEqual((await funding())?.costs, [
      ...Object.entries(known).map(([name, names]) => ({ name, names, perMonth: 100, per: 'month' })),
      { name: '咖啡', perMonth: 100, per: 'month' },
      { name: 'toString', perMonth: 100, per: 'month' },
    ]);
  });

  test('names an older app still sends are taken without complaint and not kept', async () => {
    const d = withRates();
    const items = [
      { name: '網域', names: { en: 'My domain', ja: 'x'.repeat(41), ko: 1 }, amount: 600, currency: 'TWD', per: 'year' },
      { name: '咖啡', names: { en: 'Coffee' }, amount: 100, currency: 'TWD', per: 'month' },
    ];
    await adminSetFundingCosts(d, op, { items });
    assert.deepEqual((await db.doc('platform/fundingCosts').get()).get('items'), [
      { name: '網域', amount: 600, currency: 'TWD', per: 'year' },
      { name: '咖啡', amount: 100, currency: 'TWD', per: 'month' },
    ]);
  });

  test('names saved before do not override the built-in ones', async () => {
    const d = withRates();
    await db.doc('platform/fundingCosts').set({
      items: [
        { name: '網域', names: { en: 'My domain' }, amount: 600, currency: 'TWD', per: 'year' },
        { name: '咖啡', names: { en: 'Coffee' }, amount: 100, currency: 'TWD', per: 'month' },
      ],
    });
    await publishFunding(d);
    assert.deepEqual((await funding())?.costs, [
      { name: '網域', names: known['網域'], perMonth: 50, per: 'year' },
      { name: '咖啡', perMonth: 100, per: 'month' },
    ]);
    // The operator's list, as an older app's form reads it.
    assert.deepEqual((await adminFunding(d, op, {})).costs, [
      { name: '網域', names: known['網域'], amount: 600, currency: 'TWD', per: 'year' },
      { name: '咖啡', amount: 100, currency: 'TWD', per: 'month' },
    ]);
  });

  test('without a rate, the lines last published take the built-in names too', async () => {
    await db.doc('platform/funding').set({ costs: [{ name: '網域', names: { en: 'My domain' }, perMonth: 50, per: 'year' }] });
    await db.doc('platform/fundingCosts').set({ items: [{ name: '網域', amount: 20, currency: 'USD', per: 'year' }] });
    await publishFunding(deps, {});
    assert.deepEqual((await funding())?.costs, [{ name: '網域', names: known['網域'], perMonth: 50, per: 'year' }]);
  });

  test('a past month keeps the target it had, when the costs change later', async () => {
    const d = withRates();
    setNow(new Date('2026-09-20T09:00:00+08:00'));
    await adminSetFundingCosts(d, op, { items: [{ name: '雲端', amount: 200, currency: 'TWD', per: 'month' }] });
    setNow(new Date('2026-10-06T09:00:00+08:00'));
    await adminSetFundingCosts(d, op, { items: [{ name: '雲端', amount: 400, currency: 'TWD', per: 'month' }] });
    const back = await adminFunding(d, op, {});
    assert.deepEqual(back.months, [
      { month: '2026-10', received: 0, target: 400 },
      { month: '2026-09', received: 0, target: 200 },
    ]);
  });
});

describe('a one-time cost is shown, and in the target, in the month it was paid', () => {
  const server = { name: '伺服器', amount: 300, currency: 'TWD', per: 'month' };
  const play = { name: 'Google Play 註冊費', amount: 828, currency: 'TWD', per: 'once', paidMonth: '2026-10' };
  const serverLine = { name: '伺服器', perMonth: 300, per: 'month' };
  const playNames = {
    'zh-Hans': 'Google Play 注册费', en: 'Google Play registration fee', ja: 'Google Play 登録料', ko: 'Google Play 등록비',
    it: 'Quota di registrazione Google Play', de: 'Google Play-Registrierungsgebühr', es: 'Cuota de registro de Google Play', 'pt-PT': 'Taxa de inscrição no Google Play',
  };
  const playLine = { name: 'Google Play 註冊費', names: playNames, perMonth: 828, per: 'once' };
  const save = (items: object[], d = withRates()) => adminSetFundingCosts(d, op, { items });

  test('this month\'s: the whole amount, where the operator put it in the list', async () => {
    await save([play, server, { name: '美金', amount: 25, currency: 'USD', per: 'once', paidMonth: '2026-10' }]);
    const f = await funding();
    assert.deepEqual(f?.costs, [playLine, serverLine, { name: '美金', perMonth: 800, per: 'once' }]);
    assert.equal(f?.target, 1928);
  });

  test('not a past month\'s, a later one\'s, or one with no month', async () => {
    const { paidMonth: _, ...undated } = play;
    await save([server, { ...play, paidMonth: '2026-09' }, { ...play, paidMonth: '2026-11' }, undated]);
    const f = await funding();
    assert.deepEqual(f?.costs, [serverLine]);
    assert.equal(f?.target, 300);
  });

  test('the next month the daily run takes it off; the month it was in keeps its target', async () => {
    await save([server, play]);
    setNow(new Date('2026-11-01T00:10:00+08:00'));
    await publishFunding(withRates());
    const f = await funding();
    assert.deepEqual(f?.costs, [serverLine]);
    assert.equal(f?.target, 300);
    assert.deepEqual((await adminFunding(withRates(), op, {})).months, [
      { month: '2026-11', received: 0, target: 300 },
      { month: '2026-10', received: 0, target: 1128 },
    ]);
  });

  test('the next month without a rate, it is still taken off the lines last published', async () => {
    const usd = { name: '美金', amount: 10, currency: 'USD', per: 'month' };
    await save([usd, play]);
    setNow(new Date('2026-11-01T00:10:00+08:00'));
    await publishFunding(deps, {});
    assert.deepEqual((await funding())?.costs, [{ name: '美金', perMonth: 320, per: 'month' }]);
  });

  test('spent once: the balance is the same as before it was shown', async () => {
    await db.doc('fundingMonths/2026-10').set({ received: 2000 });
    await save([server, play]);
    const f = await funding();
    // 2,000 - 300 - 828 = 872, to the ten
    assert.deepEqual([f?.balance, f?.spentSince, f?.receivedSince], [870, 1130, 2000]);
  });

  test('how many months the money lasts goes by the standing costs only', async () => {
    await db.doc('fundingMonths/2026-10').set({ received: 2100 });
    await save([server, play]);
    const f = await funding();
    // 2,100 - 1,128 = 972 over: three more months of 300, not none of 1,128
    assert.equal(f?.monthsLeft, 3);
    // 2,100 - 1,128 = 970: 970 ÷ 300
    assert.equal(f?.balanceMonths, 3);
  });
});

const apple: AppleVerifier = { notification: async (s) => JSON.parse(s), transaction: async (s) => JSON.parse(s) };
const charge = (tx: Record<string, unknown>) => ({
  signedPayload: JSON.stringify({ notificationType: 'ONE_TIME_CHARGE', signedTransactionInfo: JSON.stringify(tx) }),
});

describe('the daily refresh', () => {
  test('a new month starts from the surplus, with the same costs', async () => {
    const d = withRates();
    await adminSetFundingCosts(d, op, { items: [{ name: '雲端', amount: 100, currency: 'TWD', per: 'month' }] });
    await appStoreNotification(d, apple, charge({ transactionId: '1', price: 350_000, currency: 'TWD', storefront: 'TWN', purchaseDate: Date.parse('2026-10-06T08:00:00+08:00') })); // NT$283 net
    setNow(new Date('2026-11-01T00:05:00+08:00'));
    await publishFunding(d);
    const f = await funding();
    assert.deepEqual({ month: f?.month, target: f?.target, received: f?.received, carried: f?.carried, monthsLeft: f?.monthsLeft }, { month: '2026-11', target: 100, received: 0, carried: 183, monthsLeft: 0 });
  });

  test('without a fresh rate, yesterday\'s is used', async () => {
    const d = withRates();
    await adminSetFundingCosts(d, op, { items: [{ name: 'x', amount: 10, currency: 'USD', per: 'month' }] });
    setNow(new Date('2026-10-09T09:00:00+08:00'));
    await publishFunding({ ...deps, fetch: fakeFetch().fetch });
    assert.equal((await funding())?.target, 320);
  });

  test('with no rate at all, the costs everyone sees stay as they were', async () => {
    const d = withRates();
    await adminSetFundingCosts(d, op, { items: [{ name: 'x', amount: 10, currency: 'USD', per: 'month' }] });
    await publishFunding(d, {});
    const f = await funding();
    assert.equal(f?.target, 320);
    assert.deepEqual(f?.costs, [{ name: 'x', perMonth: 320, per: 'month' }]);
  });
});

describe('the ledger: every payment, whoever it came through', () => {
  const payment = (over: Partial<Payment> = {}): Payment => ({
    id: 'ecpay_M1',
    store: 'ecpay',
    productId: 'web_once',
    amount: 500,
    currency: 'TWD',
    at: new Date('2026-10-06T08:00:00+08:00'),
    ...over,
  });
  const month = async (m = '2026-10') => (await db.doc(`fundingMonths/${m}`).get()).get('received');

  test('a payment sent twice counts once', async () => {
    const d = withRates();
    await recordPayment(d, payment());
    await recordPayment(d, payment());
    assert.equal(await month(), 500);
    assert.equal((await funding())?.received, 500);
  });

  test('foreign money counts in NT$ at the day\'s rate, rounded to the dollar', async () => {
    await recordPayment(withRates(), payment({ id: 'apple_1', store: 'apple', amount: 9.99, currency: 'USD' }));
    assert.equal(await month(), 320); // 9.99 ÷ 0.03125 = 319.68
    const kept = (await db.doc('fundingPayments/apple_1').get()).data();
    assert.deepEqual({ ...kept, at: undefined }, {
      store: 'apple', productId: 'web_once', amount: 9.99, currency: 'USD', amountTwd: 320, refundedTwd: 0, month: '2026-10', at: undefined,
    });
  });

  test('a currency without a rate is refused, so the store sends it again', async () => {
    await assert.rejects(recordPayment(withRates(), payment({ currency: 'JPY' })), /No exchange rate for JPY/);
    assert.equal(await month(), undefined);
  });

  test('counted in the month it was paid (UTC+8), not the month it arrived', async () => {
    await recordPayment(withRates(), payment({ at: new Date('2026-09-30T23:30:00+08:00') }));
    assert.equal(await month('2026-09'), 500);
    assert.equal(await month('2026-10'), undefined);
  });

  test('refunded after the payment: taken off its month, once', async () => {
    const d = withRates();
    await recordPayment(d, payment());
    await setRefund(d, 'ecpay_M1', 'ecpay', 1);
    await setRefund(d, 'ecpay_M1', 'ecpay', 1);
    assert.equal(await month(), 0);
    await setRefund(d, 'ecpay_M1', 'ecpay', 0);
    assert.equal(await month(), 500, 'a reversed refund puts it back');
  });

  test('a partial refund takes off its share', async () => {
    const d = withRates();
    await recordPayment(d, payment());
    await setRefund(d, 'ecpay_M1', 'ecpay', 0.4);
    assert.equal(await month(), 300);
  });

  test('the operator sees each payment, newest first: what, through which store, when, and any refund; not a refund still waiting for its payment', async () => {
    const d = withRates();
    await recordPayment(d, payment());
    await recordPayment(d, payment({ id: 'apple_1', store: 'apple', productId: 'supporter_monthly', amount: 9.99, currency: 'USD', at: new Date('2026-10-07T10:00:00+08:00') }));
    await setRefund(d, 'ecpay_M1', 'ecpay', 1);
    await setRefund(d, 'google_9', 'google', 1);
    const back = await adminFunding(d, op, {});
    assert.deepEqual(back.payments, [
      { store: 'apple', productId: 'supporter_monthly', amount: 9.99, currency: 'USD', amountTwd: 320, refundedTwd: 0, month: '2026-10', at: Date.parse('2026-10-07T10:00:00+08:00') },
      { store: 'ecpay', productId: 'web_once', amount: 500, currency: 'TWD', amountTwd: 500, refundedTwd: 500, month: '2026-10', at: Date.parse('2026-10-06T08:00:00+08:00') },
    ]);
  });

  test('refunded before the payment arrives: the payment never counts', async () => {
    const d = withRates();
    await setRefund(d, 'ecpay_M1', 'ecpay', 1);
    assert.equal(await month(), undefined);
    await recordPayment(d, payment());
    assert.equal(await month(), 0);
    assert.equal((await db.doc('fundingPayments/ecpay_M1').get()).get('refundedTwd'), 500);
  });
});
