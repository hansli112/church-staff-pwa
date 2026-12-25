import { Worker } from 'node:worker_threads';

/**
 * Opens an uploaded PDF to see whether Gemini may be sent it. The file is not
 * to be trusted: a few hundred KB can keep a parser busy for minutes, or unpack
 * to more than the instance has. So it is opened in a worker thread, which is
 * stopped after PDF_CHECK_MS, PDF_CHECK_BYTES or PDF_CHECK_TOTAL_BYTES. The
 * memory is the whole process's, so the instance must be answering this call
 * only (index.ts).
 */
export type PdfRefusal = 'passwordProtected' | 'unopenable' | 'tooManyPages';

const PDF_CHECK_MS = 5000;
/**
 * How much the process may grow. A 20 MB scan takes 85 MB. The worker's
 * resourceLimits cover its JavaScript heap only, not the unpacked bytes.
 */
const PDF_CHECK_BYTES = 200 * 1024 * 1024;
/**
 * And how large it may be at all, however large it was before. The function
 * has 1 GiB. After a hundred files, 20 MB ones and bombs in turn, it is at 625
 * MB with an ordinary one open (Linux, Node 22, 2026-12-25); a bomb can add
 * some 60 MB before it is seen.
 */
const PDF_CHECK_TOTAL_BYTES = 750 * 1024 * 1024;

/**
 * The worker, as text so that it runs the same from lib/ and from the sources
 * under test. pdf.js (unpdf) says whether the file opens. Its page count is
 * what the file claims (/Count), so pdf-lib also walks the page tree; where
 * pdf-lib cannot (an encrypted one), the claim stands.
 */
const WORKER = `
const { parentPort, workerData } = require('node:worker_threads');
const { bytes, most, unpdf, pdfLib } = workerData;

async function refusal() {
  const { getDocumentProxy } = await import(unpdf);
  let claimed;
  try {
    // A copy, which pdf.js takes over.
    const document = await getDocumentProxy(bytes.slice(), { verbosity: 0 });
    claimed = document.numPages;
  } catch (e) {
    return e && e.name === 'PasswordException' ? 'passwordProtected' : 'unopenable';
  }
  if (claimed > most) return 'tooManyPages';
  let walked = 0;
  try {
    const { PDFDocument, ParseSpeeds } = await import(pdfLib);
    const document = await PDFDocument.load(bytes, { updateMetadata: false, parseSpeed: ParseSpeeds.Fastest });
    walked = document.getPages().length;
  } catch {}
  return walked > most ? 'tooManyPages' : null;
}

refusal().then((found) => parentPort.postMessage(found), () => parentPort.postMessage('unopenable'));
`;

/** Why [bytes] is refused, or null: it opens and has at most [most] pages. */
export async function pdfRefusal(bytes: Uint8Array, most: number): Promise<PdfRefusal | null> {
  const before = process.memoryUsage.rss();
  let least = before;
  const worker = new Worker(WORKER, {
    eval: true,
    execArgv: [],
    workerData: {
      bytes: new Uint8Array(bytes),
      most,
      unpdf: import.meta.resolve('unpdf'),
      pdfLib: import.meta.resolve('pdf-lib'),
    },
    resourceLimits: { maxOldGenerationSizeMb: 192 },
    // Kept from the logs: a parser's warnings can quote the file.
    stdout: true,
    stderr: true,
  });
  worker.stdout.resume();
  worker.stderr.resume();
  let timer: NodeJS.Timeout | undefined;
  let watch: NodeJS.Timeout | undefined;
  try {
    return await new Promise<PdfRefusal | null>((resolve) => {
      const giveUp = () => resolve('unopenable');
      worker.once('message', resolve);
      // Out of heap, or a crash of the parser's.
      worker.once('error', giveUp);
      worker.once('exit', giveUp);
      timer = setTimeout(giveUp, PDF_CHECK_MS);
      watch = setInterval(() => {
        const now = process.memoryUsage.rss();
        least = Math.min(least, now);
        if (now - least > PDF_CHECK_BYTES || now > PDF_CHECK_TOTAL_BYTES) giveUp();
      }, 10);
    });
  } finally {
    clearTimeout(timer);
    clearInterval(watch);
    await worker.terminate();
  }
}
