import assert from 'node:assert/strict';
import { afterEach, beforeEach, describe, test, type TestContext } from 'node:test';

import {
  buildPrompt,
  DEFAULT_MODELS,
  geminiClient,
  geminiModels,
  MAX_OFFICE_BYTES,
  MAX_PDF_BYTES,
  MAX_PDF_PAGES,
  photoPrompt,
  photoQuota,
  PHOTOS_PER_MONTH,
  recognizeRoster,
  type Gemini,
  type GeminiImage,
} from '../src/photo.js';
import { DOC, doc, DOCX, docx, lockedOffice, ole, XLS, xls, XLSX, unzip, word, xlsx, zip } from './officeFixtures.js';
import { compressedPdf, lockedPdf, pdf, restrictedPdf, slowPdf } from './pdfFixtures.js';
import { LANGUAGES, words } from '../src/languages.js';
import { caller, clearFirestore, db, deps, rejectsWith, seedChurch, setNow } from './support.js';

const image = { mimeType: 'image/jpeg', data: Buffer.from('jpeg').toString('base64') };
const ok: Gemini = async () => ({ rows: [{ date: '2026-10-04', duties: [] }], inputTokens: 2000, outputTokens: 3000 });

async function church() {
  await seedChurch('C1', { pastor: 'admin', editor: 'staff', staff: 'staff' });
  await seedChurch('C2', { other: 'admin' });
  await db.doc('churches/C1/members/editor').update({ groups: ['roster-editors'], zoneTypes: ['sunday'] });
  await db.doc('churches/C1/settings/services').set({
    services: [{ id: 'sunday', name: '主日崇拜', duties: ['司會', '司琴'], events: [{ name: '聖餐', color: 0 }] }],
    ids: ['sunday'],
  });
}

describe('recognizeRoster', () => {
  beforeEach(clearFirestore);
  test('an editor of the service gets rows back and one photo is counted', async () => {
    await church();
    let prompt = '';
    const gemini: Gemini = async (p) => {
      prompt = p;
      return ok(p, []);
    };
    const r = await recognizeRoster({ ...deps, gemini }, caller('editor'), {
      churchId: 'C1',
      serviceType: 'sunday',
      images: [image],
    });
    assert.equal(r.rows.length, 1);
    assert.deepEqual(r.calendarEvents, []);
    assert.equal(r.remaining, PHOTOS_PER_MONTH - 1);
    assert.match(prompt, /- 司會\n- 司琴/);
    for (const n of ['pastor', 'editor', 'staff']) assert.ok(prompt.includes(n), n);
    const budget = await db.doc('platform/photoBudget_2026-10').get();
    assert.ok(budget.get('costUsd') > 0);
  });

  test("the month's spend is counted at Gemini's price from 2027", async () => {
    await church();
    const gemini: Gemini = async () => ({ rows: [], inputTokens: 1_000_000, outputTokens: 1_000_000 });
    await recognizeRoster({ ...deps, gemini }, caller('editor'), { churchId: 'C1', serviceType: 'sunday', images: [image] });
    const budget = await db.doc('platform/photoBudget_2026-10').get();
    assert.equal(budget.get('costUsd'), 9); // USD 1.50 input + 7.50 output
  });

  /** A 200 reply of 1M tokens in and 1M out, USD 9, whose text is [text]. */
  const billed = (text: string, finishReason = 'STOP') =>
    Response.json({
      candidates: [{ content: { parts: [{ text }] }, finishReason }],
      usageMetadata: { promptTokenCount: 1_000_000, candidatesTokenCount: 600_000, thoughtsTokenCount: 400_000 },
    });

  /** The error is what the editor saw before; the spend is kept and the photo given back. */
  async function unreadableButBilled(models: string[]) {
    const gemini = geminiClient({ project: 'p1', accessToken: async () => 'token' }, models);
    const err = await rejectsWith(
      recognizeRoster({ ...deps, gemini }, caller('editor'), { churchId: 'C1', serviceType: 'sunday', images: [image] }),
      'unknown',
    );
    assert.equal((err as { code: string }).code, 'internal');
    assert.equal((err as { details: { detail: string } }).details.detail, 'unparseable');
    const budget = await db.doc('platform/photoBudget_2026-10').get();
    assert.equal(budget.get('costUsd'), 9);
    assert.equal((await db.doc('churches/C1/usage/2026-10').get()).get('photos'), 0);
  }

  test('a reply that is not JSON is still spent', async (t) => {
    await church();
    t.mock.method(globalThis, 'fetch', async () => billed('這張照片看不清楚'));
    await unreadableButBilled(['gemini-x']);
  });

  test("a reply cut short is still spent, the fallback model's too", async (t) => {
    await church();
    const replies = [new Response('busy', { status: 429 }), billed('{"rows":[{"date":"2026-10', 'MAX_TOKENS')];
    const fetch = t.mock.method(globalThis, 'fetch', async () => replies.shift()!);
    await unreadableButBilled(['gemini-x', 'gemini-y']);
    assert.match(String(fetch.mock.calls[1].arguments[0]), /gemini-y/);
  });

  test('a reply without rows is still spent', async (t) => {
    await church();
    t.mock.method(globalThis, 'fetch', async () => billed('{}'));
    await unreadableButBilled(['gemini-x']);
  });

  test('an answer that cannot be read and the next that can are both spent, for one photo', async (t) => {
    await church();
    const replies = [billed('看不清楚'), billed('{"rows":[]}')];
    t.mock.method(globalThis, 'fetch', async () => replies.shift()!);
    t.mock.method(console, 'warn', () => {});
    const gemini = geminiClient({ project: 'p1', accessToken: async () => 'token' }, ['gemini-x', 'gemini-y']);
    const r = await recognizeRoster({ ...deps, gemini }, caller('editor'), { churchId: 'C1', serviceType: 'sunday', images: [image] });
    assert.equal(r.remaining, PHOTOS_PER_MONTH - 1);
    assert.equal((await db.doc('platform/photoBudget_2026-10').get()).get('costUsd'), 18);
  });

  test('one that cannot be read is spent though the last model was only unavailable, and the photo given back', async (t) => {
    await church();
    const replies = [billed('看不清楚'), new Response('gone', { status: 404 })];
    t.mock.method(globalThis, 'fetch', async () => replies.shift()!);
    t.mock.method(console, 'warn', () => {});
    const gemini = geminiClient({ project: 'p1', accessToken: async () => 'token' }, ['gemini-x', 'gemini-y']);
    await rejectsWith(
      recognizeRoster({ ...deps, gemini }, caller('editor'), { churchId: 'C1', serviceType: 'sunday', images: [image] }),
      'unavailable',
    );
    assert.equal((await db.doc('platform/photoBudget_2026-10').get()).get('costUsd'), 9);
    assert.equal((await db.doc('churches/C1/usage/2026-10').get()).get('photos'), 0);
  });

  test('a spend that cannot be written is logged, and the editor still hears why', async (t) => {
    await church();
    const doc = db.doc.bind(db);
    t.mock.method(db, 'doc', (path: string) => {
      const ref = doc(path);
      if (path.startsWith('platform/')) {
        ref.set = async () => {
          throw new Error('firestore down');
        };
      }
      return ref;
    });
    t.mock.method(globalThis, 'fetch', async () => billed('這張照片看不清楚'));
    const warn = t.mock.method(console, 'warn', () => {});
    const gemini = geminiClient({ project: 'p1', accessToken: async () => 'token' }, ['gemini-x']);
    const err = await rejectsWith(
      recognizeRoster({ ...deps, gemini }, caller('editor'), { churchId: 'C1', serviceType: 'sunday', images: [image] }),
      'unknown',
    );
    assert.equal((err as { details: { detail: string } }).details.detail, 'unparseable');
    const logged = warn.mock.calls.map((c) => c.arguments.join(' ')).join('\n');
    assert.match(logged, /firestore down/);
    assert.doesNotMatch(logged, /看不清楚/, "the model's reply is never logged");
    assert.equal((await doc('churches/C1/usage/2026-10').get()).get('photos'), 0);
  });

  test('staff, editors of other services and other churches are refused', async () => {
    await church();
    const call = (uid: string, type = 'sunday', cid = 'C1') =>
      recognizeRoster({ ...deps, gemini: ok }, caller(uid), { churchId: cid, serviceType: type, images: [image] });
    await rejectsWith(call('staff'), 'permissionDenied');
    await rejectsWith(call('editor', 'youth'), 'permissionDenied');
    await rejectsWith(call('other'), 'permissionDenied');
  });

  test('nobody, admins neither, recognizes for a service the church never had', async () => {
    await church();
    await db.doc('churches/C1/members/editor').update({ zoneTypes: ['sunday', 'youth'] });
    const call = (uid: string) =>
      recognizeRoster({ ...deps, gemini: ok }, caller(uid), { churchId: 'C1', serviceType: 'youth', images: [image] });
    await rejectsWith(call('pastor'), 'permissionDenied');
    await rejectsWith(call('editor'), 'permissionDenied');
    assert.equal((await db.doc('churches/C1/usage/2026-10').get()).exists, false, 'no photo counted');
  });

  test('a closed church recognizes nothing', async () => {
    await church();
    await db.doc('churches/C1').update({ status: 'suspended' });
    await rejectsWith(
      recognizeRoster({ ...deps, gemini: ok }, caller('editor'), { churchId: 'C1', serviceType: 'sunday', images: [image] }),
      'churchClosed',
    );
  });

  test('the church limit and the platform budget stop it with a reason', async () => {
    await church();
    await db.doc('churches/C1/usage/2026-10').set({ photos: PHOTOS_PER_MONTH });
    const err = await rejectsWith(
      recognizeRoster({ ...deps, gemini: ok }, caller('pastor'), { churchId: 'C1', serviceType: 'sunday', images: [image] }),
      'quotaExceeded',
    );
    assert.equal((err as { details: { detail: string } }).details.detail, 'church');

    await db.doc('churches/C1/usage/2026-10').set({ photos: 0 });
    await db.doc('platform/photoBudget_2026-10').set({ costUsd: 20 });
    const err2 = await rejectsWith(
      recognizeRoster({ ...deps, gemini: ok }, caller('pastor'), { churchId: 'C1', serviceType: 'sunday', images: [image] }),
      'quotaExceeded',
    );
    assert.equal((err2 as { details: { detail: string } }).details.detail, 'platform');
  });

  test('a failed recognition gives the photo back', async () => {
    await church();
    const broken: Gemini = async () => {
      throw new Error('boom');
    };
    await assert.rejects(
      recognizeRoster({ ...deps, gemini: broken }, caller('pastor'), { churchId: 'C1', serviceType: 'sunday', images: [image] }),
    );
    const q = await photoQuota(deps, caller('pastor'), { churchId: 'C1' });
    assert.equal(q.remaining, PHOTOS_PER_MONTH);
  });

  test('rejects too many or too large images', async () => {
    await church();
    const big = { mimeType: 'image/jpeg', data: 'A'.repeat(3 * 1024 * 1024) };
    await rejectsWith(
      recognizeRoster({ ...deps, gemini: ok }, caller('pastor'), { churchId: 'C1', serviceType: 'sunday', images: [big] }),
      'unknown',
    );
    await rejectsWith(
      recognizeRoster({ ...deps, gemini: ok }, caller('pastor'), {
        churchId: 'C1',
        serviceType: 'sunday',
        images: [image, image, image, image],
      }),
      'unknown',
    );
  });
});

