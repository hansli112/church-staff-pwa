import { createHash } from 'node:crypto';
import { deflateSync } from 'node:zlib';

/** Small PDFs made here, so what is in each one can be read. */

const pageTree = (pages: number, count = pages) => [
  '<< /Type /Catalog /Pages 2 0 R >>',
  `<< /Type /Pages /Count ${count} /Kids [${Array.from({ length: pages }, (_, i) => `${i + 3} 0 R`).join(' ')}] >>`,
  ...Array.from({ length: pages }, () => '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] >>'),
];

/** A PDF of [pages] blank pages; [trailer] adds to its trailer. */
export function pdf(pages: number, trailer = '', count = pages): Buffer {
  const objects = pageTree(pages, count);
  let out = '%PDF-1.4\n';
  const offsets = objects.map((body, i) => {
    const at = out.length;
    out += `${i + 1} 0 obj\n${body}\nendobj\n`;
    return at;
  });
  const xref = out.length;
  out += `xref\n0 ${objects.length + 1}\n0000000000 65535 f \n`;
  out += offsets.map((at) => `${String(at).padStart(10, '0')} 00000 n \n`).join('');
  out += `trailer\n<< /Size ${objects.length + 1} /Root 1 0 R ${trailer}>>\nstartxref\n${xref}\n%%EOF\n`;
  return Buffer.from(out, 'latin1');
}

/** The same with its page tree compressed away (PDF 1.5, what Word and phones save). */
export function compressedPdf(pages: number, { count = pages, padding = 0 } = {}): Buffer {
  const objects = pageTree(pages, count);
  let at = 0;
  const index = objects.map((body, i) => {
    const entry = `${i + 1} ${at}`;
    at += body.length + 1;
    return entry;
  }).join(' ') + ' ';
  const body = Buffer.from(index + objects.join('\n'), 'latin1');
  const stream = deflateSync(Buffer.concat([body, Buffer.alloc(padding, ' ')]));
  const holder = objects.length + 1; // the object stream
  const table = holder + 1; // the cross-reference stream
  const head = Buffer.from('%PDF-1.5\n', 'latin1');
  const packed = Buffer.concat([
    Buffer.from(`${holder} 0 obj\n<< /Type /ObjStm /N ${objects.length} /First ${index.length} /Filter /FlateDecode /Length ${stream.length} >>\nstream\n`, 'latin1'),
    stream,
    Buffer.from('\nendstream\nendobj\n', 'latin1'),
  ]);
  const xref = head.length + packed.length;
  const row = (type: number, second: number, third: number) => {
    const b = Buffer.alloc(7);
    b.writeUInt8(type, 0);
    b.writeUInt32BE(second, 1);
    b.writeUInt16BE(third, 5);
    return b;
  };
  const rows = Buffer.concat([
    row(0, 0, 65535),
    ...objects.map((_, i) => row(2, holder, i)),
    row(1, head.length, 0),
    row(1, xref, 0),
  ]);
  return Buffer.concat([
    head,
    packed,
    Buffer.from(`${table} 0 obj\n<< /Type /XRef /Size ${table + 1} /Root 1 0 R /W [1 4 2] /Length ${rows.length} >>\nstream\n`, 'latin1'),
    rows,
    Buffer.from(`\nendstream\nendobj\nstartxref\n${xref}\n%%EOF\n`, 'latin1'),
  ]);
}

const rc4 = (key: Buffer, data: Buffer) => {
  const s = Array.from({ length: 256 }, (_, i) => i);
  for (let i = 0, j = 0; i < 256; i++) {
    j = (j + s[i] + key[i % key.length]) & 255;
    [s[i], s[j]] = [s[j], s[i]];
  }
  let i = 0;
  let j = 0;
  return Buffer.from(data.map((byte) => {
    i = (i + 1) & 255;
    j = (j + s[i]) & 255;
    [s[i], s[j]] = [s[j], s[i]];
    return byte ^ s[(s[i] + s[j]) & 255];
  }));
};

/** The padding every PDF password is filled out with (ISO 32000-1, 7.6.3.3). */
const PAD = Buffer.from('28bf4e5e4e758a4164004e56fffa01082e2e00b6d0683e802f0ca9fe6453697a', 'hex');

/** A blank page under the standard security handler, its /U made by [user] from the empty password's key. */
function encrypted(user: (key: Buffer) => Buffer) {
  const owner = Buffer.alloc(32, 0x11);
  const id = Buffer.alloc(16, 0x33);
  const permissions = Buffer.alloc(4);
  permissions.writeInt32LE(-44);
  const key = createHash('md5').update(Buffer.concat([PAD, owner, permissions, id])).digest().subarray(0, 5);
  const hex = (b: Buffer) => `<${b.toString('hex')}>`;
  return pdf(1, `/Encrypt << /Filter /Standard /V 1 /R 2 /O ${hex(owner)} /U ${hex(user(key))} /P -44 >> /ID [${hex(id)} ${hex(id)}] `);
}

/** Opens for anyone, and only restricts what may be done with it. */
export const restrictedPdf = () => encrypted((key) => rc4(key, PAD));

/** One that asks for a password: the empty one is not it. */
export const lockedPdf = () => encrypted(() => Buffer.alloc(32, 0x22));

/** 400 KB of objects opened and never closed: pdf.js takes over a minute on it. */
export const slowPdf = () => Buffer.from(`%PDF-1.4\n${'9 0 obj <<'.repeat(40_000)}`, 'latin1');

/** 300 KB that unpack to 300 MB, more than a function has to spare. */
export const bombPdf = () => compressedPdf(1, { padding: 300 * 1024 * 1024 });
