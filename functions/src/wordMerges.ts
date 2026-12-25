import { inflateRawSync } from 'node:zlib';

import { MAX_UNPACKED_BYTES } from './officeCheck.js';
import { dataAt, withPart, zipParts } from './zip.js';

/** Word online calls it document2.xml. */
const DOCUMENT = /^word\/document\d*\.xml$/;

/**
 * A .docx with every cell that is merged down taken apart, what it says put in
 * each row it was over. Gemini is given the merge as a rowspan, and then reads
 * the rows after the first as blank there (both Gemini 4 models, 2026-12-25), so
 * someone on for two weeks was missing from the second. Text put in beside the
 * merge is not read; the merge has to go. A cell that is blank and not merged
 * is left so, and so is one merged while blank.
 *
 * [bytes] is one officeRefusal lets through. The very same come back when
 * nothing is merged down, or when it is not as Word writes it: Gemini may still
 * make something of it. tooLarge is one that unpacks, or is filled, to more
 * than MAX_UNPACKED_BYTES.
 */
export function fillMergedCells(bytes: Buffer): Buffer | 'tooLarge' {
  try {
    const part = [...zipParts(bytes)].find((p) => DOCUMENT.test(p.name));
    if (!part || part.method !== 8) return bytes;
    const at = dataAt(bytes, part);
    const xml = inflateRawSync(bytes.subarray(at, at + part.packed), { maxOutputLength: MAX_UNPACKED_BYTES });
    // As latin1, a character for each byte: the tags are ASCII, and the rest comes out as it went in.
    const filled = fill(xml.toString('latin1'));
    if (filled === 'tooLarge') return filled;
    return filled === null ? bytes : withPart(bytes, part, Buffer.from(filled, 'latin1'));
  } catch (e) {
    const { code } = e as { code?: unknown };
    if (code === 'ERR_BUFFER_TOO_LARGE') return 'tooLarge';
    // Something in it points past its end, or it does not unpack.
    if (e instanceof RangeError || (typeof code === 'string' && code.startsWith('Z_'))) return bytes;
    throw e;
  }
}

/** How deep tables may be in each other, far past any roster. Each takes memory while it is open. */
const MAX_DEPTH = 64;

/** The tags that say where cells are (ECMA-376 part 1, 17.4). [^<>] keeps the search from starting over. */
const TAG = /<(\/?)w:(tbl|tr|tc|tcPr|vMerge|gridSpan|gridBefore|tcPrChange|trPrChange|trPr|del|cellDel)(?=[\s/>])([^<>]*)>/g;
const valueIn = (attributes: string) => /\bw:val\s*=\s*["']([^"']*)/.exec(attributes)?.[1];

/** The cells of one row that are merged down, by their first column. */
type Merged = Map<number, { span: number; text: string }>;

/** A cell being read; the document itself is the outermost. */
interface Cell {
  /** Its opening tag and its properties, less [merge], which stood at [mergeAt] in them. */
  head: string;
  merge: string;
  mergeAt: number;
  properties: 'none' | 'open' | 'read';
  /** How many of the table's columns it is across. */
  span: number;
  /** What is in it, the tables in it filled. */
  text: string;
  /** The table open in it now. */
  table: { inRow: boolean; column: number; row: Merged; above: Merged } | null;
}
const newCell = (head: string): Cell => ({ head, merge: '', mergeAt: 0, properties: 'none', span: 1, text: '', table: null });

/** [xml] filled, or null: nothing in it is merged down, its tables are not in order, or a row or cell is marked deleted. */
function fill(xml: string): string | 'tooLarge' | null {
  // Word writes no DOCTYPE, comment or CDATA. No entity is ever expanded here.
  if (xml.includes('<!')) return null;
  const open = [newCell('')];
  let size = xml.length;
  let done = 0;
  let filled = false;
  /** In what a tracked change says the properties were before it. */
  let inReplaced = false;
  let inRowProperties = false;
  for (const { 0: tag, 1: slash, 2: name, 3: rest, index } of xml.matchAll(TAG)) {
    const cell = open.at(-1)!;
    const { table } = cell;
    const part = cell.properties === 'open' ? 'head' : 'text';
    cell[part] += xml.slice(done, index);
    done = index + tag.length;
    const empty = rest.endsWith('/');

    if (name === 'tcPrChange' || name === 'trPrChange') inReplaced = !slash && !empty;
    if (inReplaced || name === 'tcPrChange' || name === 'trPrChange') {
      cell[part] += tag;
    } else if (name === 'cellDel') {
      return null; // The same for one cell.
    } else if (name === 'trPr' || name === 'del') {
      // A row that a tracked change deletes: what it says must not be put in the rows after it.
      if (name === 'del' && inRowProperties) return null;
      if (name === 'trPr') inRowProperties = !slash && !empty;
      cell[part] += tag;
    } else if (name === 'vMerge' && part === 'head') {
      if (!cell.merge) cell.mergeAt = cell.head.length;
      cell.merge += tag;
    } else if (name === 'vMerge' || name === 'gridSpan' || name === 'gridBefore') {
      if (name === 'gridSpan' && !slash) cell.span = Number(valueIn(rest)) || 1;
      if (name === 'gridBefore' && !slash && table) table.column = Number(valueIn(rest)) || 0;
      cell[part] += tag;
    } else if (name === 'tcPr') {
      if (empty) cell.text += tag;
      else if (cell.properties !== (slash ? 'open' : 'none') || table || open.length === 1) return null;
      else {
        cell.head += cell.text + tag;
        cell.text = '';
        cell.properties = slash ? 'read' : 'open';
      }
    } else if (empty || part === 'head') {
      return null;
    } else if (name === 'tbl') {
      if (slash ? !table || table.inRow : table) return null;
      cell.table = slash ? null : { inRow: false, column: 0, row: new Map(), above: new Map() };
      cell.text += tag;
    } else if (name === 'tr') {
      if (!table || table.inRow !== !!slash) return null;
      if (slash) Object.assign(table, { column: 0, row: new Map(), above: table.row });
      table.inRow = !slash;
      cell.text += tag;
    } else if (!slash) {
      if (!table?.inRow || open.length > MAX_DEPTH) return null;
      open.push(newCell(tag));
    } else {
      if (open.length === 1 || table) return null;
      open.pop();
      const outer = open.at(-1)!;
      const { column, row, above } = outer.table!;
      let { head, text } = cell;
      // Anything but "restart", or nothing, goes on from the cell above.
      const over = valueIn(cell.merge) === 'restart' ? undefined : above.get(column);
      if (cell.merge && over?.span === cell.span) {
        text = over.text;
        filled = true;
        // Before it is written out: tables in tables may double it each time.
        size += text.length;
        if (size > MAX_UNPACKED_BYTES) return 'tooLarge';
      } else {
        head = head.slice(0, cell.mergeAt) + cell.merge + head.slice(cell.mergeAt);
      }
      if (cell.merge) row.set(column, { span: cell.span, text });
      outer.table!.column += cell.span;
      outer.text += head + text + tag;
    }
  }
  if (open.length > 1 || open[0].table) return null;
  return filled ? open[0].text + xml.slice(done) : null;
}