describe('a PDF roster', () => {
  beforeEach(clearFirestore);

  const file = (bytes: Buffer) => ({ mimeType: 'application/pdf', data: bytes.toString('base64') });
  const recognize = (images: unknown[], gemini: Gemini = ok) =>
    recognizeRoster({ ...deps, gemini }, caller('editor'), { churchId: 'C1', serviceType: 'sunday', images });
  const counted = async () => (await db.doc('churches/C1/usage/2026-10').get()).get('photos') ?? 0;

  /** What Gemini is sent for [images]. */
  const sent = async (images: unknown[]) => {
    let prompt = '';
    let files: GeminiImage[] = [];
    const r = await recognize(images, async (p, i) => {
      prompt = p;
      files = i;
      return ok(p, i);
    });
    return { prompt, files, r };
  };

  test('one PDF is read like a photo: passed on as it is, and counted once', async () => {
    await church();
    const one = file(pdf(2));
    const { files, r } = await sent([one]);
    assert.deepEqual(files, [one]);
    assert.equal(r.rows.length, 1);
    assert.equal(r.remaining, PHOTOS_PER_MONTH - 1);
  });

  test('the prompt says the photo is this PDF and every page of it is read; a photo call is not told so', async () => {
    await church();
    const photo = (await sent([image])).prompt;
    const { prompt } = await sent([file(pdf(2))]);
    assert.ok(prompt.startsWith(`${photo}\n`), "the photo's prompt, and more after it");
    assert.match(prompt.slice(photo.length), /PDF.*每一頁/);
    assert.doesNotMatch(photo, /PDF/);
  });

  test(`${MAX_PDF_PAGES} pages are taken and one more is not, compressed page trees too`, async () => {
    await church();
    for (const make of [pdf, compressedPdf]) {
      await recognize([file(make(MAX_PDF_PAGES))]);
      const err = await rejectsWith(recognize([file(make(MAX_PDF_PAGES + 1))]), 'unknown');
      assert.equal((err as { details: { detail: string } }).details.detail, 'tooManyPages');
    }
    assert.equal(await counted(), 2);
  });

  test('the most is what the app says: 20 MB and 10 pages, and 10 MB for Word and Excel', () => {
    assert.deepEqual([MAX_PDF_BYTES, MAX_PDF_PAGES, MAX_OFFICE_BYTES], [20_971_520, 10, 10_485_760]);
  });

  test('one of exactly the most bytes is taken', async () => {
    await church();
    const one = pdf(1);
    await recognize([file(Buffer.concat([one, Buffer.alloc(MAX_PDF_BYTES - one.length, '\n')]))]);
    assert.equal(await counted(), 1);
  });

  test('one too large, asking for a password, broken or not a PDF at all says which, and is neither sent nor counted', async () => {
    await church();
    const never: Gemini = async () => assert.fail('sent to Gemini');
    const cases: [string, Buffer][] = [
      ['tooLarge', Buffer.concat([pdf(1), Buffer.alloc(MAX_PDF_BYTES + 1 - pdf(1).length, '\n')])],
      ['passwordProtected', lockedPdf()],
      ['unopenable', Buffer.from('%PDF-1.7\nnothing else')],
      ['unopenable', Buffer.from('jpeg')],
      ['unopenable', Buffer.alloc(0)],
    ];
    for (const [detail, bytes] of cases) {
      const err = await rejectsWith(recognize([file(bytes)], never), 'unknown');
      assert.equal((err as { details: { detail: string } }).details.detail, detail);
    }
    assert.equal(await counted(), 0);
  });

  // What many church offices save: no password to open it, one to change it.
  test('one that only restricts printing or copying is taken', async () => {
    await church();
    await recognize([file(restrictedPdf())]);
    assert.equal(await counted(), 1);
  });

  test('one that says it has fewer pages than it does is counted page by page', async () => {
    await church();
    for (const bytes of [pdf(200, '', 1), pdf(200, '', 5), compressedPdf(200, { count: 1 })]) {
      const err = await rejectsWith(recognize([file(bytes)]), 'unknown');
      assert.equal((err as { details: { detail: string } }).details.detail, 'tooManyPages');
    }
    assert.equal(await counted(), 0);
  });

  test('one that takes too long to open is given up on, and the instance goes on answering', { timeout: 120_000 }, async () => {
    await church();
    const bad = file(slowPdf());
    // The longest the instance was too busy to do anything else.
    let longest = 0;
    let last = performance.now();
    const beat = setInterval(() => {
      longest = Math.max(longest, performance.now() - last);
      last = performance.now();
    }, 10);
    const from = performance.now();
    try {
      const err = await rejectsWith(recognize([bad]), 'unknown');
      assert.equal((err as { details: { detail: string } }).details.detail, 'unopenable');
    } finally {
      clearInterval(beat);
    }
    assert.ok(performance.now() - from < 10_000, `answered after ${Math.round(performance.now() - from)} ms`);
    assert.ok(longest < 1_000, `busy for ${Math.round(longest)} ms`);
    assert.equal(await counted(), 0);
    await recognize([file(pdf(1))]);
    assert.equal(await counted(), 1);
  });

  test('a header a little way in is found, as PDF readers find it', async () => {
    await church();
    await recognize([file(Buffer.concat([Buffer.from('\r\n'), pdf(1)]))]);
    assert.equal(await counted(), 1);
  });

  test('with the month used up or the platform off, the file is not looked at', async () => {
    await church();
    const broken = file(Buffer.from('jpeg'));
    await db.doc('churches/C1/usage/2026-10').set({ photos: PHOTOS_PER_MONTH });
    await rejectsWith(recognize([broken]), 'quotaExceeded');
    await db.doc('churches/C1/usage/2026-10').set({ photos: 0 });
    await db.doc('platform/photoBudget_2026-10').set({ costUsd: 100 });
    await rejectsWith(recognize([broken]), 'quotaExceeded');
  });

  test('a PDF comes alone', async () => {
    await church();
    const one = file(pdf(1));
    await rejectsWith(recognize([one, image]), 'unknown');
    await rejectsWith(recognize([image, one]), 'unknown');
    await rejectsWith(recognize([one, one]), 'unknown');
    assert.equal(await counted(), 0);
  });
});

