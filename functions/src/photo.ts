import { randomUUID } from 'node:crypto';

import { FieldValue, type DocumentSnapshot } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/v2/https';

import { churchAccess, type ChurchAccess } from './access.js';
import { dateKeyUtc8, fail, type Caller, type Deps } from './common.js';
import { LANGUAGES, words } from './languages.js';
import { LIMITS } from './limits.js';
import { DOCX_TYPE, isOffice, officeRefusal, type OfficeRefusal } from './officeCheck.js';
import { pdfRefusal, type PdfRefusal } from './pdfCheck.js';
import { blankUnlisted } from './photoBlanks.js';
import { tidyTimes } from './photoTimes.js';
import { dateKeyIn, timeZoneOf, type ChurchTimeZone } from './timeZones.js';
import { scrub } from './redact.js';
import { fillMergedCells } from './wordMerges.js';

/**
 * 照片辨識: a roster editor sends photos of a paper roster, or a PDF, Word or
 * Excel file of one; Gemini on Vertex AI (which does not train on them) turns
 * them into the JSON the app's import parser reads. Nothing is stored: the
 * files only pass through. Identity confirmation and format errors stay in the
 * app's shared editable import preview.
 *
 * Limits: PHOTOS_PER_MONTH and CHURCH_BUDGET_USD per church; the whole platform stops for the
 * month once the estimated spend reaches MONTHLY_BUDGET_USD.
 */
export const PHOTOS_PER_MONTH = LIMITS.photosPerMonth;
export const MONTHLY_BUDGET_USD = 20;
/**
 * What one church may spend of it. A failed recognition gives its photo back
 * but is billed all the same, so photos alone do not stop a church that fails
 * over and over. PHOTOS_PER_MONTH of the dearest files measured (USD 0.11, six
 * years of sheets) come to 3.4, which leaves some to fail and be tried again.
 */
const CHURCH_BUDGET_USD = 5;
export const MAX_IMAGES = 3;
export const MAX_IMAGE_BYTES = LIMITS.photoBytes;
/**
 * A PDF, Word or Excel roster comes alone. 20 MB is about 27 MB as base64,
 * inside a callable's request (32 MB) and Gemini's inline file (256 MB). Each
 * PDF page is read, and billed, as one picture. The app says the same numbers.
 */
export const MAX_PDF_BYTES = 20 * 1024 * 1024;
export const MAX_PDF_PAGES = 10;
export const MAX_OFFICE_BYTES = 10 * 1024 * 1024;
const PDF_TYPE = 'application/pdf';
const IMAGE_TYPES = new Set(['image/jpeg', 'image/png', 'image/webp', 'image/heic']);

/**
 * Pinned models, tried in order: Gemini 4, then gemini-3.8-flash when they
 * fail. Measured 2026-12-25 on made-up sheets (a photo, scans of 1, 5 and 10
 * pages, Excel): Helium read every cell, Hydrogen all but 5 of one photo.
 * Helium is for "verified enterprise customers", so it may be taken away
 * (403 or 404). Only Gemini 4 reads Word and Excel.
 */
export const DEFAULT_MODELS = ['gemini-helium', 'gemini-4-hydrogen', 'gemini-3.8-flash'];

/** Word and Excel are read from Gemini 4 on. */
const readsOffice = (model: string) => !/^gemini-3\b/.test(model);

/**
 * The most one answer may be, thinking included. Ten pages, a month on each,
 * took 13,300; the time runs out before this does. Each model's own most is
 * 65,536, but past 32K Gemini 4 bills even a call that times out.
 */
const MAX_OUTPUT_TOKENS = 32768;

/** GEMINI_MODELS, comma separated, or [DEFAULT_MODELS] when it names none. */
export function geminiModels(env: string | undefined): string[] {
  const models = (env ?? '').split(',').map((m) => m.trim()).filter(Boolean);
  return models.length ? models : DEFAULT_MODELS;
}

/**
 * Estimate only: USD per million tokens. All of [DEFAULT_MODELS] cost this on
 * the global endpoint: gemini-3.8-flash from 2027-01-01, and half of it until
 * then, which the estimate ignores so as never to come out low. Output
 * includes thinking. A call given up on may be billed too, uncounted here.
 * https://cloud.google.com/vertex-ai/generative-ai/pricing, read 2026-12-25.
 * Check it when the models change, GEMINI_MODELS included.
 */
const PRICE_PER_M = { input: 1.5, output: 7.5 };
const costOf = ({ inputTokens, outputTokens }: Tokens) =>
  (inputTokens * PRICE_PER_M.input + outputTokens * PRICE_PER_M.output) / 1e6;

export interface GeminiImage {
  mimeType: string;
  data: string;
}

