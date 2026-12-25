import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';

import { recognizeRoster, type Gemini } from '../src/photo.js';
import { bombPdf, pdf } from './pdfFixtures.js';
import { caller, clearFirestore, db, deps, rejectsWith, seedChurch } from './support.js';

/**
 * What opening a PDF may take of the instance's memory (#270b). In a file of
 * its own, so a process of its own: macOS goes on counting memory given back,
 * which would have the tests after these refused (Linux, where the functions
 * run, does not).
 */

const gemini: Gemini = async () => ({ rows: [], inputTokens: 1, outputTokens: 1 });
const file = (bytes: Buffer) => ({ mimeType: 'application/pdf', data: bytes.toString('base64') });
const recognize = (images: unknown[]) =>
  recognizeRoster({ ...deps, gemini }, caller('editor'), { churchId: 'C1', serviceType: 'sunday', images });
const counted = async () => (await db.doc('churches/C1/usage/2026-10').get()).get('photos') ?? 0;
const refused = async (bytes: Buffer) => {
  const err = await rejectsWith(recognize([file(bytes)]), 'unknown');
  assert.equal((err as { details: { detail: string } }).details.detail, 'unopenable');
  assert.equal(await counted(), 0);
};

describe("a PDF and the instance's memory", () => {
  beforeEach(async () => {
    await clearFirestore();
    await seedChurch('C1', { editor: 'admin' });
    await db.doc('churches/C1/settings/services').set({ services: [{ id: 'sunday', name: '主日崇拜' }], ids: ['sunday'] });
  });

  // Before the bomb, whose memory macOS would go on counting.
  test('an instance that has grown over many calls still opens an ordinary one', async () => {
    const held = Buffer.alloc(400 * 1024 * 1024, 1);
    await recognize([file(pdf(1))]);
    assert.equal(await counted(), 1);
    assert.ok(held.length);
  });

  test('one that takes too much to open is given up on, and the instance goes on answering', { timeout: 60_000 }, async () => {
    const bytes = bombPdf();
    const from = performance.now();
    await refused(bytes);
    assert.ok(performance.now() - from < 10_000, `answered after ${Math.round(performance.now() - from)} ms`);
    await recognize([{ mimeType: 'image/jpeg', data: Buffer.from('jpeg').toString('base64') }]);
    assert.equal(await counted(), 1);
  });

  test('none is opened on an instance already close to its memory', async () => {
    const held = Buffer.alloc(770 * 1024 * 1024, 1);
    await refused(pdf(1));
    assert.ok(held.length);
  });
});