describe('a Word or Excel roster', () => {
  beforeEach(clearFirestore);

  const file = (mimeType: string, bytes: Buffer) => ({ mimeType, data: bytes.toString('base64') });
  const recognize = (images: unknown[], gemini: Gemini = ok) =>
    recognizeRoster({ ...deps, gemini }, caller('editor'), { churchId: 'C1', serviceType: 'sunday', images });
  const counted = async () => (await db.doc('churches/C1/usage/2026-10').get()).get('photos') ?? 0;
  const never: Gemini = async () => assert.fail('sent to Gemini');
  const refused = async (detail: string, mimeType: string, bytes: Buffer) => {
    const err = await rejectsWith(recognize([file(mimeType, bytes)], never), 'unknown');
    assert.equal((err as { details: { detail: string } }).details.detail, detail);
  };

  test('.docx, .xlsx, .doc and .xls are each passed on as they are, and counted once', async () => {
    await church();
    for (const one of [file(DOCX, docx()), file(XLSX, xlsx()), file(DOC, doc()), file(XLS, xls())]) {
      let files: GeminiImage[] = [];
      const r = await recognize([one], async (p, i) => {
        files = i;
        return ok(p, i);
      });
      assert.deepEqual(files, [one]);
      assert.equal(r.rows.length, 1);
    }
    assert.equal(await counted(), 4);
  });

  test('a .docx is passed on with the name in a merged cell in each row the cell was over', async () => {
    await church();
    const row = (text: string, merge: string) => `<w:tr><w:tc><w:tcPr>${merge}</w:tcPr><w:p>${text}</w:p></w:tc></w:tr>`;
    const table = (second: string) => word(`<w:tbl>${row('王大偉', '<w:vMerge w:val="restart"/>')}${second}</w:tbl>`);
    let sent: GeminiImage[] = [];
    await recognize([file(DOCX, table(row('', '<w:vMerge/>')))], async (p, i) => {
      sent = i;
      return ok(p, i);
    });
    assert.equal(sent.length, 1);
    assert.equal(sent[0].mimeType, DOCX);
    const xml = (bytes: Buffer) => unzip(bytes, 'word/document.xml').toString();
    assert.equal(xml(Buffer.from(sent[0].data, 'base64')), xml(table(row('王大偉', ''))));
    assert.equal(await counted(), 1);
  });

  test('a .docx that unpacks to more than it says is refused before it is counted', async () => {
    await church();
    const body = Buffer.alloc(21 * 1024 * 1024, 0x20);
    await refused('tooLarge', DOCX, zip([{ name: 'word/document.xml', body, claims: 100 }]));
    assert.equal(await counted(), 0);
  });

  test('only days from today on are asked for, hidden sheets left out; a photo or a PDF keeps its past days', async () => {
    await church();
    const prompt = async (one: unknown) => {
      let prompt = '';
      await recognize([one], async (p, i) => {
        prompt = p;
        return ok(p, i);
      });
      return prompt;
    };
    const photo = await prompt(image);
    const office = await prompt(file(XLSX, xlsx()));
    assert.ok(office.startsWith(`${photo}\n`), "the photo's prompt, and more after it");
    const more = office.slice(photo.length);
    assert.match(more, /每一張工作表都要讀/);
    assert.match(more, /隱藏的工作表不讀/);
    assert.match(more, /只輸出 \d{4}-\d\d-\d\d 和以後的日子/);
    assert.ok(more.includes(/今天是 (\d{4}-\d\d-\d\d)/.exec(photo)![1]), 'the same today');
    for (const p of [photo, await prompt(file('application/pdf', pdf(1)))]) assert.doesNotMatch(p, /和以後的日子|工作表/);
  });

  test('one that asks for a password says so, whichever way it is kept', async () => {
    await church();
    await refused('passwordProtected', DOCX, lockedOffice());
    await refused('passwordProtected', XLSX, lockedOffice());
    await refused('passwordProtected', DOC, doc({ locked: true }));
    await refused('passwordProtected', XLS, xls({ locked: true }));
    await refused('passwordProtected', XLSX, zip([{ name: 'xl/workbook.xml', flags: 1 }]));
    assert.equal(await counted(), 0);
  });

  test('one that is broken, or not what it says it is, cannot be opened', async () => {
    await church();
    const sheet = xlsx();
    const old = xls();
    const loop = Buffer.from(old);
    loop.writeUInt32LE(1, 512 + 4); // the directory's sector goes on to itself
    const cases: [string, Buffer][] = [
      [XLSX, Buffer.alloc(0)],
      [XLSX, Buffer.from('日期,司會')],
      [XLSX, sheet.subarray(0, sheet.length - 30)],
      [XLSX, docx()],
      [DOCX, sheet],
      [XLSX, zip([{ name: 'a.txt' }])],
      [XLSX, old],
      [XLS, sheet],
      [XLS, doc()],
      [DOC, old],
      [DOC, Buffer.from('<html>')],
      [XLS, ole({})],
      [XLS, old.subarray(0, 600)],
      [XLS, old.subarray(0, 40)],
      [DOC, loop],
      [XLSX, Buffer.concat([Buffer.from('PK\x03\x04', 'latin1'), Buffer.alloc(100, 0xff)])],
    ];
    for (const [mimeType, bytes] of cases) await refused('unopenable', mimeType, bytes);
    assert.equal(await counted(), 0);
  });

  test('one of exactly the most bytes is taken, and one more is too large', async () => {
    await church();
    const old = xls();
    await recognize([file(XLS, Buffer.concat([old, Buffer.alloc(MAX_OFFICE_BYTES - old.length)]))]);
    await refused('tooLarge', XLS, Buffer.concat([old, Buffer.alloc(MAX_OFFICE_BYTES + 1 - old.length)]));
    assert.equal(await counted(), 1);
  });

  test('what it unpacks to is held to a limit, its pictures aside', async () => {
    await church();
    const mb = 1024 * 1024;
    await refused('tooLarge', XLSX, xlsx({ name: 'xl/worksheets/sheet1.xml', claims: 21 * mb }));
    await refused('tooLarge', DOCX, docx(...Array.from({ length: 3 }, (_, i) => ({ name: `word/header${i}.xml`, claims: 7 * mb }))));
    await refused('tooLarge', XLSX, xlsx(...Array.from({ length: 10_000 }, (_, i) => ({ name: `xl/worksheets/s${i}.xml` }))));
    await recognize([file(DOCX, docx({ name: 'word/media/image1.bmp', claims: 60 * mb }))]);
    await recognize([file(XLSX, xlsx({ name: 'xl/media/image1.emf', claims: 60 * mb }))]);
    await recognize([file(XLSX, xlsx({ name: 'xl/worksheets/sheet1.xml', claims: 15 * mb }))]);
    assert.equal(await counted(), 3);
  });

  test('it comes alone', async () => {
    await church();
    const one = file(XLSX, xlsx());
    for (const images of [[one, image], [image, one], [one, one], [one, file('application/pdf', pdf(1))]]) {
      await rejectsWith(recognize(images, never), 'unknown');
    }
    assert.equal(await counted(), 0);
  });

  test('with the month used up, it is not looked at', async () => {
    await church();
    await db.doc('churches/C1/usage/2026-10').set({ photos: PHOTOS_PER_MONTH });
    await rejectsWith(recognize([file(XLSX, Buffer.from('broken'))]), 'quotaExceeded');
  });
});

