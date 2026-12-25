import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';

import { officeRefusal } from '../src/officeCheck.js';
import { fillMergedCells } from '../src/wordMerges.js';
import { DOCX, unzip, word, zip } from './officeFixtures.js';

const p = (text: string) => `<w:p>${text ? `<w:r><w:t>${text}</w:t></w:r>` : ''}</w:p>`;
const td = (inside: string, props = '') => `<w:tc><w:tcPr><w:tcW w:w="665" w:type="dxa"/>${props}</w:tcPr>${inside}</w:tc>`;
const cell = (text: string, props = '') => td(p(text), props);
const top = (text: string, props = '') => cell(text, `${props}<w:vMerge w:val="restart"/>`);
/** A cell the one above goes on into: Word writes it with an empty paragraph. */
const under = (props = '') => cell('', `${props}<w:vMerge/>`);
const wide = (n: number) => `<w:gridSpan w:val="${n}"/>`;
const tr = (...cells: string[]) => `<w:tr><w:trPr/>${cells.join('')}</w:tr>`;
const table = (...rows: string[]) => `<w:tbl><w:tblPr/><w:tblGrid/>${rows.join('')}</w:tbl>`;

const xmlOf = (bytes: Buffer) => unzip(bytes, 'word/document.xml').toString();
function filled(body: string): string {
  const after = fillMergedCells(word(body));
  assert.ok(Buffer.isBuffer(after));
  return xmlOf(after);
}
/** What each cell says, by row, of a document with no table inside another. */
const says = (xml: string) =>
  xml.split('<w:tr>').slice(1).map((row) => row.split('<w:tc>').slice(1).map((c) => c.replace(/<[^>]*>/g, '')));

test('a cell merged over two rows says its name in both, and is merged no more', () => {
  const xml = filled(table(tr(cell('1/3'), top('王大偉'), cell('李美玉')), tr(cell('1/10'), under(), cell('張美珍'))));
  assert.deepEqual(says(xml), [
    ['1/3', '王大偉', '李美玉'],
    ['1/10', '王大偉', '張美珍'],
  ]);
  // Gemini misreads the row as long as the second cell is still said to be merged (2026-12-25).
  assert.doesNotMatch(xml, /<w:vMerge\/>/);
});

test('over three rows it is in all three, and the cells after it that are really blank stay blank', () => {
  const xml = filled(
    table(
      tr(cell('1/3'), top('王大偉')),
      tr(cell('1/10'), under()),
      tr(cell('1/17'), under()),
      tr(cell('1/24'), cell('')),
      tr(cell('1/31'), top('陳志明')),
      tr(cell('2/7'), under()),
      tr(cell('2/14'), top('吳淑芬')),
      tr(cell('2/21'), under()),
    ),
  );
  assert.deepEqual(says(xml).map((r) => r[1]), ['王大偉', '王大偉', '王大偉', '', '陳志明', '陳志明', '吳淑芬', '吳淑芬']);
});

test('one merged while blank stays blank, whatever is above or beside it', () => {
  const xml = filled(table(tr(cell('1/3'), cell('王大偉')), tr(cell('1/10'), top('')), tr(cell('1/17'), under())));
  assert.deepEqual(says(xml), [['1/3', '王大偉'], ['1/10', ''], ['1/17', '']]);
});

test('the document is found by the name Word online gives it too', () => {
  const body = unzip(word(table(tr(top('王大偉')), tr(under()))), 'word/document.xml');
  const after = fillMergedCells(zip([{ name: 'word/document2.xml', body }]));
  assert.ok(Buffer.isBuffer(after));
  assert.deepEqual(says(unzip(after, 'word/document2.xml').toString()), [['王大偉'], ['王大偉']]);
});

test('with nothing merged down, the file is the very same', () => {
  const plain = word(table(tr(cell('一月', wide(3))), tr(cell('1/3'), cell('王大偉'), cell('')), tr(cell('1/10'), cell(''), top('李美玉'))));
  assert.equal(fillMergedCells(plain), plain);
});

