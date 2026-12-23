import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const root = join(dirname(fileURLToPath(import.meta.url)), '../..');
const pages = ['support.html', 'zh-Hans/support.html', 'en/support.html', 'ja/support.html', 'ko/support.html'];

// The payment section's fine print, in every language: who handles the
// payment, that it takes a fee, and that what arrives is less.
test('every support page says ECPay takes a fee out of each payment', () => {
  for (const page of pages) {
    const html = readFileSync(join(root, 'landing', page), 'utf8');
    const on = html.slice(html.indexOf('<!-- payments:on -->'), html.indexOf('<!-- /payments:on -->'));
    const fine = [...on.matchAll(/<p class="fine">([^<]*)<\/p>/g)].map((m) => m[1]);
    assert.equal(fine.length, 1, `${page}: one line of fine print`);
    assert.match(fine[0], /綠界|绿界|ECPay/, `${page}: who handles the payment`);
    assert.match(fine[0], /[（(][^）)]+[）)]/, `${page}: the amount paid is not the amount received, in brackets`);
  }
});

// The script that fills in this month's support, run on a `platform/funding`
// as Firestore's REST returns it, with the page's elements stood in for.
async function costAmounts(page) {
  const html = readFileSync(join(root, 'landing', page), 'utf8');
  const script = [...html.matchAll(/<script>([\s\S]*?)<\/script>/g)].map((m) => m[1]).find((s) => s.includes('costs-list'));
  const lines = [];
  const element = () => ({ style: {}, firstElementChild: { style: {} }, classList: { add() {}, toggle() {} }, setAttribute() {}, addEventListener() {}, append(...all) { lines.push(...all); } });
  const elements = {};
  const line = (name, perMonth, per) => ({ mapValue: { fields: { name: { stringValue: name }, perMonth: { integerValue: perMonth }, per: { stringValue: per } } } });
  const fields = {
    month: { stringValue: '2026-10' },
    target: { integerValue: '1128' },
    costs: { arrayValue: { values: [line('a', '300', 'month'), line('b', '828', 'once')] } },
  };
  runInNewContext(script, {
    document: { documentElement: { lang: page.includes('/') ? page.split('/')[0] : 'zh-Hant' }, getElementById: (id) => (elements[id] ??= element()), createElement: element, querySelector: element, querySelectorAll: () => [] },
    fetch: async () => ({ ok: true, json: async () => ({ fields }) }),
    location: { search: '', pathname: '/support', hostname: 'marthasit.com' },
    history: { replaceState() {} },
    window: {},
    addEventListener() {},
    URLSearchParams,
    Date,
    Intl,
  });
  await new Promise((done) => setTimeout(done, 0));
  // The names and amounts; the rows holding them have no text of their own.
  return lines.map((l) => l.textContent).filter((t) => t !== undefined);
}

test('every support page says which cost is one-time', async () => {
  const once = {
    '': '一次性', 'zh-Hans/': '一次性', 'en/': 'one-time', 'ja/': '1回のみ', 'ko/': '1회',
    'it/': 'una tantum', 'de/': 'einmalig', 'es/': 'único', 'pt-PT/': 'único',
  };
  for (const [dir, word] of Object.entries(once)) {
    const sep = dir === 'ja/' ? '・' : ' · ';
    assert.deepEqual(await costAmounts(`${dir}support.html`), ['a', 'NT$300', 'b', `NT$828${sep}${word}`], dir);
  }
});
