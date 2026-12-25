import { deflateRawSync, inflateRawSync } from 'node:zlib';

/** Small Word and Excel files made here, with no more in each than its check looks at. */

export const DOCX = 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
export const XLSX = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
export const DOC = 'application/msword';
export const XLS = 'application/vnd.ms-excel';

interface Part {
  name: string;
  body?: Buffer;
  /** The size its header claims, when not the body's own. */
  claims?: number;
  /** Bit 0: the part is encrypted. Bit 3: its sizes come after it, not before, as Google Docs writes. */
  flags?: number;
}

export function zip(parts: Part[]): Buffer {
  const files: Buffer[] = [];
  const directory: Buffer[] = [];
  let at = 0;
  for (const { name, body = Buffer.from('<x/>'), claims = body.length, flags = 0 } of parts) {
    const packed = deflateRawSync(body);
    const title = Buffer.from(name);
    const common = Buffer.alloc(26);
    common.writeUInt16LE(20, 0);
    common.writeUInt16LE(flags, 2);
    common.writeUInt16LE(8, 4);
    common.writeUInt32LE(packed.length, 14);
    common.writeUInt32LE(claims, 18);
    common.writeUInt16LE(title.length, 22);
    const before = Buffer.from(common);
    const after = Buffer.alloc(flags & 8 ? 16 : 0);
    if (flags & 8) {
      after.write('PK\x07\x08', 0, 'latin1');
      common.copy(after, 4, 10, 22);
      before.fill(0, 10, 22);
    }
    const file = Buffer.concat([Buffer.from('PK\x03\x04', 'latin1'), before, title, packed, after]);
    const tail = Buffer.alloc(14);
    tail.writeUInt32LE(at, 10);
    directory.push(Buffer.concat([Buffer.from('PK\x01\x02\x14\x00', 'latin1'), common, tail, title]));
    files.push(file);
    at += file.length;
  }
  const index = Buffer.concat(directory);
  const end = Buffer.alloc(22);
  end.write('PK\x05\x06', 0, 'latin1');
  end.writeUInt16LE(parts.length, 8);
  end.writeUInt16LE(parts.length, 10);
  end.writeUInt32LE(index.length, 12);
  end.writeUInt32LE(at, 16);
  return Buffer.concat([...files, index, end]);
}

/** A part's bytes, found through the directory at [bytes]' end and unpacked. */
export function unzip(bytes: Buffer, name: string): Buffer {
  const end = bytes.lastIndexOf('PK\x05\x06', undefined, 'latin1');
  for (let at = bytes.readUInt32LE(end + 16); at < end; ) {
    const title = bytes.readUInt16LE(at + 28);
    if (bytes.toString('utf8', at + 46, at + 46 + title) === name) {
      const local = bytes.readUInt32LE(at + 42);
      const start = local + 30 + bytes.readUInt16LE(local + 26) + bytes.readUInt16LE(local + 28);
      return inflateRawSync(bytes.subarray(start, start + bytes.readUInt32LE(at + 20)));
    }
    at += 46 + title + bytes.readUInt16LE(at + 30) + bytes.readUInt16LE(at + 32);
  }
  throw new Error(`no ${name}`);
}

const types = { name: '[Content_Types].xml' };
export const docx = (...more: Part[]) => zip([types, { name: 'word/document.xml' }, ...more]);
/** A .docx of [body], between other parts as Word has it. */
export const word = (body: string, ...more: Part[]) =>
  zip([
    types,
    {
      name: 'word/document.xml',
      body: Buffer.from(
        `<?xml version="1.0" encoding="UTF-8"?><w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>${body}</w:body></w:document>`,
      ),
    },
    { name: 'word/styles.xml', body: Buffer.from('<w:styles/>') },
    ...more,
  ]);
export const xlsx = (...more: Part[]) => zip([types, { name: 'xl/workbook.xml' }, ...more]);

const FREE = 0xffffffff;
const END = 0xfffffffe;

/** An OLE file (what .doc and .xls are) of [streams], each a sector of 512 bytes said to be 4096 long. */
export function ole(streams: Record<string, Buffer>): Buffer {
  const names = Object.keys(streams);
  const directorySectors = Math.ceil((names.length + 1) / 4);
  const header = Buffer.alloc(512);
  Buffer.from('d0cf11e0a1b11ae1', 'hex').copy(header);
  header.writeUInt16LE(3, 26);
  header.writeUInt16LE(0xfffe, 28);
  header.writeUInt16LE(9, 30);
  header.writeUInt16LE(6, 32);
  header.writeUInt32LE(1, 44);
  header.writeUInt32LE(1, 48); // the directory's first sector; the FAT is sector 0
  header.writeUInt32LE(4096, 56);
  header.writeUInt32LE(END, 60);
  header.writeUInt32LE(END, 68);
  header.fill(0xff, 76);
  header.writeUInt32LE(0, 76);
  const fat = Buffer.alloc(512, 0xff);
  fat.writeUInt32LE(0xfffffffd, 0);
  for (let i = 1; i <= directorySectors; i++) fat.writeUInt32LE(i === directorySectors ? END : i + 1, i * 4);
  names.forEach((_, i) => fat.writeUInt32LE(END, (1 + directorySectors + i) * 4));
  const entry = (name: string, type: number, right: number, child: number, start: number, size: number) => {
    const b = Buffer.alloc(128);
    b.write(name, 0, 'utf16le');
    b.writeUInt16LE((name.length + 1) * 2, 64);
    b.writeUInt8(type, 66);
    b.writeUInt32LE(FREE, 68);
    b.writeUInt32LE(right, 72);
    b.writeUInt32LE(child, 76);
    b.writeUInt32LE(start, 116);
    b.writeUInt32LE(size, 120);
    return b;
  };
  const directory = Buffer.concat([
    entry('Root Entry', 5, FREE, names.length ? 1 : FREE, END, 0),
    ...names.map((name, i) => entry(name, 2, i + 1 < names.length ? i + 2 : FREE, FREE, 1 + directorySectors + i, 4096)),
  ]);
  const sector = (b: Buffer) => Buffer.concat([b, Buffer.alloc(512 - b.length)]);
  return Buffer.concat([
    header,
    fat,
    directory,
    Buffer.alloc(directorySectors * 512 - directory.length),
    ...names.map((name) => sector(streams[name])),
  ]);
}

/** Word's first bytes: its signature, and at 10 the flags, 0x0100 being "encrypted". */
export function doc({ locked = false } = {}): Buffer {
  const start = Buffer.alloc(32);
  start.writeUInt16LE(0xa5ec, 0);
  start.writeUInt16LE(locked ? 0x1300 : 0x1200, 10);
  return ole({ '1Table': Buffer.alloc(8), WordDocument: start });
}

/** Excel's first records: BOF, then FILEPASS when a password is asked for. */
export function xls({ locked = false } = {}): Buffer {
  const record = (type: number, length: number) => {
    const b = Buffer.alloc(4 + length);
    b.writeUInt16LE(type, 0);
    b.writeUInt16LE(length, 2);
    return b;
  };
  return ole({ Workbook: Buffer.concat([record(0x809, 16), ...(locked ? [record(0x2f, 54)] : []), record(0xe1, 2)]) });
}

/** What Word and Excel save a .docx or .xlsx as when it is given a password. */
export const lockedOffice = () => ole({ EncryptionInfo: Buffer.alloc(8), EncryptedPackage: Buffer.alloc(8) });