interface Tokens {
  inputTokens: number;
  outputTokens: number;
}

/**
 * No model read it. [tokens] is what those that answered cost: Google bills an
 * answer that cannot be read all the same.
 */
class Unread extends HttpsError {
  constructor(readonly tokens: Tokens, unparseable: boolean) {
    // One super(): of two in an if, tsc sets [tokens] before either, which throws (tsx does not).
    super(
      unparseable ? 'internal' : 'unavailable',
      unparseable ? 'unknown' : 'unavailable',
      unparseable ? { reason: 'unknown', detail: 'unparseable' } : { reason: 'unavailable', detail: null },
    );
  }
}

/**
 * Calls Gemini; returns the parsed roster rows, the calendar events (行事曆活動)
 * it found on the same photos, and the tokens it used.
 */
export type Gemini = (
  prompt: string,
  images: GeminiImage[],
) => Promise<Tokens & { rows: unknown[]; calendarEvents?: unknown[] }>;

/** A church's photos are counted by its own months; the platform's budget by UTC+8's. */
const monthKey = (d: Date, timeZone: ChurchTimeZone) => dateKeyIn(timeZone, d).slice(0, 7);
const platformMonth = (d: Date) => dateKeyUtc8(d).slice(0, 7);

/** How many photos the church has left this month, and whether the platform is on. */
export async function photoQuota(deps: Deps, caller: Caller | null, data: unknown) {
  const { cid, church } = await churchAccess(deps, caller, data, 'member');
  const [usage, budget] = await Promise.all([
    deps.db.doc(`churches/${cid}/usage/${monthKey(deps.now(), timeZoneOf(church))}`).get(),
    deps.db.doc(`platform/photoBudget_${platformMonth(deps.now())}`).get(),
  ]);
  const used = (usage.get('photos') as number | undefined) ?? 0;
  return {
    remaining: spentIn(usage) >= CHURCH_BUDGET_USD ? 0 : Math.max(0, PHOTOS_PER_MONTH - used),
    limit: PHOTOS_PER_MONTH,
    platformOpen: spentIn(budget) < MONTHLY_BUDGET_USD,
  };
}

interface Service {
  id: string;
  name: string;
  duties?: string[];
  events?: { name: string; color: number }[];
}

/** Added to the prompt when the same photos may also carry 行事曆活動. */
const CALENDAR_PROMPT = [
  '## 行事曆活動 calendarEvents',
  '格子裡有人名的是服事，放 rows；沒有人名、像活動名稱的格子（退修會、受洗、聖誕崇拜、園遊會）是行事曆活動，放 calendarEvents。每一項只放一邊，不重複。',
  '每個活動：{"title":"活動名稱","date":"2026-07-04","endDate":"2026-07-05","startTime":"19:30","endTime":"21:00","allDay":false,"notes":"","confidence":"high"}。',
  'date 是活動第一天 YYYY-MM-DD，看不出日期填 null；endDate 是最後一天，單日活動省略；startTime、endTime 是 24 小時制 HH:mm，沒寫就省略；沒寫時間的活動 allDay 填 true。',
  '格子裡或活動清單裡這個活動自己寫了時間（例如「園遊會 7/12 14：00-16：30」），一定要填 startTime（有結束時間也填 endTime），改成半形冒號的 HH:mm，allDay 填 false。沒寫時間不要自己補。',
  '欄位標題帶時間（例如「週五 19:30」那一欄）的活動，用那個時間。格子裡自己寫了別的日期（例如「7/12 野餐」），用格子裡的日期，不用該列的日期。',
  '整列合併、橫跨全列的特別日（例如「全教會禁食禱告」「感恩見證主日」），放 calendarEvents，confidence 填 "low"，date 用那一列的日期。',
  '節期標籤（降臨節第一主日、復活節、聖餐主日）是服事表的特別活動，放 rows 的 events，不放 calendarEvents。',
  '表格下方的備註、腳註、說明文字不是活動，略過。看不清楚或沒把握的活動 confidence 填 "low"，否則 "high"。',
  '沒有行事曆活動時 calendarEvents 填 []。',
];

/** 「待定」 in each language the app has: a cell saying so has nobody, and is not a blank one. */
const NOBODY_WORDS = [...new Set(LANGUAGES.map((l) => words(l).placeholder))];
const wordKey = (w: string) => w.normalize('NFKC').toLowerCase().replace(/\s/g, '');
const NOBODY_KEYS = new Set(NOBODY_WORDS.map(wordKey));

/**
 * [rows] with every word for nobody yet taken off the duties, and the date
 * and duty of those that held nothing else. Apart from the rows, whose
 * duties stay `{role, people}`: apps before 1.0.14 take any word left in
 * them for a name, and any other key for an error.
 */