describe("the month's money", () => {
  const sheet = { mimeType: XLSX, data: xlsx().toString('base64') };
  beforeEach(async () => {
    await clearFirestore();
    await church();
    await seedChurch('C3', { third: 'admin' });
    await seedChurch('C4', { fourth: 'admin' });
    for (const cid of ['C2', 'C3', 'C4']) {
      await db.doc(`churches/${cid}/settings/services`).set({ services: [{ id: 'sunday', name: '主日崇拜' }], ids: ['sunday'] });
    }
  });
  const start = new Date('2026-10-01T10:00:00+08:00');
  afterEach(() => setNow(start));

  const editors = { C1: 'editor', C2: 'other', C3: 'third', C4: 'fourth' };
  type Church = keyof typeof editors;
  const recognize = (cid: Church, gemini: Gemini, images: unknown[] = [sheet]) =>
    recognizeRoster({ ...deps, gemini }, caller(editors[cid]), { churchId: cid, serviceType: 'sunday', images });
  const refused = async (call: Promise<unknown>, detail: string) =>
    assert.equal(((await rejectsWith(call, 'quotaExceeded')) as { details: { detail: string } }).details.detail, detail);
  const spentByAll = async () => (await db.doc('platform/photoBudget_2026-10').get()).get('costUsd') ?? 0;

  /** What is counted and held for [cid], and held for all. */
  const books = async (cid: Church) => {
    const [usage, budget] = await Promise.all([db.doc(`churches/${cid}/usage/2026-10`).get(), db.doc('platform/photoBudget_2026-10').get()]);
    const held = (d: typeof usage) => Object.keys(d.get('held') ?? {}).length;
    return { photos: usage.get('photos') ?? 0, held: held(usage), heldByAll: held(budget) };
  };
  /** Turned away for now, not for the month: nothing sent, counted or held. */
  const busy = async (cid: Church, images?: unknown[]) => {
    const before = await books(cid);
    const err = await rejectsWith(recognize(cid, async () => assert.fail('sent to Gemini'), images), 'unavailable');
    assert.equal((err as { code: string }).code, 'unavailable');
    assert.deepEqual(await books(cid), before);
  };

  /** A call out to Gemini; [answer] is what ends it. */
  const callOut = async (cid: Church, images?: unknown[]) => {
    let answer!: (r: Awaited<ReturnType<Gemini>>) => void;
    let asked!: () => void;
    const out = new Promise<void>((r) => (asked = r));
    const done = recognize(cid, () => new Promise((r) => { answer = r; asked(); }), images);
    await Promise.race([out, done]);
    return { answer, done };
  };

  test('what a call out may cost is held until it is back, and then only what it did', async () => {
    await db.doc('platform/photoBudget_2026-10').set({ costUsd: 17 });
    const { answer, done } = await callOut('C1');
    for (const images of [[sheet], [image]]) await busy('C2', images);
    answer({ rows: [], inputTokens: 100_000, outputTokens: 0 });
    await done;
    assert.equal(await spentByAll(), 17.15);
    assert.equal((await recognize('C2', ok)).rows.length, 1);
  });

  test('a failed call holds nothing on', async () => {
    await db.doc('platform/photoBudget_2026-10').set({ costUsd: 17 });
    await assert.rejects(recognize('C1', async () => { throw new Error('boom'); }), /boom/);
    assert.equal(await spentByAll(), 17);
    assert.equal((await recognize('C2', ok)).rows.length, 1);
  });

  test('one whose instance died holds it ten minutes; if it was only slow, what it cost still counts', async () => {
    await db.doc('platform/photoBudget_2026-10').set({ costUsd: 17 });
    const { answer, done } = await callOut('C1');
    setNow(new Date(start.getTime() + 9 * 60_000));
    await busy('C2');
    setNow(new Date(start.getTime() + 10 * 60_000));
    assert.equal((await recognize('C2', async () => ({ rows: [], inputTokens: 100_000, outputTokens: 0 }))).rows.length, 0);
    answer({ rows: [], inputTokens: 100_000, outputTokens: 0 });
    await done;
    assert.ok(Math.abs((await spentByAll()) - 17.3) < 1e-9);
  });

  /** An answer that fills the context and cannot be read, from both models: the worst an Office file costs. */
  const worst = (t: TestContext) => {
    t.mock.method(console, 'warn', () => {});
    t.mock.method(globalThis, 'fetch', async () => Response.json({
      candidates: [{ content: { parts: [{ text: '{' }] }, finishReason: 'MAX_TOKENS' }],
      usageMetadata: { promptTokenCount: 1_000_000, candidatesTokenCount: 32_768 },
    }));
    return geminiClient({ project: 'p1', accessToken: async () => 'token' });
  };

  test('one church failing over and over is stopped as its own limit, and the others go on', async (t) => {
    const gemini = worst(t);
    let failed = 0;
    for (; failed < 20; failed++) {
      const e = await recognize('C1', gemini).catch((e) => e);
      if (e.message === 'quotaExceeded') break;
      assert.equal(e.message, 'unavailable');
    }
    assert.ok(failed < 20);
    await refused(recognize('C1', gemini), 'church');
    assert.ok((await spentByAll()) < 10, `${await spentByAll()}`);
    // The app is told so before it sends another.
    const quota = await photoQuota(deps, caller('editor'), { churchId: 'C1' });
    assert.deepEqual([quota.remaining, quota.platformOpen], [0, true]);
    assert.equal((await recognize('C2', ok)).rows.length, 1);
    assert.equal((await photoQuota(deps, caller('other'), { churchId: 'C2' })).remaining, PHOTOS_PER_MONTH - 1);
  });

  test('nor by many calls at once', async (t) => {
    const gemini = worst(t);
    const errors = await Promise.all(Array.from({ length: 10 }, () => recognize('C1', gemini).catch((e) => e.message)));
    for (const e of errors) assert.ok(['unavailable', 'quotaExceeded'].includes(e), `${e}`);
    await refused(recognize('C1', gemini), 'church');
    assert.ok((await spentByAll()) < 10, `${await spentByAll()}`);
    assert.equal((await recognize('C2', ok)).rows.length, 1);
  });

  test("a church's whole month of the dearest ordinary files, and ten that failed, fit", async (t) => {
    // Six years of sheets, as measured: 49,807 tokens in and 5,000 out.
    const dear = { inputTokens: 49_807, outputTokens: 5_000 };
    t.mock.method(console, 'warn', () => {});
    t.mock.method(globalThis, 'fetch', async () => Response.json({
      candidates: [{ content: { parts: [{ text: '{' }] } }],
      usageMetadata: { promptTokenCount: 3_150, candidatesTokenCount: 4_275 },
    }));
    const failing = geminiClient({ project: 'p1', accessToken: async () => 'token' });
    for (let i = 0; i < 10; i++) await rejectsWith(recognize('C1', failing), 'unavailable');
    for (let i = 0; i < PHOTOS_PER_MONTH; i++) await recognize('C1', async () => ({ rows: [], ...dear }));
    await refused(recognize('C1', ok), 'church');
  });

  test("a church's third file while two are out waits for them, and is not told the month is used up", async () => {
    const out = [await callOut('C1'), await callOut('C1')];
    for (const images of [[sheet], [image]]) await busy('C1', images);
    assert.deepEqual(await books('C1'), { photos: 2, held: 2, heldByAll: 2 });
    for (const { answer, done } of out) {
      answer({ rows: [], inputTokens: 1, outputTokens: 1 });
      await done;
    }
    assert.equal((await recognize('C1', ok)).rows.length, 1);
  });

  test('nor is a fourth church, while three have two out each', async () => {
    const out = [];
    for (const cid of ['C1', 'C2', 'C3'] as const) out.push(await callOut(cid), await callOut(cid));
    await busy('C4', [image]);
    assert.deepEqual(await books('C4'), { photos: 0, held: 0, heldByAll: 6 });
    for (const { answer, done } of out) {
      answer({ rows: [], inputTokens: 1, outputTokens: 1 });
      await done;
    }
    assert.equal((await recognize('C4', ok, [image])).rows.length, 1);
  });

  test('money really spent is the month used up, whatever is held besides', async () => {
    const { answer, done } = await callOut('C1');
    await db.doc('churches/C1/usage/2026-10').update({ costUsd: 5 });
    await refused(recognize('C1', ok), 'church');
    await db.doc('platform/photoBudget_2026-10').update({ costUsd: 20 });
    for (const images of [[sheet], [image]]) await refused(recognize('C2', ok, images), 'platform');
    answer({ rows: [], inputTokens: 1, outputTokens: 1 });
    await done;
  });

  test('too many at the books at once is unavailable for now, nothing counted; another failure stays as it is', async (t) => {
    const failing = t.mock.method(db, 'runTransaction', async () => {
      throw Object.assign(new Error('10 ABORTED: Transaction lock timeout.'), { code: 10 });
    });
    for (const images of [[sheet], [image]]) await busy('C1', images);
    failing.mock.mockImplementation(async () => {
      throw Object.assign(new Error('7 PERMISSION_DENIED: no'), { code: 7 });
    });
    await assert.rejects(recognize('C1', ok), /PERMISSION_DENIED/);
    assert.deepEqual(await books('C1'), { photos: 0, held: 0, heldByAll: 0 });
  });

  test('churches reading photos and Office files at once are not turned away', async () => {
    const out = [];
    for (const images of [[image], [sheet]]) for (const cid of ['C1', 'C2'] as const) out.push(await callOut(cid, images));
    for (const { answer, done } of out) {
      answer({ rows: [], inputTokens: 1, outputTokens: 1 });
      await done;
    }
  });
});

describe("a church's own month and day", () => {
  beforeEach(clearFirestore);
  test('a photo on 31 October in Los Angeles counts for October there, whatever the date in Taipei', async () => {
    await church();
    await db.doc('churches/C1').update({ timeZone: 'America/Los_Angeles' });
    setNow(new Date('2026-11-01T02:00:00+08:00'));
    let prompt = '';
    const gemini: Gemini = async (p) => {
      prompt = p;
      return ok(p, []);
    };
    await recognizeRoster({ ...deps, gemini }, caller('editor'), { churchId: 'C1', serviceType: 'sunday', images: [image] });
    assert.equal((await db.doc('churches/C1/usage/2026-10').get()).get('photos'), 1);
    assert.match(prompt, /今天是 2026-10-31/);
    assert.equal((await photoQuota(deps, caller('staff'), { churchId: 'C1' })).remaining, PHOTOS_PER_MONTH - 1);
    // The platform's budget goes by its own month.
    assert.ok((await db.doc('platform/photoBudget_2026-11').get()).exists);
    setNow(new Date('2026-10-01T10:00:00+08:00'));
  });
});

