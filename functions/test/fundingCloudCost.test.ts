import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';

import { adminFunding, adminSetFundingCosts, ledger, publishFunding } from '../src/funding.js';
import { funding, op, withRates } from './fundingFixtures.js';
import { clearFirestore, db, setNow } from './support.js';

beforeEach(async () => {
  await clearFirestore();
  setNow(new Date('2027-05-06T09:00:00+08:00'));
});

const domain = { name: '網域', amount: 600, currency: 'TWD', per: 'year' };
const domainLine = {
  name: '網域',
  names: { 'zh-Hans': '域名', en: 'Domain name', ja: 'ドメイン', ko: '도메인', it: 'Dominio', de: 'Domain', es: 'Dominio', 'pt-PT': 'Domínio' },
  perMonth: 50,
  per: 'year',
};
const googleLine = (perMonth: number) => ({
  name: 'Google 雲端',
  names: {
    'zh-Hans': 'Google 云端',
    en: 'Google Cloud',
    ja: 'Google Cloud',
    ko: 'Google Cloud',
    it: 'Google Cloud',
    de: 'Google Cloud',
    es: 'Google Cloud',
    'pt-PT': 'Google Cloud',
  },
  perMonth,
  per: 'month',
  cloud: true,
});

/** Publishes with each month's cloud spending as given; returns what everyone sees. */
async function publish(cloud: Record<string, number>) {
  for (const [month, cloudSpent] of Object.entries(cloud)) {
    await db.doc(`fundingMonths/${month}`).set({ cloudSpent }, { merge: true });
  }
  await adminSetFundingCosts(withRates(), op, { items: [domain] });
  return (await funding())!;
}

describe('the cloud in the monthly target', () => {
  test('its own line, the average of the three months before this one, in the target', async () => {
    // Jan is the fourth back, May is this month: (200 + 300 + 401) ÷ 3 = 300.33
    const f = await publish({ '2027-01': 9000, '2027-02': 200, '2027-03': 300, '2027-04': 401, '2027-05': 7 });
    assert.deepEqual(f.costs, [domainLine, googleLine(300)]);
    assert.equal(f.target, 350);
  });

  test('months at 0 (the trial credit) or with no figure do not pull the average down, across the year', async () => {
    setNow(new Date('2027-02-01T00:05:00+08:00'));
    const f = await publish({ '2026-11': 0, '2026-12': 0, '2027-01': 300 });
    assert.deepEqual(f.costs, [domainLine, googleLine(300)]);
  });

  test('a figure older than three months is not carried along', async () => {
    const f = await publish({ '2027-01': 240, '2027-02': 0, '2027-03': 0, '2027-04': 0 });
    assert.deepEqual(f.costs, [domainLine]);
    assert.equal(f.target, 50);
  });

  test('none of the three above 0: this month so far', async () => {
    const f = await publish({ '2027-04': 0, '2027-05': 120 });
    assert.deepEqual(f.costs, [domainLine, googleLine(120)]);
    assert.equal(f.target, 170);
  });

  test('nothing, or what rounds to 0: no line', async () => {
    for (const cloud of [{}, { '2027-04': 0, '2027-05': 0 }, { '2027-05': 0.4 }] as Record<string, number>[]) {
      await clearFirestore();
      const f = await publish(cloud);
      assert.deepEqual(f.costs, [domainLine]);
      assert.equal(f.target, 50);
    }
  });

  test('a past month keeps the target it had', async () => {
    await publish({ '2027-04': 200 });
    setNow(new Date('2027-06-06T09:00:00+08:00'));
    await publish({ '2027-04': 800 });
    const { months } = await adminFunding(withRates(), op, {});
    assert.equal(months.find((m) => m.month === '2027-05')?.target, 250);
    assert.equal(months.find((m) => m.month === '2027-06')?.target, 850);
  });

  test('the line is not an operator\'s item, and the cloud is spent once', async () => {
    await db.doc('fundingMonths/2027-04').set({ received: 5000 }, { merge: true });
    await publish({ '2027-04': 300 });
    await publishFunding(withRates());
    assert.deepEqual((await adminFunding(withRates(), op, {})).costs, [{ ...domain, names: domainLine.names }]);
    // 5,000 - 300 (cloud) - 50 × 8 months of the domain (Oct to May)
    assert.equal((await funding())?.balance, 4300);
  });

  test('without a rate, the lines and the target stay as they were, and still add up', async () => {
    const d = withRates();
    await db.doc('fundingMonths/2027-04').set({ cloudSpent: 300 });
    await adminSetFundingCosts(d, op, { items: [{ name: 'x', amount: 10, currency: 'USD', per: 'month' }] });
    await db.doc('fundingMonths/2027-04').set({ cloudSpent: 900 });
    await publishFunding(d, {});
    const f = (await funding())!;
    assert.deepEqual(f.costs, [{ name: 'x', perMonth: 320, per: 'month' }, googleLine(300)]);
    assert.equal(f.target, 620);
  });

  test('how far a surplus goes uses the cloud figure of the target', () => {
    const m = (month: string, received: number, cloud: number) => ({ month, received, target: 0, cloud });
    const months = [m('2027-02', 2000, 300), m('2027-03', 0, 0), m('2027-04', 0, 0)];
    // 1,700 ÷ 300, not ÷ 100
    assert.equal(ledger(months, [], {}, '2027-05')?.balanceMonths, 5);
    // by June, February is four back: nothing to measure by
    assert.equal(ledger(months, [], {}, '2027-06')?.balanceMonths, 0);
  });
});
