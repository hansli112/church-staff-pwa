import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { test } from 'node:test';

import { header, hosting } from './hosting.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '../..');

// Where the consent question is asked: the EU, Iceland, Liechtenstein,
// Norway, the United Kingdom and Switzerland; the parts of the EU with a
// code of their own; Svalbard and Jan Mayen (Norway's law applies the
// GDPR there); Gibraltar and the Crown Dependencies.
const ASK = ('AT BE BG HR CY CZ DK EE FI FR DE GR HU IE IT LV LT LU MT NL PL PT RO SK SI ES SE ' +
  'IS LI NO SJ GB CH AX GF GP MQ MF RE YT GI JE GG IM').split(' ');
// ISO 3166-1 alpha-2, from the time zone database's copy of the list.
const ISO = readFileSync('/usr/share/zoneinfo/iso3166.tab', 'utf8')
  .split('\n').filter((line) => /^[A-Z]{2}\t/.test(line)).map((line) => line.slice(0, 2));

function build(t) {
  const web = mkdtempSync(join(tmpdir(), 'martha-regions-'));
  t.after(() => rmSync(web, { recursive: true, force: true }));
  return web;
}
const run = (web) => execFileSync(process.execPath, [join(root, 'scripts/regions.mjs'), web]);
const json = (web, path) => JSON.parse(readFileSync(join(web, path), 'utf8'));

test('an unknown country is asked', (t) => {
  const web = build(t);
  run(web);
  assert.deepEqual(json(web, 'region.json'), { ask: true });
});

test('every country but the European list has its own answer: not asked', (t) => {
  const web = build(t);
  run(web);
  assert.equal(ISO.length, 249);
  assert.equal(ASK.length, 44);
  const expected = ISO.filter((code) => !ASK.includes(code)).map((code) => `ALL_${code.toLowerCase()}`).sort();
  assert.deepEqual(readdirSync(join(web, 'i18n')).sort(), expected);
  // Nothing but region.json is ever different by country.
  for (const folder of expected) {
    assert.deepEqual(readdirSync(join(web, 'i18n', folder)), ['region.json'], folder);
    assert.deepEqual(json(web, `i18n/${folder}/region.json`), { ask: false }, folder);
  }
});

test('a build run again keeps no folder from before', (t) => {
  const web = build(t);
  mkdirSync(join(web, 'i18n/ALL_de'), { recursive: true });
  writeFileSync(join(web, 'i18n/ALL_de/region.json'), '{"ask":false}');
  run(web);
  assert.ok(!readdirSync(join(web, 'i18n')).includes('ALL_de'));
});

test('Hosting picks by country from i18n/, and nobody keeps the answer', () => {
  assert.deepEqual(hosting.i18n, { root: '/i18n' });
  assert.equal(header('/region.json', 'cache-control'), 'no-store');
});

test('a folder opened by its own address is left out of search results', () => {
  assert.equal(header('/i18n/ALL_tw/region.json', 'x-robots-tag'), 'noindex');
  assert.equal(header('/region.json', 'x-robots-tag'), 'noindex');
  assert.equal(header('/features', 'x-robots-tag'), undefined);
});