describe('calendar events on the same photos', () => {
  beforeEach(clearFirestore);
  const found = [{ title: '受洗', date: '2026-10-18', allDay: true, notes: '', confidence: 'high' }];

  test('one call returns the rows and the events, and still counts one photo', async () => {
    await church();
    const gemini: Gemini = async () => ({ rows: [], calendarEvents: found, inputTokens: 1, outputTokens: 1 });
    const r = await recognizeRoster({ ...deps, gemini }, caller('editor'), { churchId: 'C1', serviceType: 'sunday', images: [image] });
    assert.deepEqual(r.calendarEvents, found);
    assert.equal((await db.doc('churches/C1/usage/2026-10').get()).get('photos'), 1);
  });

  /** The events the app gets back when the model read [found]. */
  const recognized = async (found: unknown[]) => {
    await church();
    const gemini: Gemini = async () => ({ rows: [], calendarEvents: found, inputTokens: 1, outputTokens: 1 });
    const r = await recognizeRoster({ ...deps, gemini }, caller('editor'), { churchId: 'C1', serviceType: 'sunday', images: [image] });
    return r.calendarEvents;
  };
  /** The [start, end] the app gets for these two fields, undefined what it does not get. */
  const times = async (cases: [unknown, unknown?][]) => {
    const got = await recognized(cases.map(([startTime, endTime]) => ({ title: '園遊會', startTime, endTime })));
    return (got as { startTime?: string; endTime?: string }[]).map((e) => [e.startTime, e.endTime]);
  };

  // What Gemini really answered for 「14：00-16：30」 on dev, 2026-12-24.
  test('a start time with other text after it is cut to HH:mm', async () => {
    const real = [
      '14:00字', '14:00份', '14:00重', '14:00激_00', '14:00激_repl_14:00', '14:00激_SKIP_CHARS_TEMP',
      '14:00激_SKIP_TO_CORRECT_FORMAT: 14:00', '14:00激_DUMMY_TAG_DO_NOT_PARSE_SO_FIX_BELOW',
      '14:00激_replacement_placeholder_colon_format_handled_accurately_as_14:00',
      '14:00字串已移除不合規字元，規範為14:00', '14:00 draft\b\b\b\b\b14:00', '14:00:00.000Z', '14:00:00.000Z-05:00',
      '14:00 destruction omitted notes if not strictly requested, schema notes: string',
      // Another number follows, with nothing saying it is the end.
      '14:00 destruction:16:30', '14:00 Rio:16:30',
    ];
    assert.deepEqual(await times(real.map((s) => [s])), real.map(() => ['14:00', undefined]));
  });

  test('an end time the model wrote into the start time, naming it, is taken from there', async () => {
    assert.deepEqual(await times([['14:00 consumables:null, endTime: 16:30, notes: ""']]), [['14:00', '16:30']]);
  });

  test('a start and end written in one field are split', async () => {
    assert.deepEqual(
      await times([['14:00-16:00'], ['14:00~16:00'], ['9：30－11：00'], ['14:00 至 16:00'], ['14:00–16:00'], [undefined, '14:00～16:00'], ['14:00-16:00', '16:30']]),
      [['14:00', '16:00'], ['14:00', '16:00'], ['09:30', '11:00'], ['14:00', '16:00'], ['14:00', '16:00'], ['14:00', '16:00'], ['14:00', '16:30']],
    );
  });

  test('hours are padded, full-width digits read, and a written morning or afternoon counted', async () => {
    assert.deepEqual(
      await times([
        ['9:30', '１１：００'], ['下午2:00', '下午 4:30'], ['晚上7:30'], ['上午9:00'], ['中午12:00'], ['中午1:00'],
        ['下午12:30'], ['下午14:00'], ['2:00 PM'], ['12:00 a.m.'], ['下午2:00-4:00'], ['上午11:00-1:00'], ['上午11:00-下午1:00'],
      ]),
      [
        ['09:30', '11:00'], ['14:00', '16:30'], ['19:30', undefined], ['09:00', undefined], ['12:00', undefined], ['13:00', undefined],
        ['12:30', undefined], ['14:00', undefined], ['14:00', undefined], ['00:00', undefined], ['14:00', '16:00'], ['11:00', undefined], ['11:00', '13:00'],
      ],
    );
  });

  test('what says no time of day is left out rather than guessed', async () => {
    const none = ['25:00', '14:60', '14:005', '1400', '14點', '晚上', '約14:00', '上午14:00', '晚上12:00', 'null', '', null, 1400];
    assert.deepEqual(await times(none.map((s) => [s, s])), none.map(() => [undefined, undefined]));
    assert.deepEqual(await times([['14:00', '16:99']]), [['14:00', undefined]]);
  });

  test('a morning or afternoon written after the time counts, for the start of a range too', async () => {
    assert.deepEqual(
      await times([
        ['2:00-4:00 PM'], ['7:00-9:00 PM'], ['2:00 下午'], ['7:00 晚上'], ['2:00 (PM)'], ['2:00，下午'], ['2:00 午後'], ['2:00 오후'],
        ['2:00', '4:00 PM'], ['10:00 - 2:00 PM'],
      ]),
      [
        ['14:00', '16:00'], ['19:00', '21:00'], ['14:00', undefined], ['19:00', undefined], ['14:00', undefined], ['14:00', undefined],
        ['14:00', undefined], ['14:00', undefined], ['14:00', '16:00'], ['10:00', '14:00'],
      ],
    );
  });

  test('a time of day it cannot tell leaves the event all day, unless the hour already says', async () => {
    const none: [string, string?][] = [
      ['7:00 夜'], ['2:00 深夜'], ['12:00 noon'], ['12:00 midnight'], ['2:00 傍晚'], ['7:00 in the evening'],
      ['2:00-12:00 晚上'], ['3:00-5:00 傍晚'], ['2:00, 下午4:00'], ['上午2:00 PM'], ['2:00', '晚上12:00'],
    ];
    assert.deepEqual(await times(none), none.map(() => [undefined, undefined]));
    assert.deepEqual(
      await times([['14:00 夜'], ['14:00 noon'], ['14:00', '晚上12:00'], ['9:00 Rio'], ['9:00 destruction']]),
      [['14:00', undefined], ['14:00', undefined], ['14:00', undefined], ['09:00', undefined], ['09:00', undefined]],
    );
  });

  test('the period of the start reaches the end, noon and the other field too; 傍晚 and 晚間 are read', async () => {
    assert.deepEqual(
      await times([
        ['上午10:00-12:00'], ['早上9:00-12:00'], ['下午2:00', '4:00'], ['傍晚4:00'], ['傍晚7:00'], ['傍晚8:00'], ['晚間7:30'], ['晚間7:00-9:00'],
      ]),
      [
        ['10:00', '12:00'], ['09:00', '12:00'], ['14:00', '16:00'], ['16:00', undefined], ['19:00', undefined], [undefined, undefined],
        ['19:30', undefined], ['19:00', '21:00'],
      ],
    );
  });

  test('a very long answer is read in no time', async () => {
    const blank = ' '.repeat(80_000);
    const from = performance.now();
    assert.deepEqual(
      await times([[`${blank}x`], [`14:00-${blank}x`, `${blank}x`], [`${blank}14:00-${blank}16:00`]]),
      [[undefined, undefined], ['14:00', undefined], ['14:00', '16:00']],
    );
    assert.ok(performance.now() - from < 2000);
  });

  test("the rest of an event is as the model gave it", async () => {
    const event = { title: '園遊會', date: '2027-01-23', allDay: false, confidence: 'high' };
    assert.deepEqual(await recognized([{ ...event, startTime: '14:00字' }, null, 'x']), [{ ...event, startTime: '14:00' }, null, 'x']);
  });

  test('the prompt keeps to a whitelist of fields and states the merged-cell rules in general terms', () => {
    for (const calendar of [false, true]) {
      const p = buildPrompt({ service: { id: 'kids', name: '兒童主日學', duties: [] }, names: [], today: '2026-12-09', calendar });
      for (const rule of [
        // whitelist of fields, positive definition of people
        /只輸出：日期、服事項目和人名、每週主題、特別活動/, /其他格子的內容.*一律不輸出/, /people 只放人的名字/,
        // duties not in the settings are still output
        /參考，不是白名單/, /其他服事項目也照原文輸出/,
        // a merged cell naming one person or one group is spread to every week
        /只有一位或一組人.*攤到.*每一列/, /整列合併的特別日那一列除外/,
        // a merged cell that does not say who serves which week is left out, not spread
        /看不出每週由誰負責/, /整項不輸出.*不猜/, /每一週都不要出現/, /不只挑一組/, /留給使用者匯入後自己填/, /連 people 為空的項目也不要/,
        // told apart by the labels stacked in one cell, with a worked example, and it outranks the duty list
        /好幾個小標.*每個小標底下各有人名/, /上下位置不對應任何一週/, /不要丟掉站名只留人名/, /分享.*繪本.*手作.*站數和週數對不上/,
        /優先於教會目前的服事項目清單/,
        // one theme a day, joined with ' · '
        /每週主題一天只有一個.*只有 name.*不給 color/, /合成一個.*「 · 」/, /不要輸出多個沒有 color/,
        // a merged special-day row keeps the people written on that row, under the special day's name
        /那一列裡寫明的人照樣輸出/, /服事項目名稱用特別日名稱/, /特別日名稱同時當那一週的每週主題.*「 · 」接成一個/, /不要套整段共用/,
        /不要改寫.*不要換近義詞/,
      ]) assert.match(p, rule);
      // nothing in it is taken from one particular sheet, and no blacklist of what is not a name
      assert.doesNotMatch(p, /整季|回應|積木|黏土|沙遊|拼豆|上帝的禮物|十誡|兒主|故事屋|愛餐|愛宴|捷仔|允兒|作婕/);
      assert.doesNotMatch(p, /服裝|單字顏色|不是人名/);
      assert.doesNotMatch(p, /duties 填 \[\]|站名不要丟|「回應-積木」|服裝顏色也放每週主題/);
    }
  });

  test('format rules ride in the schema for the photo call, and stay in the prompt for pasted JSON', () => {
    const base = { service: { id: 'sunday', name: '主日', duties: [] }, names: [], today: '2026-12-09' };
    // pasted JSON has no schema: the prompt itself carries them
    assert.match(buildPrompt(base), /color 是 0 到 5 的整數色票編號，不是 RGB/);
    assert.match(buildPrompt(base), /每列必須有 date 和 duties/);
    assert.doesNotMatch(buildPrompt({ ...base, calendar: true }), /色票編號|每列必須有 date/);
    // 同一天只出現一次 is behaviour, a schema cannot enforce it: both prompts say it
    for (const calendar of [false, true]) assert.match(buildPrompt({ ...base, calendar }), /同一天只出現一次/);
    // theme merging names the colour, and the heading says 特別活動
    assert.match(buildPrompt(base), /例如課名和顏色/);
    assert.match(buildPrompt(base), /每週主題與特別活動/);
  });

  test('the prompt sorts cells into duties and events, and says what to skip', () => {
    const p = buildPrompt({ service: { id: 'sunday', name: '主日', duties: [] }, names: [], today: '2026-10-02', calendar: true });
    for (const rule of [/沒有人名、像活動名稱/, /欄位標題帶時間/, /自己寫了時間[^\n]*startTime[^\n]*半形冒號[^\n]*allDay 填 false/, /沒寫時間[^\n]*不要自己補/, /格子裡自己寫了別的日期/, /整列合併/, /腳註/, /節期標籤/]) {
      assert.match(p, rule);
    }
    assert.doesNotMatch(buildPrompt({ service: { id: 'sunday', name: '主日', duties: [] }, names: [], today: '2026-10-02' }), /calendarEvents/);
  });
});

