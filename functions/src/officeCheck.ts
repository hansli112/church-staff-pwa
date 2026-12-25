/**
 * Looks at an uploaded Word or Excel file to see whether Gemini may be sent
 * it: that it is the kind it says, asks for no password, and does not unpack
 * to too much. Nothing in it is unpacked, only its directory read, so a file
 * made to be costly costs nothing here.
 */
export type OfficeRefusal = 'passwordProtected' | 'unopenable' | 'tooLarge';

/** By MIME type: the folder a zipped one keeps its parts in, or the streams an older one is in. */
const KINDS: Record<string, { folder: string } | { streams: string[] }> = {
  'application/vnd.openxmlformats-officedocument.wordprocessingml.document': { folder: 'word/' },
  'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet': { folder: 'xl/' },
  'application/msword': { streams: ['WordDocument'] },
  'application/vnd.ms-excel': { streams: ['Workbook', 'Book'] },
};

export const isOffice = (mimeType: string) => Object.hasOwn(KINDS, mimeType);

/**
 * The most a zipped file's parts may unpack to, pictures and fonts aside: six
 * years of a weekly sheet are 0.4 MB, 50,000 tokens. The sizes are what the
 * file says. One that lies gets past this, and then costs what Gemini reads of
 * it: 1M tokens at most (USD 1.50), which the month's budget counts.
 */
const MAX_UNPACKED_BYTES = 20 * 1024 * 1024;
const MAX_PARTS = 10_000;
const NOT_TEXT = /^(word|xl)\/(media|fonts)\//;

/** Why [bytes] is refused, or null: it can be sent. */
export function officeRefusal(bytes: Buffer, mimeType: string): OfficeRefusal | null {
  const kind = KINDS[mimeType];
  try {
    if (bytes.subarray(0, 8).equals(OLE_SIGNATURE)) return oleRefusal(bytes, 'streams' in kind ? kind.streams : []);
    return 'folder' in kind ? zipRefusal(bytes, kind.folder) : 'unopenable';
  } catch (e) {
    // Something in it points past its end.
    if (e instanceof RangeError) return 'unopenable';
    throw e;
  }
}

/** Reads the directory at a zip's end (APPNOTE.TXT, 4.3.12 and 4.3.16). */
function zipRefusal(bytes: Buffer, folder: string): OfficeRefusal | null {
  if (bytes.readUInt32LE(0) !== 0x04034b50) return 'unopenable';
  // Before a comment of at most 65,535 bytes.
  const end = bytes.lastIndexOf('PK\x05\x06', bytes.length - 22, 'latin1');
  if (end < 0 || end < bytes.length - 22 - 0xffff) return 'unopenable';
  const parts = bytes.readUInt16LE(end + 10);
  if (parts > MAX_PARTS) return 'tooLarge';
  let at = end - bytes.readUInt32LE(end + 12);
  let unpacked = 0;
  let found = false;
  for (let i = 0; i < parts; i++) {
    if (bytes.readUInt32LE(at) !== 0x02014b50) return 'unopenable';
    if (bytes.readUInt16LE(at + 8) & 1) return 'passwordProtected';
    const nameEnd = at + 46 + bytes.readUInt16LE(at + 28);
    const name = bytes.toString('utf8', at + 46, nameEnd);
    if (name.startsWith(folder)) found = true;
    if (!NOT_TEXT.test(name)) unpacked += Math.max(bytes.readUInt32LE(at + 20), bytes.readUInt32LE(at + 24));
    at = nameEnd + bytes.readUInt16LE(at + 30) + bytes.readUInt16LE(at + 32);
  }
  if (!found) return 'unopenable';
  return unpacked > MAX_UNPACKED_BYTES ? 'tooLarge' : null;
}

const OLE_SIGNATURE = Buffer.from('d0cf11e0a1b11ae1', 'hex');
/** Sector and entry numbers from here on mean "none" or "the last". */
const NO_MORE = 0xfffffffa;

/**
 * Reads the root folder of an OLE file ([MS-CFB]), and for .doc and .xls the
 * first sector of [streams], which says whether the rest is encrypted. A .docx
 * or .xlsx is only one of these when it has a password.
 */
function oleRefusal(bytes: Buffer, streams: string[]): OfficeRefusal | null {
  const shift = bytes.readUInt16LE(30);
  if (shift !== 9 && shift !== 12) return 'unopenable';
  const size = 1 << shift;
  const each = size / 4;
  const sectorAt = (n: number) => (n + 1) * size;

  // The sectors the FAT is in: 109 in the header, the rest in a chain of their own.
  const fat: number[] = [];
  for (let i = 0; i < 109; i++) fat.push(bytes.readUInt32LE(76 + i * 4));
  const chained = new Set<number>();
  for (let n = bytes.readUInt32LE(68); n < NO_MORE; n = bytes.readUInt32LE(sectorAt(n) + size - 4)) {
    if (chained.has(n)) return 'unopenable';
    chained.add(n);
    for (let i = 0; i < each - 1; i++) fat.push(bytes.readUInt32LE(sectorAt(n) + i * 4));
  }
  const next = (n: number) => bytes.readUInt32LE(sectorAt(fat[Math.floor(n / each)] ?? NO_MORE) + (n % each) * 4);

  const directory = new Set<number>();
  for (let n = bytes.readUInt32LE(48); n < NO_MORE; n = next(n)) {
    if (directory.has(n)) return 'unopenable';
    directory.add(n);
  }
  const sectors = [...directory];
  const entryAt = (i: number) => sectorAt(sectors[Math.floor((i * 128) / size)] ?? NO_MORE) + ((i * 128) % size);

  // What is in the root folder itself, not in a file embedded in this one.
  const root = new Map<string, number>();
  const seen = new Set<number>();
  const queue = [bytes.readUInt32LE(entryAt(0) + 76)];
  for (let i = queue.pop(); i !== undefined; i = queue.pop()) {
    if (i >= NO_MORE || seen.has(i)) continue;
    seen.add(i);
    const at = entryAt(i);
    const length = Math.min(64, bytes.readUInt16LE(at + 64));
    root.set(bytes.toString('utf16le', at, at + Math.max(0, length - 2)), at);
    queue.push(bytes.readUInt32LE(at + 68), bytes.readUInt32LE(at + 72));
  }

  if (root.has('EncryptedPackage') || root.has('EncryptionInfo')) return 'passwordProtected';
  const entry = root.get(streams.find((name) => root.has(name)) ?? '');
  if (entry === undefined) return 'unopenable';
  // Shorter ones are kept elsewhere; Word and Excel fill theirs up to 4096.
  if (bytes.readUInt32LE(entry + 120) < 4096) return null;
  const start = sectorAt(bytes.readUInt32LE(entry + 116));
  if (streams.includes('WordDocument')) {
    // [MS-DOC] 2.5.2: fEncrypted.
    return bytes.readUInt16LE(start + 10) & 0x0100 ? 'passwordProtected' : null;
  }
  // [MS-XLS] 2.4.117: a FILEPASS record, among the first.
  for (let at = start; at + 4 <= start + size; at += 4 + bytes.readUInt16LE(at + 2)) {
    if (bytes.readUInt16LE(at) === 0x2f) return 'passwordProtected';
  }
  return null;
}