test('one merged across and down is in the right column of each row, as wide as it was', () => {
  const xml = filled(
    table(
      tr(cell('一月', wide(5))),
      tr(cell('1/3'), top('王大偉', wide(2)), cell('李美玉'), top('陳志明')),
      // The first two are one cell here, the third is blank: the columns are not the cells' own count.
      tr(cell('1/10'), under(wide(2)), cell(''), under()),
      tr(cell('特別', wide(3)), cell('張美珍'), under()),
    ),
  );
  assert.deepEqual(says(xml), [
    ['一月'],
    ['1/3', '王大偉', '李美玉', '陳志明'],
    ['1/10', '王大偉', '', '陳志明'],
    ['特別', '張美珍', '陳志明'],
  ]);
  assert.equal(xml.match(/<w:gridSpan w:val="2"\/>/g)!.length, 2);
});

test('a row that starts further in is still matched by column', () => {
  const xml = filled(
    table(
      tr(cell('1/3'), top('王大偉'), top('李美玉')),
      `<w:tr><w:trPr><w:gridBefore w:val="1"/></w:trPr>${under()}${under()}</w:tr>`,
    ),
  );
  assert.deepEqual(says(xml)[1], ['王大偉', '李美玉']);
});

test('one said to go on from a cell that is not there, or not as wide, is left as it is', () => {
  const odd = word(
    table(
      tr(under(), top('王大偉', wide(2)), cell('李美玉')),
      tr(cell('1/10'), under(), cell(''), under()),
    ) + table(tr(cell('1/17'), under(), cell('')) ),
  );
  assert.equal(fillMergedCells(odd), odd);
});

test('all that is in the cell goes along: a link, a line break, several people; the rest of the file is untouched', () => {
  const inside =
    '<w:p><w:hyperlink r:id="rId9"><w:r><w:t>王大偉</w:t></w:r></w:hyperlink><w:r><w:br/><w:t xml:space="preserve">李美玉 &amp; 陳志明</w:t></w:r></w:p>' +
    p('張美珍／黃建宏');
  const link = '<w:p><w:hyperlink r:id="rId9"><w:r><w:t>連結</w:t></w:r></w:hyperlink></w:p>';
  const before = `${link}${table(tr(cell('1/3'), td(inside, '<w:vMerge w:val="restart"/>')), tr(cell('1/10'), 'X'))}${link}`;
  assert.equal(
    filled(before.replace('X', under('<w:shd w:fill="FFF2CC"/>'))),
    xmlOf(word(before.replace('X', td(inside, '<w:shd w:fill="FFF2CC"/>')))),
  );
});

test('a table inside a cell is a table of its own, and goes along when its cell is merged', () => {
  const inner = (second: string) => table(tr(top('王大偉'), cell('音控')), tr(second, cell('投影')));
  const outer = (a: string, second: string) => table(tr(cell('1/3'), td(a + p(''), '<w:vMerge w:val="restart"/>')), tr(cell('1/10'), second));
  const done = inner(cell('王大偉'));
  assert.equal(filled(outer(inner(under()), under())), xmlOf(word(outer(done, td(done + p(''))))));
});

test('a merge that a tracked change did away with is not one', () => {
  const was = '<w:tcPrChange w:id="1"><w:tcPr><w:gridSpan w:val="2"/><w:vMerge/></w:tcPr></w:tcPrChange>';
  const rowWas = '<w:trPr><w:trPrChange w:id="2"><w:trPr><w:gridBefore w:val="1"/></w:trPr></w:trPrChange></w:trPr>';
  const xml = filled(
    table(tr(top('王大偉'), top('李美玉'), cell('陳志明')), `<w:tr>${rowWas}${cell('', was)}${under(was)}${cell('')}</w:tr>`),
  );
  assert.deepEqual(says(xml)[1], ['', '李美玉', '']);
});