function splitUndecided(rows: unknown[]) {
  const undecided: { date: string; role: string }[] = [];
  const bare = rows.map((row) => {
    const { date, duties } = (row ?? {}) as { date?: unknown; duties?: unknown };
    if (!Array.isArray(duties)) return row;
    return {
      ...(row as object),
      duties: duties.map((duty: unknown) => {
        const { role, people } = (duty ?? {}) as { role?: unknown; people?: unknown };
        if (!Array.isArray(people)) return duty;
        const others = people.filter((p) => typeof p !== 'string' || !NOBODY_KEYS.has(wordKey(p)));
        if (others.length === people.length) return duty;
        if (others.length === 0 && typeof date === 'string' && typeof role === 'string') undecided.push({ date, role });
        return { ...(duty as object), people: others };
      }),
    };
  });
  return { rows: bare, undecided };
}

/**
 * The prompt, built from the church's live settings on every call. With
 * [undecided], a cell reading 待定 is asked for as `["待定"]`, apart from a
 * blank one: only for a reader that takes that for no name.
 */
export function buildPrompt(opts: { service: Service; names: string[]; today: string; calendar?: boolean; undecided?: boolean }) {
  const { service, names, today, calendar = false, undecided = false } = opts;
  const nobody = NOBODY_WORDS.map((p) => `「${p}」`).join('');
  const roles = (service.duties ?? []).map((d) => `- ${d}`).join('\n');
  const events = JSON.stringify(service.events ?? []);
  return [
    calendar
      ? `把「${service.name}」的服事表照片轉成 JSON 物件 {"rows":[...],"calendarEvents":[...]}，不加 Markdown 或說明文字。rows 是服事表各日，calendarEvents 是照片上的行事曆活動。`
      : `把「${service.name}」的服事表照片轉成 JSON。只輸出 JSON 陣列，不加 Markdown 或說明文字。`,
    '照原文辨識，不要翻譯：英文、日文、韓文或其他語言的服事表，服事項目、人名、活動都照照片上的文字輸出，不要改寫、不要換近義詞。',
    '## 輸出範圍',
    `只輸出：日期、服事項目和人名、每週主題、特別活動${calendar ? '、行事曆活動' : ''}。其他格子的內容（備註、標題、說明、不是人也不是服事項目的欄位）一律不輸出。逐格讀取，不要漏掉看得見的服事項目或人名（看不出每週分配的合併格除外，見「合併格」一節）。`,
    '## 服事項目',
    '教會目前的服事項目（參考，不是白名單）：',
    roles,
    '照片上其他服事項目也照原文輸出，不要略過、不自行改名（看不出每週分配的合併格除外）。',
    '## 人名',
    'people 只放人的名字，照照片原文抄寫。不要還原簡稱、稱謂、錯字，不憑相似字形選同工，不猜身分。確認身分由匯入預覽處理。',
    '以下同工名單僅供辨識已寫完整的人名，不能拿來補字或替換：',
    names.join('、'),
    '一格有多人（/ 或 + 分隔）拆成多個字串，保留照片先後順序。',
    undecided
      ? `空白填 "people": []；寫著${nobody}這類還沒排定字樣的格子不是空白，填 "people": ["待定"]；「暫停」的服事項目不輸出。`
      : `空白或${nobody}填 "people": []；「暫停」的服事項目不輸出。`,
    '## 合併格',
    '先判斷：跨多列的合併格裡，是只有一位或一組人，還是同一格裡由上往下排了好幾個小標（站名、組名、項目名），每個小標底下各有人名？',
    '只有一位或一組人、明顯整段期間都由他們負責：攤到它跨過的每一列，每一週都輸出同樣的內容，不要只放在其中一週；整列合併的特別日那一列除外。',
    '同一格裡有好幾個小標、每個小標底下各有人名（例：「分享」欄整段期間只有一個大格，格內由上往下是繪本、手作、律動、遊戲四個站名，每個站名下面各有兩三個人名，站數和週數對不上）：這是各站的名單，不是每週的班表，表上看不出每週由誰負責、是每週都上還是輪流。小標和人名在格子裡的上下位置不對應任何一週，不要把第一站配給第一週、第二站配給第二週，也不要丟掉站名只留人名。這種合併格整項不輸出：這個欄位或項目在每一週都不要出現（連 people 為空的項目也不要），不攤、不猜、不平均分配、不只挑一組，留給使用者匯入後自己填。這條優先於「不要漏掉服事項目」，也優先於教會目前的服事項目清單：清單裡有同名項目也一樣不輸出。',
    '整列合併、橫跨全列的特別日（例如「感恩見證主日」那一列寫了「王大華+李小美」）：那一列裡寫明的人照樣輸出，服事項目名稱用特別日名稱，例如 {"role":"感恩見證主日","people":["王大華","李小美"]}；不要套整段共用的合併格，那一列沒有這些項目。',
    '## 每週主題與特別活動',
    '每週主題一天只有一個，只有 name，不給 color。同一週有好幾段主題文字（例如課名和顏色）時，合成一個，用「 · 」接，例如 {"name":"第3週 · 感恩"}；不要輸出多個沒有 color 的 event。',
    calendar
      ? '特別日名稱同時當那一週的每週主題，那一天另有主題文字就和它用「 · 」接成一個（例如「第5週 · 感恩見證主日」），並照「行事曆活動」一節放 calendarEvents。'
      : '特別日名稱同時當那一週的每週主題，那一天另有主題文字就和它用「 · 」接成一個（例如「第5週 · 感恩見證主日」），沒有就只有它。',
    `特別活動 {"name":"活動名稱","color":0}：教會常用活動：${events}。名稱完全相同時使用該 color；其他特別活動照原文抄，color 填 4。沒有活動時可省略 events。`,
    '## 格式',
    calendar
      ? 'rows 每個元素：{"date":"2026-07-04","duties":[{"role":"司會","people":["陳小明"]}],"events":[{"name":"聖餐","color":0}]}'
      : '[{"date":"2026-07-04","duties":[{"role":"司會","people":["陳小明"]}],"events":[{"name":"聖餐","color":0}]}]',
    `標題沒寫年份時，今天是 ${today}，選照片月份離今天最近的年份。同一天只出現一次。`,
    // Pasted JSON has no schema, so the prompt carries the rules the schema holds for the photo call.
    ...(calendar
      ? []
      : [
          'date 一定是 YYYY-MM-DD。color 是 0 到 5 的整數色票編號，不是 RGB 或 ARGB。每列必須有 date 和 duties 陣列；不輸出其他欄位。',
        ]),
    ...(calendar ? CALENDAR_PROMPT : []),
  ].join('\n');
}

