import { crc32, deflateRawSync } from 'node:zlib';

/**
 * The zip a .docx or .xlsx is (APPNOTE.TXT, 4.3.7, 4.3.12 and 4.3.16), read
 * from the directory at its end. All of these throw a RangeError for one that
 * is broken, as a Buffer does when something points past its end.
 */
export interface ZipPart {
  name: string;
  /** Where its entry in the directory is, and its own header. */
  entry: number;
  header: number;
  flags: number;
  method: number;
  /** Its sizes, as the file says. */
  packed: number;
  unpacked: number;
}

/** Where the record closing the zip is: before a comment of at most 65,535 bytes. */
function endOf(bytes: Buffer): number {
  const end = bytes.lastIndexOf('PK\x05\x06', bytes.length - 22, 'latin1');
  if (end < 0 || end < bytes.length - 22 - 0xffff) throw new RangeError('no end of zip');
  return end;
}

export const partCount = (bytes: Buffer) => bytes.readUInt16LE(endOf(bytes) + 10);

export function* zipParts(bytes: Buffer): Generator<ZipPart> {
  const end = endOf(bytes);
  const parts = bytes.readUInt16LE(end + 10);
  let at = end - bytes.readUInt32LE(end + 12);
  for (let i = 0; i < parts; i++) {
    if (bytes.readUInt32LE(at) !== 0x02014b50) throw new RangeError('no zip entry');
    const nameEnd = at + 46 + bytes.readUInt16LE(at + 28);
    yield {
      name: bytes.toString('utf8', at + 46, nameEnd),
      entry: at,
      header: bytes.readUInt32LE(at + 42),
      flags: bytes.readUInt16LE(at + 8),
      method: bytes.readUInt16LE(at + 10),
      packed: bytes.readUInt32LE(at + 20),
      unpacked: bytes.readUInt32LE(at + 24),
    };
    at = nameEnd + bytes.readUInt16LE(at + 30) + bytes.readUInt16LE(at + 32);
  }
}

/** Where [part]'s packed bytes start: after its own header, whose name and extra field may differ from the directory's. */
export function dataAt(bytes: Buffer, part: ZipPart): number {
  if (bytes.readUInt32LE(part.header) !== 0x04034b50) throw new RangeError('no zip part');
  return part.header + 30 + bytes.readUInt16LE(part.header + 26) + bytes.readUInt16LE(part.header + 28);
}

/** [bytes] with [body] for what [part] had, and every other part as it was. */
export function withPart(bytes: Buffer, part: ZipPart, body: Buffer): Buffer {
  const end = endOf(bytes);
  const directory = end - bytes.readUInt32LE(end + 12);
  const all = [...zipParts(bytes)];
  // Up to the next part, and so with the sizes some writers put after the data.
  const next = all.reduce((least, p) => (p.header > part.header ? Math.min(least, p.header) : least), directory);
  const packed = deflateRawSync(body);
  /** The fields both headers have, in the same order, from the flags on. */
  const describe = (header: Buffer, at: number) => {
    header.writeUInt16LE(part.flags & ~8, at); // bit 3: the sizes come after the data
    header.writeUInt16LE(8, at + 2);
    header.writeUInt32LE(crc32(body), at + 8);
    header.writeUInt32LE(packed.length, at + 12);
    header.writeUInt32LE(body.length, at + 16);
  };
  const header = Buffer.from(bytes.subarray(part.header, dataAt(bytes, part)));
  describe(header, 6);
  const moved = header.length + packed.length - (next - part.header);
  const tail = Buffer.from(bytes.subarray(directory));
  for (const { entry, header: at } of all) {
    if (at > part.header) tail.writeUInt32LE(at + moved, entry - directory + 42);
  }
  describe(tail, part.entry - directory + 8);
  tail.writeUInt32LE(directory + moved, end - directory + 16);
  return Buffer.concat([bytes.subarray(0, part.header), header, packed, bytes.subarray(next, directory), tail]);
}
