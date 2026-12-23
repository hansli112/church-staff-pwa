import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';

import { adminFunding, adminSetFundingCosts, ledger, publishFunding, type CostItem } from '../src/funding.js';
import { RATES, funding, op, withRates } from './fundingFixtures.js';
import { clearFirestore, db, deps, rejectsWith, setNow } from './support.js';

beforeEach(async () => {
  await clearFirestore();
  setNow(new Date('2026-10-06T09:00:00+08:00'));
});

describe('the balance since the start: everything received less everything spent', () => {
  const m = (month: string, received: number, cloud?: number) => ({
    month,
    received,
    target: 0,
    ...(cloud === undefined ? {} : { cloud }),
  });
  const rates = RATES.rates;
  const item = (over: Partial<CostItem>): CostItem => ({ name: 'x', amount: 100, currency: 'TWD', per: 'month', ...over });
  const balance = (...args: Parameters<typeof ledger>) => ledger(...args)?.balance;
  const months = (...args: Parameters<typeof ledger>) => ledger(...args)?.balanceMonths;

  test('short: what is missing, to the ten', () => {
    // 775 - 2000 = -1225
    assert.equal(balance([m('2026-10', 500, 1000), m('2026-11', 275, 1000)], [], rates, '2026-11'), -1230);
  });

  test('within NT$100 either way counts as even', () => {
    assert.equal(balance([m('2026-10', 1050, 1000)], [], rates, '2026-10'), 0);
    assert.equal(balance([m('2026-10', 950, 1000)], [], rates, '2026-10'), 0);
    assert.equal(balance([m('2026-10', 900, 1000)], [], rates, '2026-10'), -100);
    assert.equal(balance([m('2026-10', 1100, 1000)], [], rates, '2026-10'), 100);
  });

  test('months before the start do not count', () => {
    assert.equal(balance([m('2026-09', 9999, 9999), m('2026-10', 300, 100)], [], rates, '2026-10'), 200);
  });

  test('a month with no cloud figure counts as no cloud spending, not an error', () => {
    assert.equal(balance([m('2026-10', 500)], [], rates, '2026-10'), 500);
  });

  test('a monthly cost counts every month from the start to this one, this month included', () => {
    assert.equal(balance([m('2026-10', 0)], [item({ amount: 630 })], rates, '2026-12'), -1890);
  });

  test('a monthly cost can start later: from its month on, and not counted as spending before then', () => {
    const claude = item({ amount: 630, paidMonth: '2026-11' });
    assert.equal(balance([m('2026-10', 1000)], [claude], rates, '2026-10'), 1000);
    assert.equal(balance([m('2026-10', 1000)], [claude], rates, '2026-11'), 370);
    assert.equal(balance([m('2026-10', 1000)], [claude], rates, '2026-12'), -260);
    // a start before the first month is the first month
    assert.equal(balance([m('2026-10', 0)], [item({ amount: 630, paidMonth: '2026-05' })], rates, '2026-10'), -630);
    // and it is not in an average month until it has started
    assert.equal(months([m('2026-10', 1000, 100)], [claude], rates, '2026-10'), 9); // 900 ÷ 100
    assert.equal(months([m('2026-10', 1000, 100), m('2026-11', 1000, 100)], [claude], rates, '2026-11'), 1); // (2000 - 200 - 630) ÷ (100 + 630)
  });

  test('a one-time cost counts once, in the month it was paid; paid before the start, in the start month', () => {
    const items = [
      item({ per: 'once', amount: 800, paidMonth: '2026-03' }),
      item({ per: 'once', amount: 200, paidMonth: '2026-12' }),
      item({ per: 'once', amount: 50 }),
    ];
    assert.equal(balance([m('2026-10', 0)], items, rates, '2026-11'), -850);
    assert.equal(balance([m('2026-10', 0)], items, rates, '2026-12'), -1050);
  });

  test('a yearly cost is spread: a twelfth for every month from its first one, this month included', () => {
    const apple = item({ per: 'year', amount: 3000 });
    assert.equal(balance([m('2026-10', 0)], [apple], rates, '2026-10'), -250);
    assert.equal(balance([m('2026-10', 0)], [apple], rates, '2026-12'), -750);
  });

  test('a yearly cost over twelve months comes to the year, then goes on at a twelfth a month', () => {
    const old = item({ per: 'year', amount: 600 });
    assert.equal(balance([m('2026-10', 0)], [old], rates, '2027-08'), -550);
    assert.equal(balance([m('2026-10', 0)], [old], rates, '2027-09'), -600);
    assert.equal(balance([m('2026-10', 0)], [old], rates, '2027-10'), -650);
    // paid before the start: counted from the start, not for the months before it
    const apple = item({ per: 'year', amount: 3000, paidMonth: '2026-03' });
    assert.equal(balance([m('2026-10', 0)], [apple], rates, '2027-02'), -1250);
  });

  test('a yearly cost paid later counts from its month on, and not at all before it', () => {
    const later = item({ per: 'year', amount: 1200, paidMonth: '2026-12' });
    assert.equal(balance([m('2026-10', 500)], [later], rates, '2026-11'), 500);
    assert.equal(balance([m('2026-10', 500)], [later], rates, '2026-12'), 400);
    assert.equal(balance([m('2026-10', 500)], [later], rates, '2027-01'), 300);
  });

  test('a prod-like set: the yearly costs are spread, the balance is the shortfall of the spread', () => {
    const items = [
      item({ amount: 33 }),
      item({ per: 'year', amount: 3400 }),
      item({ per: 'year', amount: 825 }),
      item({ per: 'year', amount: 396 }),
      item({ amount: 630, paidMonth: '2026-11' }),
    ];
    const all = [m('2026-10', 0), m('2026-11', 893), m('2026-12', 394)];
    // 99 + 850 + 206.25 + 99 + 1,260 = 2,514.25; received 1,287
    assert.equal(balance(all, items, rates, '2026-12'), -1230);
  });

  test('US dollars at today\'s rate; no rate, no balance', () => {
    const usd = item({ currency: 'USD', amount: 10 });
    assert.equal(balance([m('2026-10', 0)], [usd], rates, '2026-10'), -320);
    assert.equal(ledger([m('2026-10', 0)], [usd], {}, '2026-10'), null);
  });

  test('how far a surplus goes: an average month is the full months\' cloud, the monthly costs and a twelfth of the yearly ones', () => {
    const all = [m('2026-09', 0, 9999), m('2026-10', 0, 300), m('2026-11', 100_000, 500), m('2026-12', 0, 50)];
    const items = [
      item({ amount: 630 }),
      item({ per: 'year', amount: 1200, paidMonth: '2026-10' }),
      item({ per: 'once', amount: 99_999, paidMonth: '2027-01' }),
    ];
    const l = ledger(all, items, rates, '2026-12');
    // spent: cloud 850, 630 × 3, 100 × 3 of the year's 1,200
    assert.equal(l?.balance, 100_000 - 850 - 1890 - 300);
    // a month: cloud (300 + 500) ÷ 2 = 400, 630, 1,200 ÷ 12 = 100: 1,130; the one-time cost is not in it
    assert.equal(l?.balanceMonths, Math.floor(96_960 / 1130));
  });

  test('the cloud average takes the last three full months only', () => {
    const all = [m('2026-10', 99_999, 3000), m('2026-11', 0, 300), m('2026-12', 0, 300), m('2027-01', 0, 300), m('2027-02', 0, 0)];
    // average of Nov, Dec, Jan: 300; Oct's 3,000 is out
    assert.equal(months(all, [], rates, '2027-02'), Math.floor((99_999 - 3900) / 300));
  });

  test('only full months with a cloud figure count for the average; none yet, this month so far', () => {
    // October has no figure: not a 0
    assert.equal(months([m('2026-10', 5000), m('2026-11', 0, 200)], [], rates, '2026-11'), 24);
    assert.equal(months([m('2026-10', 5000, 100)], [], rates, '2026-10'), 49);
  });

  test('under a month, or nothing spent to measure by: no months', () => {
    assert.equal(months([m('2026-10', 1400, 1000)], [], rates, '2026-10'), 0);
    assert.equal(months([m('2026-10', 500)], [], rates, '2026-10'), 0);
  });
});