/** The service the photos are for, and the church, for one of its roster editors. */
async function rosterEditorAccess(deps: Deps, caller: Caller | null, data: unknown) {
  const type = (data as { serviceType?: unknown })?.serviceType;
  if (typeof type !== 'string') fail('invalid-argument', 'unknown');
  return { type, ...(await churchAccess(deps, caller, data, { arranges: type })) };
}

/** After the prompt for photos, which stays as it is, when what follows it is a PDF. */
const PDF_PROMPT = '這次附上的是一份 PDF 檔：上面說的「照片」就是這份 PDF。每一頁都要讀，不要只讀第一頁；接到下一頁的表格接著讀。';

/**
 * The same for a Word or Excel file. A workbook is often years of sheets, so
 * only days from [today] on are asked for. Gemini is given the hidden sheets
 * too, and leaves them out when told (measured 2026-12-25).
 */
const officePrompt = (today: string) =>
  `這次附上的是一份 Word 或 Excel 檔：上面說的「照片」就是這份檔。每一頁、每一張工作表都要讀，不要只讀第一張；隱藏的工作表不讀。只輸出 ${today} 和以後的日子（rows 和 calendarEvents 都是），更早的日子整列不輸出。`;

/** [buildPrompt] for one of the church's services, from its settings and members now. */
async function churchPrompt(
  deps: Deps,
  { cid, church }: Pick<ChurchAccess, 'cid' | 'church'>,
  type: string,
  { calendar = false, undecided = false }: { calendar?: boolean; undecided?: boolean } = {},
) {
  const [settings, members] = await Promise.all([
    deps.db.doc(`churches/${cid}/settings/services`).get(),
    deps.db.collection(`churches/${cid}/members`).select('name').get(),
  ]);
  const service = ((settings.get('services') as Service[] | undefined) ?? []).find((s) => s.id === type);
  if (!service) fail('failed-precondition', 'unknown');
  const prompt = buildPrompt({
    service,
    names: members.docs.map((m) => m.get('name') as string).filter(Boolean),
    today: dateKeyIn(timeZoneOf(church), deps.now()),
    calendar,
    undecided,
  });
  return { prompt, duties: service.duties ?? [] };
}

/**
 * The prompt [recognizeRoster] would send, for an editor to use with an AI
 * of their own and paste its JSON back. Costs nothing, so no photo is
 * counted and the limits do not apply.
 */
export async function photoPrompt(deps: Deps, caller: Caller | null, data: unknown) {
  const { type, ...access } = await rosterEditorAccess(deps, caller, data);
  // Said by an app that reads ["待定"] as nobody yet.
  const undecided = (data as { undecided?: unknown }).undecided === true;
  const { prompt } = await churchPrompt(deps, access, type, { undecided });
  return { prompt };
}