const MERGED = table(tr(cell('1/3'), top('王大偉')), tr(cell('1/10'), under()));

test('one with a row that a tracked change deletes is left as it is: the name in that row is nobody\'s', () => {
  const gone = '<w:tc><w:tcPr><w:vMerge w:val="restart"/></w:tcPr><w:p><w:del w:id="2"><w:r><w:delText>甲</w:delText></w:r></w:del></w:p></w:tc>';
  for (const del of ['<w:del w:id="1" w:author="a"/>', '<w:cantSplit/><w:del w:id="1"></w:del>']) {
    const file = word(table(tr(top('乙')), `<w:tr><w:trPr>${del}</w:trPr>${gone}</w:tr>`, tr(under())));
    assert.equal(fillMergedCells(file), file, del);
  }
});

test('one with a cell that a tracked change deletes is left as it is', () => {
  const gone = '<w:tc><w:tcPr><w:cellDel w:id="1" w:author="a"/><w:vMerge w:val="restart"/></w:tcPr><w:p><w:r><w:t>甲</w:t></w:r></w:p></w:tc>';
  const file = word(table(tr(top('乙')), tr(gone), tr(under())));
  assert.equal(fillMergedCells(file), file);
});

test('words deleted inside a cell, or a row deletion only in what a change replaced, do not stop it', () => {
  const words = '<w:p><w:pPr><w:rPr><w:del w:id="3"/></w:rPr></w:pPr><w:del w:id="4"><w:r><w:delText>甲</w:delText></w:r></w:del></w:p>';
  const was = '<w:trPr><w:trPrChange w:id="5"><w:trPr><w:del w:id="6"/></w:trPr></w:trPrChange></w:trPr>';
  const xml = filled(table(tr(td(words)), tr(top('乙')), `<w:tr>${was}${under()}</w:tr>`));
  assert.deepEqual(says(xml).slice(1), [['乙'], ['乙']]);
});

test('one that says "continue" outright goes on like one that says nothing', () => {
  const xml = filled(table(tr(top('王大偉')), tr(cell('', '<w:vMerge w:val="continue"/>')), tr(cell('', '<w:vMerge w:val="continue"></w:vMerge>'))));
  assert.deepEqual(says(xml), [['王大偉'], ['王大偉'], ['王大偉']]);
});

test('a cell or a row inside a content control is still in its place', () => {
  const sdt = (inside: string) => `<w:sdt><w:sdtPr/><w:sdtContent>${inside}</w:sdtContent></w:sdt>`;
  const body = (second: string) =>
    table(tr(cell('1/3'), sdt(top('王大偉')), cell('李美玉')), sdt(tr(cell('1/10'), sdt(second), cell(''))));
  assert.equal(filled(body(under())), xmlOf(word(body(cell('王大偉')))));
});

test('one whose tables do not close, or not in order, is left as it is', () => {
  for (const body of [
    MERGED.replace('</w:tbl>', ''),
    MERGED.replace('</w:tr>', ''),
    `${MERGED}</w:tc>`,
    `${MERGED}</w:tr></w:tbl>`,
    `${MERGED}<w:tr>`,
    `${MERGED}<w:tc>`,
    MERGED.replace('<w:tr>', '<w:tbl><w:tr>'),
    MERGED.replace('</w:tcPr>', ''),
    MERGED.replace('<w:tc>', '<w:tc/><w:tc>'),
  ]) {
    const broken = word(body);
    assert.equal(fillMergedCells(broken), broken, body);
  }
});

test('one with a DOCTYPE, a comment or CDATA, which Word does not write, is left as it is', () => {
  for (const odd of ['<!DOCTYPE x [<!ENTITY a "aaaa">]>', '<!-- <w:tbl> -->', '<![CDATA[<w:tc>]]>']) {
    const file = word(odd + MERGED);
    assert.equal(fillMergedCells(file), file, odd);
  }
});