describe('photoPrompt', () => {
  beforeEach(clearFirestore);
  test("an editor gets the prompt recognition would send, to use with an AI of their own; no photo counted", async () => {
    await church();
    let sent = '';
    await recognizeRoster(
      {
        ...deps,
        gemini: async (p) => {
          sent = p;
          return ok(p, []);
        },
      },
      caller('editor'),
      { churchId: 'C1', serviceType: 'sunday', images: [image] },
    );
    await db.doc('churches/C1/usage/2026-10').delete();
    const r = await photoPrompt(deps, caller('editor'), { churchId: 'C1', serviceType: 'sunday' });
    // Pasted JSON is the rows array alone: the calendar events are only asked of the photo call.
    assert.doesNotMatch(r.prompt, /calendarEvents/);
    assert.match(r.prompt, /只輸出 JSON 陣列/);
    assert.match(sent, /calendarEvents/);
    assert.equal((await db.doc('churches/C1/usage/2026-10').get()).exists, false);
  });

  test('works with the photo limit and the platform budget used up, but not for staff or outsiders', async () => {
    await church();
    await db.doc('churches/C1/usage/2026-10').set({ photos: PHOTOS_PER_MONTH });
    await db.doc('platform/photoBudget_2026-10').set({ costUsd: 100 });
    assert.match((await photoPrompt(deps, caller('pastor'), { churchId: 'C1', serviceType: 'sunday' })).prompt, /主日崇拜/);
    await rejectsWith(photoPrompt(deps, caller('staff'), { churchId: 'C1', serviceType: 'sunday' }), 'permissionDenied');
    await rejectsWith(photoPrompt(deps, caller('other'), { churchId: 'C1', serviceType: 'sunday' }), 'permissionDenied');
  });
});

describe('a cell that says 待定 is not a blank one (#263)', () => {
  beforeEach(clearFirestore);

  const read: Gemini = async () => ({
    rows: [{
      date: '2026-10-04',
      duties: [
        { role: '司會', people: [] },
        { role: '司琴', people: ['待定'] },
        { role: '招待', people: [' tbd ', '陳小明'] },
        { role: '領唱', people: ['未定', '미정'] },
      ],
    }],
    inputTokens: 1,
    outputTokens: 1,
  });
  const call = { churchId: 'C1', serviceType: 'sunday', images: [image] };

  test('the rows stay as older apps read them, and the 待定 cells are listed beside them', async () => {
    await church();
    const r = await recognizeRoster({ ...deps, gemini: read }, caller('editor'), call);
    assert.deepEqual((r.rows as { duties: { people: string[] }[] }[])[0].duties.map((d) => d.people), [[], [], ['陳小明'], []]);
    assert.deepEqual(r.undecided, [{ date: '2026-10-04', role: '司琴' }, { date: '2026-10-04', role: '領唱' }]);
  });

  test('a reply with nothing 待定 says so with an empty list', async () => {
    await church();
    const r = await recognizeRoster({ ...deps, gemini: ok }, caller('editor'), call);
    assert.deepEqual(r.undecided, []);
  });

  test('the photo call asks the AI to tell them apart', async () => {
    await church();
    let sent = '';
    await recognizeRoster({ ...deps, gemini: async (p) => { sent = p; return ok(p, []); } }, caller('editor'), call);
    assert.match(sent, /空白填 "people": \[\]/);
    assert.match(sent, /填 "people": \["待定"\]/);
  });

  test('pasted JSON tells them apart only for an app that reads it so', async () => {
    await church();
    const older = await photoPrompt(deps, caller('editor'), { churchId: 'C1', serviceType: 'sunday' });
    assert.doesNotMatch(older.prompt, /\["待定"\]/);
    assert.match(older.prompt, /空白或.*填 "people": \[\]/);
    const newer = await photoPrompt(deps, caller('editor'), { churchId: 'C1', serviceType: 'sunday', undecided: true });
    assert.match(newer.prompt, /填 "people": \["待定"\]/);
  });
});

describe('a duty the sheet leaves out of a day is a blank one (#275)', () => {
  beforeEach(clearFirestore);

  const duty = (role: string, ...people: string[]) => ({ role, people });
  /** The duties of each row the app gets back when the model read [rows]. */
  const recognized = async (rows: unknown[], uid = 'editor', duties = ['司會', '司琴', '謝飯']) => {
    await church();
    await db.doc('churches/C1/settings/services').set({ services: [{ id: 'sunday', name: '聚會', duties }], ids: ['sunday'] });
    const gemini: Gemini = async () => ({ rows, inputTokens: 1, outputTokens: 1 });
    const r = await recognizeRoster({ ...deps, gemini }, caller(uid), { churchId: 'C1', serviceType: 'sunday', images: [image] });
    return (r.rows as { duties: { role: string; people: string[] }[] }[]).map((row) => row.duties);
  };
  const saturday = { date: '2026-11-07', duties: [duty('司會', '林同工'), duty('司琴', '李美玉'), duty('謝飯', '陳志豪')] };
  const wednesday = { date: '2026-11-04', duties: [duty('司會', '林同工'), duty('司琴', '李美玉')] };

  test('one somebody is on another day is added with nobody', async () => {
    assert.deepEqual(await recognized([wednesday, saturday]), [[...wednesday.duties, duty('謝飯')], saturday.duties]);
  });

  test('a day with none of the duties filled, a special one or an empty one, is left alone', async () => {
    const special = { date: '2026-11-11', duties: [duty('感恩見證主日', '王大華'), duty('司會')] };
    const empty = { date: '2026-11-18', duties: [] };
    const nobodyYet = { date: '2026-11-25', duties: [duty('司會', '待定')] };
    assert.deepEqual((await recognized([saturday, special, empty, nobodyYet])).slice(1), [special.duties, empty.duties, [duty('司會')]]);
  });

  test('a duty nobody is on in the whole import, or one the service does not have, is not added', async () => {
    const other = { date: '2026-11-07', duties: [duty('司會', '林同工'), duty('謝飯', '待定'), duty('招待', '陳志豪'), duty('司琴')] };
    assert.deepEqual(await recognized([wednesday, other]), [wednesday.duties, [duty('司會', '林同工'), duty('謝飯'), duty('招待', '陳志豪'), duty('司琴')]]);
  });

  test('one the day has, blank or 待定, stays as read', async () => {
    const days = [duty('謝飯'), duty('謝飯', '待定')].map((meal, i) => ({ date: `2026-11-0${4 + i}`, duties: [...wednesday.duties, meal] }));
    assert.deepEqual(await recognized([...days, saturday]), [[...wednesday.duties, duty('謝飯')], [...wednesday.duties, duty('謝飯')], saturday.duties]);
  });

  test('a day on two rows is one day', async () => {
    const meal = { date: '2026-11-04 ', duties: [duty('謝飯', '陳志豪')] };
    const piano = { date: '2026-11-07', duties: [duty('司琴', '李美玉')] };
    const host = { date: '2026-11-07', duties: [duty('司會', '林同工')] };
    assert.deepEqual(await recognized([wednesday, meal, piano, host]), [
      wednesday.duties,
      meal.duties,
      [...piano.duties, duty('謝飯')],
      host.duties,
    ]);
  });

  test('a duty written with other spaces, width or case is the one set', async () => {
    const week = { date: '2026-11-07', duties: [duty('PPT ', '陳志豪'), duty('司 會', '林同工')] };
    const next = { date: '2026-11-04', duties: [duty('司會', '林同工'), duty('ｐｐｔ')] };
    const third = { date: '2026-11-05', duties: [duty('司會', '林同工')] };
    assert.deepEqual(await recognized([week, next, third], 'editor', ['司會', 'ppt']), [
      week.duties,
      next.duties,
      [duty('司會', '林同工'), duty('ppt')],
    ]);
  });

  test('rows that are not as asked are passed on as they came', async () => {
    const odd = [null, { date: 5, duties: [duty('司會', '林同工')] }, { date: '2026-11-18' }];
    await church();
    const gemini: Gemini = async () => ({ rows: [saturday, ...odd], inputTokens: 1, outputTokens: 1 });
    const r = await recognizeRoster({ ...deps, gemini }, caller('editor'), { churchId: 'C1', serviceType: 'sunday', images: [image] });
    assert.deepEqual(r.rows.slice(1), odd);
  });


  // Apps before #263, and a 負責人 of only some duties, write a blank cell over what is saved.
  test('on a day already saved, only a duty it has with nobody is added', async () => {
    const days = ['2026-11-04', '2026-11-05', '2026-11-06'];
    const saved = [[duty('謝飯', '陳志豪')], [duty('司會', '林同工')], [duty('謝飯')]];
    await Promise.all(days.map((dateKey, i) => db.doc(`churches/C1/rosters/${dateKey}_sunday`).set({ type: 'sunday', dateKey, duties: saved[i] })));
    const read = days.map((date) => ({ date, duties: wednesday.duties }));
    assert.deepEqual(await recognized([...read, saturday]), [
      wednesday.duties,
      wednesday.duties,
      [...wednesday.duties, duty('謝飯')],
      saturday.duties,
    ]);
  });

  // The app asks 「招待員 is 招待?」 only while no day has both.
  test('not on a day with a name near it that the service does not have', async () => {
    const other = { date: '2026-11-04', duties: [duty('司會', '林同工'), duty('招待員', '王大華')] };
    const week = { date: '2026-11-07', duties: [duty('司會', '林同工'), duty('招待', '陳志豪')] };
    assert.deepEqual(await recognized([other, week], 'editor', ['司會', '招待']), [other.duties, week.duties]);
  });


  test('a row whose date is not one is passed on as it came', async () => {
    const odd = ['2026/11/04', '2026-02-30'].map((date) => ({ date, duties: wednesday.duties }));
    assert.deepEqual((await recognized([saturday, ...odd])).slice(1), [wednesday.duties, wednesday.duties]);
  });

  test('a name one character off one the service has keeps that one off the day', async () => {
    const other = { date: '2026-11-04', duties: [duty('司會', '林同工'), duty('接待', '王大華')] };
    const week = { date: '2026-11-07', duties: [duty('司會', '林同工'), duty('招待', '陳志豪')] };
    assert.deepEqual(await recognized([other, week], 'editor', ['司會', '招待']), [other.duties, week.duties]);
  });

  test('two duties of the service with names near each other are still two', async () => {
    const first = { date: '2026-11-04', duties: [duty('音控', '林同工')] };
    const second = { date: '2026-11-07', duties: [duty('音控二', '陳志豪')] };
    assert.deepEqual(await recognized([first, second], 'editor', ['音控', '音控二']), [
      [...first.duties, duty('音控二')],
      [...second.duties, duty('音控')],
    ]);
  });

  test('a blank one added is not listed as 待定', async () => {
    await church();
    const rows = [
      { date: '2026-11-04', duties: [duty('司會', '林同工')] },
      { date: '2026-11-07', duties: [duty('司會', '待定'), duty('司琴', '李美玉')] },
    ];
    const gemini: Gemini = async () => ({ rows, inputTokens: 1, outputTokens: 1 });
    const r = await recognizeRoster({ ...deps, gemini }, caller('editor'), { churchId: 'C1', serviceType: 'sunday', images: [image] });
    assert.deepEqual((r.rows as { duties: unknown[] }[]).map((row) => row.duties), [
      [duty('司會', '林同工'), duty('司琴')],
      [duty('司會'), duty('司琴', '李美玉')],
    ]);
    assert.deepEqual(r.undecided, [{ date: '2026-11-07', role: '司會' }]);
  });

});