/** The most bytes a file that comes alone may have; null for a photo. */
const fileBytes = (mimeType: string) => (mimeType === PDF_TYPE ? MAX_PDF_BYTES : isOffice(mimeType) ? MAX_OFFICE_BYTES : null);

function parseImages(raw: unknown): GeminiImage[] {
  if (!Array.isArray(raw) || raw.length === 0 || raw.length > MAX_IMAGES) fail('invalid-argument', 'unknown');
  return raw.map((image: { mimeType?: unknown; data?: unknown }) => {
    const mimeType = image?.mimeType;
    const most = typeof mimeType === 'string' && raw.length === 1 ? fileBytes(mimeType) : null;
    if (typeof mimeType !== 'string' || !(most || IMAGE_TYPES.has(mimeType))) fail('invalid-argument', 'unknown');
    // A file's bytes exactly: the app checks its own against the same number.
    if (
      typeof image.data !== 'string' ||
      (most ? Buffer.byteLength(image.data, 'base64') > most : (image.data.length * 3) / 4 > MAX_IMAGE_BYTES)
    ) {
      fail('invalid-argument', 'unknown', 'tooLarge');
    }
    return { mimeType, data: image.data };
  });
}

/**
 * Refuses a file that asks for a password, one that cannot be opened (not what
 * it says, broken, or too costly to open), a PDF of more than MAX_PDF_PAGES and
 * an Office file that unpacks to too much. A PDF that only restricts printing
 * or copying opens without a password, and is taken. Returns what to send: a
 * .docx has its merged cells filled, and any other is as it came.
 */
async function openFile(file: GeminiImage): Promise<GeminiImage> {
  const { mimeType, data } = file;
  const bytes = Buffer.from(data, 'base64');
  let refusal: PdfRefusal | OfficeRefusal | null;
  if (isOffice(mimeType)) refusal = officeRefusal(bytes, mimeType);
  // Readers look for the header in the first 1024 bytes, not at the first one.
  else if (!bytes.subarray(0, 1024).includes('%PDF-')) refusal = 'unopenable';
  else refusal = await pdfRefusal(bytes, MAX_PDF_PAGES);
  if (refusal) fail('invalid-argument', 'unknown', refusal);
  if (mimeType !== DOCX_TYPE) return file;
  const filled = fillMergedCells(bytes);
  if (filled === 'tooLarge') fail('invalid-argument', 'unknown', filled);
  return filled === bytes ? file : { mimeType, data: filled.toString('base64') };
}

/**
 * The most one recognition may cost: every model answers, to its full length,
 * and no answer can be read. An Office file is taken to fill the model's
 * context, since its own word is all there is on how much is in it (.doc and
 * .xls do not even say).
 */
const mostCost = (mimeType: string) => {
  const office = isOffice(mimeType);
  const one = costOf({ inputTokens: office ? 1_048_576 : 20_000, outputTokens: MAX_OUTPUT_TOKENS });
  return one * (office ? DEFAULT_MODELS.filter(readsOffice) : DEFAULT_MODELS).length;
};

/**
 * What the calls out now may cost, by call: `held.{id}`, beside the costUsd it
 * becomes when the call is back. An instance that dies never says so, so
 * after HOLD_MS, longer than the function may run (420 s), it no longer
 * counts, and the next call clears it away.
 */
const HOLD_MS = 10 * 60_000;
type Held = Record<string, { costUsd: number; until: number }>;
const heldIn = (doc: DocumentSnapshot) => (doc.get('held') as Held | undefined) ?? {};

/** The month's money in [doc] that is spent. */
const spentIn = (doc: DocumentSnapshot) => (doc.get('costUsd') as number | undefined) ?? 0;

/** That, and what is held for the calls out at [now]. */
function committed(doc: DocumentSnapshot, now: Date) {
  const held = Object.values(heldIn(doc)).filter((h) => h.until > now.getTime());
  return held.reduce((sum, h) => sum + h.costUsd, spentIn(doc));
}

/** The `held` to merge into [doc] for a new call [id]: it, and those past their time gone. */
function hold(doc: DocumentSnapshot, id: string, costUsd: number, now: Date) {
  const past = Object.entries(heldIn(doc)).filter(([, h]) => h.until <= now.getTime());
  return {
    ...Object.fromEntries(past.map(([old]) => [old, FieldValue.delete()])),
    [id]: { costUsd, until: now.getTime() + HOLD_MS },
  };
}

/**
 * Refuses when the church's photos or money, or the platform's budget, for
 * the month are used up. When it is only what the calls out may cost that
 * leaves no room, it is unavailable: there is room again once they are back,
 * and the app must not say next month. One more is let in while any is left,
 * so the month may end over by one call at most: an Office file, held at
 * several dollars and costing cents, is not refused for the last few of them.
 */
