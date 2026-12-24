import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';

import { logger } from 'firebase-functions/v2';

import { budgetNotification } from '../src/fundingCloud.js';
import { funding, withRates } from './fundingFixtures.js';
import { clearFirestore, db, setNow } from './support.js';

beforeEach(async () => {
  await clearFirestore();
  setNow(new Date('2026-12-06T09:00:00+08:00'));
});

const body = (over: Record<string, unknown> = {}) => ({
  budgetDisplayName: 'prod',
  costAmount: 1234.4,
  // Pacific midnight: the start of the billing month
  costIntervalStart: '2026-12-01T08:00:00Z',
  budgetAmount: 1000,
  currencyCode: 'TWD',
  ...over,
});
const send = (data: unknown, budgetId = 'de72f49d-779b-4945-a127-4d6ce8def0bb', at = '2026-12-06T01:00:00Z') =>
  budgetNotification(withRates(), data, { budgetId }, new Date(at));
const month = async (m = '2026-12') => (await db.doc(`fundingMonths/${m}`).get()).data();

describe('cloud costs from the budgets', () => {
  test('the month\'s spend so far is kept for the budget, in whole NT$', async () => {
    await send(body());
    const d = await month();
    assert.equal(d?.cloudSpent, 1234);
    assert.equal(d?.cloud['de72f49d-779b-4945-a127-4d6ce8def0bb'].amount, 1234);
  });

  test('a later notice replaces the budget\'s figure, which can go down', async () => {
    await send(body(), 'b1', '2026-12-06T01:00:00Z');
    await send(body({ costAmount: 1000 }), 'b1', '2026-12-06T05:00:00Z');
    assert.equal((await month())?.cloudSpent, 1000);
  });

  test('a notice that arrives late does not replace a newer one', async () => {
    await send(body({ costAmount: 900 }), 'b1', '2026-12-06T05:00:00Z');
    await send(body({ costAmount: 800 }), 'b1', '2026-12-06T01:00:00Z');
    assert.equal((await month())?.cloudSpent, 900);
  });

  test('prod and dev add up', async () => {
    await send(body({ costAmount: 900 }), 'prod');
    await send(body({ costAmount: 120 }), 'dev');
    assert.equal((await month())?.cloudSpent, 1020);
  });

  test('goes to the month it started in (UTC+8), and the summary shows the balance', async () => {
    await send(body({ costIntervalStart: '2026-11-01T07:00:00Z', costAmount: 700 }));
    assert.equal((await month('2026-11'))?.cloudSpent, 700);
    assert.equal((await month('2026-12'))?.cloudSpent, undefined);
    assert.equal(typeof (await funding())?.balance, 'number');
  });

  test('a newer negative notice (credits booked first) takes that budget to 0', async () => {
    await send(body({ costAmount: 900 }), 'prod', '2026-12-06T01:00:00Z');
    await send(body({ costAmount: 120 }), 'dev', '2026-12-06T01:00:00Z');
    await send(body({ costAmount: -5 }), 'prod', '2026-12-06T05:00:00Z');
    const d = await month();
    assert.equal(d?.cloud.prod.amount, 0);
    assert.equal(d?.cloud.dev.amount, 120);
    assert.equal(d?.cloudSpent, 120);
  });

  test('a small negative figure is kept as 0, not -0', async () => {
    await send(body({ costAmount: -0.3 }), 'b1');
    const d = await month();
    assert.equal(d?.cloud.b1.amount, 0);
    assert.equal(d?.cloudSpent, 0);
  });

  test('a notice that cannot be used is logged with the figure it came with', async (t) => {
    const error = t.mock.method(logger, 'error', () => {});
    await send(body({ costAmount: 'a lot' }));
    await send(body({ currencyCode: 'USD', costAmount: 7.5 }));
    assert.deepEqual(
      error.mock.calls.map((c) => (c.arguments[1] as { costAmount?: unknown }).costAmount),
      ['a lot', 7.5],
    );
  });

  test('not NT dollars, no figure or no budget: logged and left out, without throwing', async () => {
    await send(body({ currencyCode: 'USD' }));
    await send(body({ costAmount: 'a lot' }));
    await send(body({ costIntervalStart: 'yesterday' }));
    await send(null);
    await send('plain text');
    await budgetNotification(withRates(), body(), {}, new Date());
    assert.equal(await month(), undefined);
    assert.equal(await funding(), undefined);
  });
});