describe('photoQuota', () => {
  beforeEach(clearFirestore);
  test('members see remaining photos; outsiders are refused', async () => {
    await church();
    await db.doc('churches/C1/usage/2026-10').set({ photos: 7 });
    const q = await photoQuota(deps, caller('staff'), { churchId: 'C1' });
    assert.deepEqual(q, { remaining: PHOTOS_PER_MONTH - 7, limit: PHOTOS_PER_MONTH, platformOpen: true });
    await rejectsWith(photoQuota(deps, caller('other'), { churchId: 'C1' }), 'permissionDenied');
  });

  test('a closed church has no quota to show', async () => {
    await church();
    for (const status of ['suspended', 'deleted']) {
      await db.doc('churches/C1').update({ status });
      await rejectsWith(photoQuota(deps, caller('staff'), { churchId: 'C1' }), 'churchClosed');
    }
  });
});

describe('buildPrompt', () => {
  test('uses canonical palette events and transcribes names without guessing an identity', () => {
    const p = buildPrompt({
      service: { id: 'sunday', name: '主日', duties: ['司會'] },
      names: ['陳小明'], today: '2026-10-02',
    });
    assert.match(p, /"events":\[\{"name":"聖餐","color":0\}\]/);
    assert.match(p, /不要還原簡稱/);
    assert.doesNotMatch(p, /字形最接近|整欄不要輸出/);
    assert.match(p, /今天是 2026-10-02/);
  });

  test('an English (or Japanese, or Korean) roster is read as written, not translated into Chinese', () => {
    const p = buildPrompt({ service: { id: 'sunday', name: 'Sunday Service', duties: ['Piano'] }, names: ['Amy'], today: '2026-10-02' });
    assert.match(p, /照原文辨識，不要翻譯/);
    const empty = /空白或(.*)填 "people": \[\]/.exec(p)?.[1] ?? '';
    for (const language of LANGUAGES) {
      assert.equal(empty.split(`「${words(language).placeholder}」`).length, 2, `${language}'s, once`);
    }
  });
});

describe('geminiClient', () => {
  const vertex = { project: 'p1', accessToken: async () => 'SECRET-TOKEN-123' };

  test('calls Gemini on Vertex AI in the project, signed with the service account', async (t) => {
    const fetch = t.mock.method(globalThis, 'fetch', async () =>
      Response.json({
        candidates: [{ content: { parts: [{ text: '[]' }] } }],
        usageMetadata: { promptTokenCount: 10, candidatesTokenCount: 2 },
      }),
    );
    const r = await geminiClient(vertex, ['gemini-x'])('prompt', [image]);
    assert.deepEqual(r, { rows: [], calendarEvents: [], inputTokens: 10, outputTokens: 2 });
    const [url, init] = fetch.mock.calls[0].arguments as [string, RequestInit];
    assert.equal(
      url,
      'https://aiplatform.googleapis.com/v1/projects/p1/locations/global/publishers/google/models/gemini-x:generateContent',
    );
    assert.equal((init.headers as Record<string, string>).authorization, 'Bearer SECRET-TOKEN-123');
  });

  test('thinking tokens count as output, which is how Vertex bills them', async (t) => {
    t.mock.method(globalThis, 'fetch', async () =>
      Response.json({
        candidates: [{ content: { parts: [{ text: '[]' }] } }],
        usageMetadata: { promptTokenCount: 10, candidatesTokenCount: 2, thoughtsTokenCount: 5 },
      }),
    );
    const r = await geminiClient(vertex, ['gemini-x'])('prompt', [image]);
    assert.equal(r.outputTokens, 7);
  });

  test('requests the same typed photo and pasted JSON event contract', async (t) => {
    const fetch = t.mock.method(globalThis, 'fetch', async () => Response.json({
      candidates: [{ content: { parts: [{ text: '{"rows":[{"date":"2026-10-18","duties":[],"events":[{"name":"聖餐","color":5}]}],"calendarEvents":[{"title":"受洗","date":"2026-10-18","confidence":"low"}]}' }] } }],
    }));
    const result = await geminiClient(vertex, ['gemini-x'])('prompt', [image]);
    assert.deepEqual(result.rows, [{date: '2026-10-18', duties: [], events: [{name: '聖餐', color: 5}]}]);
    const request = JSON.parse((fetch.mock.calls[0].arguments[1] as RequestInit).body as string);
    assert.deepEqual(result.calendarEvents, [{ title: '受洗', date: '2026-10-18', confidence: 'low' }]);
    const schema = request.generationConfig.responseSchema.properties;
    assert.deepEqual(Object.keys(schema.calendarEvents.items.properties).sort(), [
      'allDay', 'confidence', 'date', 'endDate', 'endTime', 'notes', 'startTime', 'title',
    ]);
    // Gemini writes fields in this order, and with none given by name: endTime
    // came before startTime, and what it left for later landed in startTime.
    assert.deepEqual(schema.calendarEvents.items.propertyOrdering, [
      'title', 'date', 'endDate', 'startTime', 'endTime', 'allDay', 'notes', 'confidence',
    ]);
    const event = schema.rows.items.properties.events.items;
    assert.deepEqual(event.required, ['name']); // no color = 每週主題
    assert.equal(event.properties.color.type, 'INTEGER');
    assert.equal(event.properties.color.minimum, 0);
    assert.equal(event.properties.color.maximum, 5);
    // the format rules the prompt no longer repeats live in the field descriptions
    assert.match(event.properties.color.description, /0.*5.*色票.*不是 RGB/);
    assert.match(event.properties.name.description, /「 · 」/);
    const row = schema.rows.items;
    assert.match(row.properties.date.description, /YYYY-MM-DD/);
    assert.match(row.description, /同一天只出現一次/);
    const duty = row.properties.duties.items.properties;
    assert.match(duty.role.description, /服事項目/);
    assert.match(duty.people.description, /只放人的名字/);
    assert.match(schema.rows.description, /服事表/);
  });

  test('a bare array from the model is rows alone', async (t) => {
    t.mock.method(globalThis, 'fetch', async () => Response.json({
      candidates: [{ content: { parts: [{ text: '[{"date":"2026-10-18","duties":[]}]' }] } }],
    }));
    const r = await geminiClient(vertex, ['gemini-x'])('prompt', [image]);
    assert.equal(r.rows.length, 1);
    assert.deepEqual(r.calendarEvents, []);
  });

  test('asks for little thinking: reading a sheet needs none, and it took up to a minute', async (t) => {
    const fetch = t.mock.method(globalThis, 'fetch', async () => Response.json({
      candidates: [{ content: { parts: [{ text: '[]' }] } }],
    }));
    await geminiClient(vertex, ['gemini-x'])('prompt', [image]);
    const request = JSON.parse((fetch.mock.calls[0].arguments[1] as RequestInit).body as string);
    assert.deepEqual(request.generationConfig.thinkingConfig, { thinkingLevel: 'LOW' });
  });

  test('Gemini 4 is tried first, then 3.8; none that Vertex retires soon', () => {
    // gemini-3.7-flash goes 2027-01-28.
    assert.deepEqual(DEFAULT_MODELS, ['gemini-helium', 'gemini-4-hydrogen', 'gemini-3.8-flash']);
  });

  test('non-canonical fenced output fails explicitly instead of being silently downgraded', async (t) => {
    t.mock.method(globalThis, 'fetch', async () => Response.json({
      candidates: [{ content: { parts: [{ text: '```json\n[]\n```' }] } }],
    }));
    await rejectsWith(geminiClient(vertex, ['gemini-x'])('prompt', [image]), 'unknown');
  });

  test('a refused call says unavailable and logs why', async (t) => {
    t.mock.method(globalThis, 'fetch', async () =>
      Response.json({ error: { code: 403, message: 'Vertex AI API has not been used in project p1.' } }, { status: 403 }),
    );
    const warn = t.mock.method(console, 'warn', () => {});
    await rejectsWith(geminiClient(vertex, ['gemini-x'])('prompt', [image]), 'unavailable');
    const logged = warn.mock.calls.map((c) => c.arguments.join(' ')).join('\n');
    assert.match(logged, /403/);
    assert.match(logged, /Vertex AI API has not been used/);
    assert.doesNotMatch(logged, /SECRET-TOKEN-123/, 'the token is never logged');
  });
});