function assertQuota(usage: DocumentSnapshot, budget: DocumentSnapshot, now: Date) {
  if (spentIn(budget) >= MONTHLY_BUDGET_USD) fail('resource-exhausted', 'quotaExceeded', 'platform');
  if (((usage.get('photos') as number | undefined) ?? 0) >= PHOTOS_PER_MONTH || spentIn(usage) >= CHURCH_BUDGET_USD) {
    fail('resource-exhausted', 'quotaExceeded', 'church');
  }
  if (committed(budget, now) >= MONTHLY_BUDGET_USD || committed(usage, now) >= CHURCH_BUDGET_USD) {
    fail('unavailable', 'unavailable');
  }
}

/** Firestore gave up on a transaction, others having held its documents too long; nothing was written. */
const isContention = (e: unknown) => (e as { code?: unknown } | null)?.code === 10; // ABORTED

export async function recognizeRoster(deps: Deps & { gemini: Gemini }, caller: Caller | null, data: unknown) {
  const { type, cid, church } = await rosterEditorAccess(deps, caller, data);
  const timeZone = timeZoneOf(church);
  let images = parseImages((data as { images?: unknown })?.images);
  const { mimeType } = images[0];
  const { db } = deps;
  const usageRef = db.doc(`churches/${cid}/usage/${monthKey(deps.now(), timeZone)}`);
  const budgetRef = db.doc(`platform/photoBudget_${platformMonth(deps.now())}`);

  // Before a photo is counted: a file refused here costs the church nothing.
  // And with nothing left, no file is opened for it.
  if (fileBytes(mimeType)) {
    const [usage, budget] = await Promise.all([usageRef.get(), budgetRef.get()]);
    assertQuota(usage, budget, deps.now());
    images = [await openFile(images[0])];
  }

  // Reserve one photo and the most it may cost before calling, so that two
  // editors at once cannot both take the last one, nor many calls at once
  // spend past the budget.
  const id = randomUUID();
  await db.runTransaction(async (tx) => {
    const [usage, budget] = await Promise.all([tx.get(usageRef), tx.get(budgetRef)]);
    const now = deps.now();
    assertQuota(usage, budget, now);
    const updatedAt = FieldValue.serverTimestamp();
    const most = mostCost(mimeType);
    tx.set(usageRef, { photos: FieldValue.increment(1), held: hold(usage, id, most, now), updatedAt }, { merge: true });
    tx.set(budgetRef, { held: hold(budget, id, most, now), updatedAt }, { merge: true });
  }).catch((e) => {
    if (!isContention(e)) throw e;
    console.warn('photo not reserved', scrub(String(e)));
    fail('unavailable', 'unavailable');
  });

  /**
   * What it did cost, in place of what was held; and the photo back when
   * nothing was read. Never throws: the editor hears how the photo went, not
   * the books, and what is held runs out by itself.
   */
  const settle = async (tokens: Tokens, { read }: { read: boolean }) => {
    const costUsd = costOf(tokens);
    const spent = {
      costUsd: FieldValue.increment(costUsd),
      held: { [id]: FieldValue.delete() },
      updatedAt: FieldValue.serverTimestamp(),
    };
    const writes = await Promise.allSettled([
      (async () => usageRef.set({ ...spent, photos: FieldValue.increment(read ? 0 : -1) }, { merge: true }))(),
      (async () => budgetRef.set({ ...spent, calls: FieldValue.increment(read || costUsd > 0 ? 1 : 0) }, { merge: true }))(),
    ]);
    for (const w of writes) if (w.status === 'rejected') console.warn('photo spend not recorded', scrub(String(w.reason)));
  };

  let tokens: Tokens = { inputTokens: 0, outputTokens: 0 };
  let answer;
  try {
    const promptAndDuties = await churchPrompt(deps, { cid, church }, type, { calendar: true, undecided: true });
    let prompt = promptAndDuties.prompt;
    if (mimeType === PDF_TYPE) prompt = `${prompt}\n${PDF_PROMPT}`;
    if (isOffice(mimeType)) prompt = `${prompt}\n${officePrompt(dateKeyIn(timeZone, deps.now()))}`;
    const result = await deps.gemini(prompt, images);
    tokens = result;
    const usage = await usageRef.get();
    const { rows, undecided } = splitUndecided(result.rows);
    answer = {
      rows: await blankUnlisted(rows, { db, cid, type, duties: promptAndDuties.duties }),
      undecided,
      calendarEvents: (result.calendarEvents ?? []).map(tidyTimes),
      remaining: Math.max(0, PHOTOS_PER_MONTH - ((usage.get('photos') as number) ?? 0)),
    };
  } catch (e) {
    await settle(e instanceof Unread ? e.tokens : tokens, { read: false });
    throw e;
  }
  await settle(tokens, { read: true });
  return answer;
}