describe('what everyone sees of the balance', () => {
  test('publishing also sets what was spent and received since the start, to the ten, so spent less received is the balance', async () => {
    const d = withRates();
    await db.doc('fundingMonths/2026-10').set({ received: 5004, cloud: { b1: { amount: 1003 } } });
    await adminSetFundingCosts(d, op, { items: [{ name: 'Claude', amount: 1000, currency: 'TWD', per: 'month' }] });
    const f = await funding();
    assert.deepEqual(
      { spentSince: f?.spentSince, receivedSince: f?.receivedSince, balance: f?.balance },
      { spentSince: 2000, receivedSince: 5000, balance: 3000 },
    );
  });

  test('publishing sets the balance and the months it covers, beside the old summary fields', async () => {
    const d = withRates();
    await db.doc('fundingMonths/2026-10').set({ received: 5000, cloud: { b1: { amount: 1000 } } });
    await adminSetFundingCosts(d, op, { items: [{ name: 'Claude', amount: 1000, currency: 'TWD', per: 'month' }] });
    const f = await funding();
    // 5000 - 1000 (cloud) - 1000 (Claude) = 3000; a month costs 2000, which is also the target
    assert.deepEqual(
      { balance: f?.balance, balanceMonths: f?.balanceMonths, monthsLeft: f?.monthsLeft, carried: f?.carried },
      { balance: 3000, balanceMonths: 1, monthsLeft: 1, carried: 0 },
    );
  });

  test('cloud spending put in by hand (cloudSpent) counts when there is no budget notice for that month', async () => {
    const d = withRates();
    await db.doc('fundingMonths/2026-10').set({ received: 500, cloudSpent: 700 });
    await adminSetFundingCosts(d, op, { items: [] });
    assert.equal((await funding())?.balance, -200);
  });

  test('without a rate for a dollar cost, the balance stays as it was', async () => {
    const d = withRates();
    await adminSetFundingCosts(d, op, { items: [{ name: 'x', amount: 10, currency: 'USD', per: 'month' }] });
    assert.equal((await funding())?.balance, -320);
    await publishFunding(d, {});
    assert.equal((await funding())?.balance, -320);
  });

  test('a one-time cost of this month is in the target and the list, and spent once', async () => {
    const d = withRates();
    await adminSetFundingCosts(d, op, {
      items: [
        { name: '雲端', amount: 300, currency: 'TWD', per: 'month' },
        { name: 'Play', amount: 800, currency: 'TWD', per: 'once', paidMonth: '2026-10' },
      ],
    });
    const f = await funding();
    assert.equal(f?.target, 1100);
    assert.deepEqual(f?.costs, [
      { name: '雲端', perMonth: 300, per: 'month' },
      { name: 'Play', perMonth: 800, per: 'once' },
    ]);
    assert.deepEqual((await adminFunding(d, op, {})).costs[1], {
      name: 'Play',
      amount: 800,
      currency: 'TWD',
      per: 'once',
      paidMonth: '2026-10',
    });
    assert.equal(f?.balance, -1100);
  });

  test('a monthly cost saved with a start month keeps it, and is not spent before then', async () => {
    const d = withRates();
    const claude = { name: 'Claude', amount: 630, currency: 'TWD', per: 'month', paidMonth: '2026-11' };
    await adminSetFundingCosts(d, op, { items: [claude] });
    assert.deepEqual((await adminFunding(d, op, {})).costs, [claude]);
    assert.equal((await funding())?.balance, 0, 'October has no Claude');
    setNow(new Date('2026-11-06T09:00:00+08:00'));
    await publishFunding(d);
    assert.equal((await funding())?.balance, -630);
  });

  test('a paid month must be YYYY-MM; one-time and yearly costs saved without one are accepted', async () => {
    for (const paidMonth of ['2026-13', '202610', 5]) {
      await rejectsWith(
        adminSetFundingCosts(deps, op, { items: [{ name: 'x', amount: 1, currency: 'TWD', per: 'once', paidMonth }] }),
        'unknown',
      );
    }
    await adminSetFundingCosts(withRates(), op, { items: [{ name: 'x', amount: 1, currency: 'TWD', per: 'year' }] });
  });
});