describe('when a model fails, the next one is asked', () => {
  const vertex = { project: 'p1', accessToken: async () => 'token' };
  const xlsx = { mimeType: XLSX, data: '' };
  const models = ['gemini-helium', 'gemini-4-hydrogen', 'gemini-3.8-flash'];
  const reply = (text: string, finishReason = 'STOP') =>
    Response.json({
      candidates: [{ content: { parts: [{ text }] }, finishReason }],
      usageMetadata: { promptTokenCount: 10, candidatesTokenCount: 2, thoughtsTokenCount: 1 },
    });
  const read = () => reply('{"rows":[{"date":"2026-10-04","duties":[]}],"calendarEvents":[]}');
  /** Answers each model's call in turn by [answers], and lists who was asked and when. */
  const vertexSays = (t: TestContext, answer: (model: string, signal: AbortSignal) => Response | Promise<Response>) => {
    const asked: string[] = [];
    t.mock.method(console, 'warn', () => {});
    t.mock.method(globalThis, 'fetch', async (url: string, init: RequestInit) => {
      const model = /models\/([^:]+):/.exec(url)![1];
      asked.push(model);
      return answer(model, init.signal!);
    });
    return asked;
  };
  const hang = (signal: AbortSignal) =>
    new Promise<Response>((_, reject) => signal.addEventListener('abort', () => reject(new Error('aborted'))));

  const failures: [string, () => Response][] = [
    ...[400, 403, 404, 429, 500, 502, 503, 504].map((status): [string, () => Response] => [`a ${status}`, () => new Response('no', { status })]),
    ['no connection', () => { throw new TypeError('fetch failed'); }],
    ['a connection lost half way', () => new Response(new ReadableStream({ start: (c) => c.error(new Error('reset')) }))],
    ['an answer that is not JSON', () => reply('看不清楚')],
    ['an answer without rows', () => reply('{}')],
    ['an answer cut short that still parses', () => reply('{"rows":[],"calendarEvents":[]}', 'MAX_TOKENS')],
    ['no answer, the prompt blocked', () => Response.json({ promptFeedback: { blockReason: 'OTHER' } })],
  ];
  for (const [what, failure] of failures) {
    test(`after ${what}`, async (t) => {
      const asked = vertexSays(t, (model) => (model === 'gemini-3.8-flash' ? read() : failure()));
      const r = await geminiClient(vertex, models)('prompt', [image]);
      assert.equal(r.rows.length, 1);
      assert.deepEqual(asked, models);
    });
  }

  test('what each answer cost is added up, read or not', async (t) => {
    vertexSays(t, (model) => (model === 'gemini-3.8-flash' ? read() : reply('看不清楚')));
    const r = await geminiClient(vertex, models)('prompt', [image]);
    assert.deepEqual([r.inputTokens, r.outputTokens], [30, 9]);
  });

  test('a Word or Excel file is only sent to models that take one', async (t) => {
    const asked = vertexSays(t, (model) => (model === 'gemini-4-hydrogen' ? read() : new Response('no', { status: 403 })));
    assert.equal((await geminiClient(vertex, models)('prompt', [xlsx])).rows.length, 1);
    assert.deepEqual(asked, ['gemini-helium', 'gemini-4-hydrogen']);
  });

  test('one none of them reads is unavailable, whatever they answered: the app then asks for a PDF', async (t) => {
    for (const failure of [() => reply('看不清楚'), () => new Response('no', { status: 400 })]) {
      const asked = vertexSays(t, failure);
      await rejectsWith(geminiClient(vertex, models)('prompt', [xlsx]), 'unavailable');
      assert.deepEqual(asked, ['gemini-helium', 'gemini-4-hydrogen']);
    }
    vertexSays(t, read);
    await rejectsWith(geminiClient(vertex, ['gemini-3.8-flash'])('prompt', [xlsx]), 'unavailable');
  });

  /** Runs the clock [call] waits on until it settles; the seconds it took. */
  const clock = async (t: TestContext, call: () => Promise<unknown>) => {
    t.mock.timers.enable({ apis: ['setTimeout', 'Date'] });
    let settled = false;
    const done = call().catch((e) => e).finally(() => (settled = true));
    let seconds = 0;
    for (; !settled && seconds < 300; seconds++) {
      for (let i = 0; i < 20; i++) await new Promise((r) => setImmediate(r));
      if (settled) break;
      t.mock.timers.tick(1000);
    }
    return { seconds, result: await done };
  };

  test('those that were only busy are asked again, 3 and then 10 seconds later', async (t) => {
    const asked = vertexSays(t, (model) => new Response('busy', { status: model === 'gemini-helium' ? 503 : 429 }));
    const { seconds, result } = await clock(t, () => geminiClient(vertex, models)('prompt', [xlsx]));
    assert.equal(result.message, 'unavailable');
    assert.deepEqual(asked, ['gemini-helium', 'gemini-4-hydrogen', 'gemini-helium', 'gemini-helium']);
    assert.ok(seconds >= 13 && seconds < 16, `${seconds}`);
  });

  test('one that hangs leaves the last model time to read it', async (t) => {
    const asked = vertexSays(t, async (model, signal) => {
      if (model !== 'gemini-3.8-flash') return hang(signal);
      await new Promise((r) => setTimeout(r, 60_000));
      return read();
    });
    const { seconds, result } = await clock(t, () => geminiClient(vertex, models)('prompt', [image]));
    assert.equal(result.rows?.length, 1);
    // The one between would only have hung too, or had too little time.
    assert.deepEqual(asked, ['gemini-helium', 'gemini-3.8-flash']);
    assert.ok(seconds < 165, `${seconds}`);
  });

  test('one passed over for want of time is asked once the last has failed at once', async (t) => {
    const slowly = (seconds: number, answer: () => Response) =>
      new Promise<Response>((r) => setTimeout(() => r(answer()), seconds * 1000));
    for (const status of [429, 404, 500, 503]) {
      for (const first of [(signal: AbortSignal) => hang(signal), () => slowly(80, () => reply('看不清楚'))]) {
        await t.test(`${status}`, async (t) => {
          const asked = vertexSays(t, async (model, signal) => {
            if (model === 'gemini-helium') return first(signal);
            if (model === 'gemini-3.8-flash') return new Response('no', { status });
            return slowly(40, read);
          });
          const { seconds, result } = await clock(t, () => geminiClient(vertex, models)('prompt', [image]));
          assert.equal(result.rows?.length, 1);
          assert.deepEqual(asked, ['gemini-helium', 'gemini-3.8-flash', 'gemini-4-hydrogen']);
          assert.ok(seconds <= 160, `${seconds}`);
        });
      }
    }
  });

  test('one passed over is not asked when too little time is left', async (t) => {
    const asked = vertexSays(t, async (model, signal) => {
      if (model === 'gemini-helium') return hang(signal);
      await new Promise((r) => setTimeout(r, 55_000));
      return new Response('no', { status: 500 });
    });
    const { seconds, result } = await clock(t, () => geminiClient(vertex, models)('prompt', [image]));
    assert.ok(result instanceof Error);
    assert.deepEqual(asked, ['gemini-helium', 'gemini-3.8-flash']);
    assert.ok(seconds <= 160, `${seconds}`);
  });

  test('however they fail, it answers within 160 seconds', async (t) => {
    const slowThen = (seconds: number, answer: () => Response) => (_: string, signal: AbortSignal) =>
      Promise.race([hang(signal), new Promise<Response>((r) => setTimeout(() => r(answer()), seconds * 1000))]);
    for (const [answer, images] of [
      [(_: string, signal: AbortSignal) => hang(signal), [image]],
      [(_: string, signal: AbortSignal) => hang(signal), [xlsx]],
      [slowThen(80, () => reply('看不清楚')), [image]],
      [slowThen(50, () => new Response('busy', { status: 503 })), [image]],
      [slowThen(50, () => new Response('busy', { status: 503 })), [xlsx]],
      // The one passed over hangs too.
      [(model: string, signal: AbortSignal) => (model === 'gemini-3.8-flash' ? new Response('no', { status: 429 }) : hang(signal)), [image]],
    ] as const) {
      await t.test('', async (t) => {
        vertexSays(t, answer);
        const { seconds, result } = await clock(t, () => geminiClient(vertex, models)('prompt', [...images]));
        assert.ok(result instanceof Error);
        assert.ok(seconds <= 160, `${seconds}`);
      });
    }
  });
});

describe('geminiModels', () => {
  test('GEMINI_MODELS, comma separated, in order; the pinned ones when it names none', () => {
    assert.deepEqual(geminiModels('gemini-a,gemini-b'), ['gemini-a', 'gemini-b']);
    assert.deepEqual(geminiModels(' gemini-a , ,gemini-b,'), ['gemini-a', 'gemini-b']);
    assert.deepEqual(geminiModels(undefined), DEFAULT_MODELS);
    assert.deepEqual(geminiModels(' , '), DEFAULT_MODELS);
  });
});