/** Before those that answered 503 are asked again. */
const RETRY_DELAYS_MS = [3000, 10000];

/**
 * How long the models may take, all together. The app waits 190 s, and from
 * #270c on the time a file takes to send at 1 Mbps besides; up to 20 go to
 * starting the function, reading the church and opening a PDF. The function
 * itself has 420 s, so that a file slow to arrive does not have it stopped
 * half way (index.ts). Ten pages take Gemini 4 60 to 70 s, and
 * gemini-3.8-flash 35.
 */
const ALL_CALLS_MS = 160_000;
/** One that hangs is given up on after this, which leaves LAST_CALL_MS for the last. */
const FIRST_CALL_MS = 90_000;
const LAST_CALL_MS = ALL_CALLS_MS - FIRST_CALL_MS;
/** With less than this a call is not started: a page takes 9 s at best. */
const LEAST_CALL_MS = 20_000;

/** Where Gemini runs and how to sign the call: the Functions service account. */
export interface VertexConfig {
  project: string;
  accessToken: () => Promise<string>;
}

/**
 * The real Gemini call, through Vertex AI. When a model fails, however it
 * does, the next is asked; those that were only busy (503) are asked again
 * once all have been. Vertex bills the project's Cloud Billing
 * account; the Gemini API in AI Studio has its own prepaid credit, which the
 * Cloud free trial does not cover.
 */
export function geminiClient(vertex: VertexConfig, models: string[] = DEFAULT_MODELS): Gemini {
  const base = `https://aiplatform.googleapis.com/v1/projects/${vertex.project}/locations/global/publishers/google/models`;
  return async (prompt, images) => {
    const office = images.some((i) => isOffice(i.mimeType));
    const body = JSON.stringify({
      contents: [
        {
          role: 'user',
          parts: [{ text: prompt }, ...images.map((i) => ({ inlineData: { mimeType: i.mimeType, data: i.data } }))],
        },
      ],
      generationConfig: {
        // For gemini-3.8-flash. Gemini 4's sampling is fixed, and this ignored.
        temperature: 0,
        // Reading a sheet needs little thought: LOW read the same cells as the
        // default (MEDIUM) in about half the time (15 s, not 20 to 45 s).
        // Gemini 4 Hydrogen takes no less: MINIMAL or a thinkingBudget is a 400.
        thinkingConfig: { thinkingLevel: 'LOW' },
        responseMimeType: 'application/json',
        maxOutputTokens: MAX_OUTPUT_TOKENS,
        responseSchema: {
          type: 'OBJECT', required: ['rows', 'calendarEvents'],
          properties: {
            rows: {
              type: 'ARRAY', description: '服事表各日，一天一列',
              items: {
                type: 'OBJECT', required: ['date', 'duties'], description: '同一天只出現一次',
                properties: {
                  date: { type: 'STRING', description: 'YYYY-MM-DD' },
                  duties: {
                    description: '服事項目和人名，照原文',
                    type: 'ARRAY', items: {
                      type: 'OBJECT', required: ['role', 'people'],
                      properties: {
                        role: { type: 'STRING', description: '服事項目，照原文' },
                        people: { type: 'ARRAY', items: { type: 'STRING' }, description: '只放人的名字，照原文；空白填空陣列，寫著待定等字樣的填 ["待定"]' },
                      },
                    },
                  },
                  events: {
                    type: 'ARRAY', items: {
                      type: 'OBJECT', required: ['name'], // no color = 每週主題
                      properties: {
                        name: { type: 'STRING', description: '活動或每週主題名稱，照原文；每週主題一天只有一個，多段文字用「 · 」接成一個' },
                        color: { type: 'INTEGER', minimum: 0, maximum: 5, description: '0 到 5 的色票編號，不是 RGB；每週主題不給 color' },
                      },
                    },
                  },
                },
              },
            },
            calendarEvents: {
              type: 'ARRAY',
              items: {
                type: 'OBJECT', required: ['title', 'confidence'],
                // Without this Gemini writes the fields by name, endTime
                // before startTime, and puts what it left out into startTime.
                propertyOrdering: ['title', 'date', 'endDate', 'startTime', 'endTime', 'allDay', 'notes', 'confidence'],
                properties: {
                  title: { type: 'STRING' },
                  date: { type: 'STRING', nullable: true, description: 'YYYY-MM-DD, first day' },
                  endDate: { type: 'STRING', nullable: true, description: 'YYYY-MM-DD, last day' },
                  startTime: { type: 'STRING', nullable: true, description: 'HH:mm' },
                  endTime: { type: 'STRING', nullable: true, description: 'HH:mm' },
                  allDay: { type: 'BOOLEAN' },
                  notes: { type: 'STRING' },
                  confidence: { type: 'STRING', enum: ['high', 'low'] },
                },
              },
            },
          },
        },
      },
    });
    const ends = Date.now() + ALL_CALLS_MS;
    const tokens: Tokens = { inputTokens: 0, outputTokens: 0 };
    let unreadable = false;
    // An Office file is only sent to those that take one: a 3.x model answers 400.
    let round = office ? models.filter(readsOffice) : models;
    for (const delay of [0, ...RETRY_DELAYS_MS]) {
      if (ends - Date.now() - delay < LEAST_CALL_MS) break;
      if (delay) await new Promise((r) => setTimeout(r, delay));
      const busy: string[] = [];
      const queue = [...round];
      while (queue.length > 0) {
        const left = ends - Date.now();
        if (left < LEAST_CALL_MS) break;
        let most = Math.min(FIRST_CALL_MS, left - LAST_CALL_MS);
        // Time for one more, as after one that hung: the last, not the next,
        // which is as slow. Should it fail at once, those passed over follow.
        if (queue.length === 1 || most < LEAST_CALL_MS) {
          queue.unshift(queue.pop()!);
          most = left;
        }
        const model = queue.shift()!;
        const answer = await ask(model, body, most);
        if ('found' in answer || 'finishReason' in answer) {
          tokens.inputTokens += answer.tokens.inputTokens;
          tokens.outputTokens += answer.tokens.outputTokens;
        }
        if ('found' in answer) return { ...answer.found, ...tokens };
        unreadable = 'finishReason' in answer;
        if ('finishReason' in answer) {
          console.warn('gemini unreadable', model, answer.finishReason);
          continue;
        }
        // The reason (no permission, API off, model gone) is only in the answer.
        console.warn('gemini refused', model, answer.status, scrub(answer.detail));
        if (answer.status === 503) busy.push(model);
      }
      if (busy.length === 0) break;
      round = busy;
    }
    throw new Unread(tokens, unreadable && !office);
  };

  /** One call to [model], given up on after [most] ms. */
  async function ask(model: string, body: string, most: number): Promise<Answer> {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), most);
    try {
      const response = await fetch(`${base}/${encodeURIComponent(model)}:generateContent`, {
        method: 'POST',
        headers: { authorization: `Bearer ${await vertex.accessToken()}`, 'content-type': 'application/json' },
        body,
        signal: controller.signal,
      });
      if (!response.ok) return { status: response.status, detail: (await response.text().catch(() => '')).slice(0, 500) };
      return readReply(await response.json());
    } catch (e) {
      return { status: controller.signal.aborted ? 'timeout' : 'failed', detail: String(e).slice(0, 500) };
    } finally {
      clearTimeout(timer);
    }
  }
}