test('one whose document cannot be unpacked is left as it is', () => {
  const file = word(MERGED);
  const damaged = Buffer.from(file);
  const at = damaged.indexOf('word/document.xml') + 'word/document.xml'.length;
  damaged.fill(0xff, at, at + 40);
  const elsewhere = Buffer.from(file);
  elsewhere.writeUInt32LE(0xfffffff0, elsewhere.lastIndexOf('word/document.xml') - 4);
  const noDocument = zip([{ name: 'word/styles.xml' }]);
  for (const one of [damaged, elsewhere, noDocument]) assert.equal(fillMergedCells(one), one);
});

test('one that unpacks to more than it says, or would once filled, is too large, and soon known to be', () => {
  const mb = 1024 * 1024;
  const start = performance.now();
  assert.equal(fillMergedCells(zip([{ name: 'word/document.xml', body: Buffer.alloc(21 * mb, 0x20), claims: 100 }])), 'tooLarge');
  // 1 MB of text over 5,000 rows.
  const long = table(tr(top('王'.repeat(mb / 3))), ...Array.from({ length: 5000 }, () => tr(under())));
  assert.equal(fillMergedCells(word(long)), 'tooLarge');
  // Each table, one in the other, says all inside it twice.
  let twice = p('王大偉');
  for (let i = 0; i < 40; i++) twice = table(tr(td(twice, '<w:vMerge w:val="restart"/>')), tr(under()));
  assert.equal(fillMergedCells(word(twice)), 'tooLarge');
  assert.ok(performance.now() - start < 5000);
});

test('one with tables inside each other deeper than any roster has is left as it is', () => {
  const inside = (levels: number) => {
    let body = MERGED;
    for (let i = 1; i < levels; i++) body = table(tr(td(body)));
    return word(body);
  };
  assert.ok(!(fillMergedCells(inside(60)) as Buffer).equals(inside(60)));
  const deep = inside(70);
  assert.equal(fillMergedCells(deep), deep);
});

test('one made to be slow to read is not', () => {
  const n = 100_000;
  const start = performance.now();
  for (const body of [
    '<w:tbl><w:tr><w:tc>'.repeat(n),
    '<w:tbl><w:tr><w:tc>'.repeat(n) + '</w:tc></w:tr></w:tbl>'.repeat(n),
    '<w:tc '.repeat(n * 5),
    '<!--'.repeat(n * 5),
    table(...Array.from({ length: n }, () => tr(under()))),
    MERGED.repeat(n / 10),
  ]) {
    fillMergedCells(word(body));
  }
  assert.ok(performance.now() - start < 10_000, `${performance.now() - start} ms`);
});

test('the filled file is a sound zip, whichever way it was packed, and every other part as it was', () => {
  const body = unzip(word(MERGED), 'word/document.xml');
  const file = zip([
    { name: 'word/styles.xml', body: Buffer.from('<w:styles/>') },
    { name: 'word/document.xml', body, flags: 8 },
    { name: 'word/media/照片.png', body: Buffer.from('照片'), flags: 8 },
  ]);
  const after = fillMergedCells(file);
  assert.ok(Buffer.isBuffer(after));
  assert.deepEqual(says(xmlOf(after))[1], ['1/10', '王大偉']);
  assert.equal(officeRefusal(after, DOCX), null);
  assert.equal(unzip(after, 'word/styles.xml').toString(), '<w:styles/>');
  assert.equal(unzip(after, 'word/media/照片.png').toString(), '照片');
  const dir = mkdtempSync(join(tmpdir(), 'word-'));
  try {
    writeFileSync(join(dir, 'a.docx'), after);
    const { stdout, status } = spawnSync('unzip', ['-t', join(dir, 'a.docx'), 'word/document.xml'], { encoding: 'utf8' });
    assert.equal(status, 0, stdout);
  } finally {
    rmSync(dir, { recursive: true });
  }
});