type Found = { rows: unknown[]; calendarEvents: unknown[] };

/** What one call came to: the roster, an answer that is not one (billed all the same), or none. */
type Answer =
  | { tokens: Tokens; found: Found }
  | { tokens: Tokens; finishReason: string }
  | { status: number | 'timeout' | 'failed'; detail: string };

function readReply(reply: unknown): Answer {
  const payload = reply as {
    candidates?: { content?: { parts?: { text?: string }[] }; finishReason?: string }[];
    usageMetadata?: { promptTokenCount?: number; candidatesTokenCount?: number; thoughtsTokenCount?: number };
  };
  const candidate = payload.candidates?.[0];
  const text = (candidate?.content?.parts ?? []).map((p) => p.text ?? '').join('').trim();
  const tokens: Tokens = {
    inputTokens: payload.usageMetadata?.promptTokenCount ?? 0,
    // Thinking is billed as output but counted apart from the candidates.
    outputTokens: (payload.usageMetadata?.candidatesTokenCount ?? 0) + (payload.usageMetadata?.thoughtsTokenCount ?? 0),
  };
  const finishReason = candidate?.finishReason ?? 'none';
  // Cut short, whether or not what there is parses: days would be missing with nobody told.
  if (finishReason === 'MAX_TOKENS') return { tokens, finishReason };
  let parsed: unknown;
  try {
    parsed = JSON.parse(text);
  } catch {
    return { tokens, finishReason };
  }
  // The object the schema asks for; a bare array is rows alone.
  const rows = Array.isArray(parsed) ? parsed : (parsed as { rows?: unknown } | null)?.rows;
  if (!Array.isArray(rows)) return { tokens, finishReason };
  const events = Array.isArray(parsed) ? [] : (parsed as { calendarEvents?: unknown }).calendarEvents;
  return { tokens, found: { rows, calendarEvents: Array.isArray(events) ? events : [] } };
}
