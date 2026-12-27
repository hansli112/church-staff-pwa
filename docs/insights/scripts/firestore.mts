// 唯讀收集。只用 get()／listDocuments()，每個查詢都用 select() 只取需要的欄位。
// 姓名、項目名稱在記憶體裡加亂數雜湊；教會名稱只留判斷結果。奉獻只看有沒有填，不讀金額。
// 輸出到 RAW_DIR（run.sh 的暫存區，跑完刪掉）。
import { createRequire } from 'module';
import { writeFileSync } from 'fs';
import { createHash, randomBytes } from 'crypto';

const env = (k: string) => { const v = process.env[k]; if (!v) throw new Error(`缺環境變數 ${k}`); return v; };
const r = createRequire(`${env('MARTHA_REPO')}/functions/package.json`);
const { initializeApp } = r('firebase-admin/app');
const { getFirestore } = r('firebase-admin/firestore');
initializeApp({ projectId: env('MARTHA_PROJECT') });
const db = getFirestore();
const ownEmail = new RegExp(env('OWN_EMAIL_RE'), 'i');
const ownChurch = new RegExp(env('OWN_CHURCH_RE'));

const salt = randomBytes(16).toString('hex');
const h = (s: any) => (typeof s === 'string' ? createHash('sha256').update(salt + s.trim()).digest('hex').slice(0, 12) : null);
const ms = (t: any) => (t?.toMillis ? t.toMillis() : typeof t === 'string' ? Date.parse(t) : null);
const cid = (d: any) => d.ref.parent.parent.id;
let reads = 0;
async function all(q: any) {
  const out: any[] = [];
  let last: any = null;
  for (;;) {
    let x = q.limit(2000);
    if (last) x = x.startAfter(last);
    const s = await x.get();
    reads += s.size;
    out.push(...s.docs);
    if (s.size < 2000) return out;
    last = s.docs[s.size - 1];
  }
}
const group = (name: string, fields: string[]) => all(db.collectionGroup(name).select(...fields));
const coll = (name: string, fields: string[]) => all(db.collection(name).select(...fields));

/** 名稱是測試、示範、審查用的。英文只認整個字，避免誤判。 */
const isTest = (n: string) =>
  /測試|测试|試用|试用|試試|试试|示範|範例|示范|范例|審查|审查/.test(n) ||
  /(^|[^a-z])(test|testing|tests|demo|sample|review)([^a-z]|$)/i.test(n) ||
  (/^test/i.test(n) && !/^testi|^testa/i.test(n));

const jobs: Record<string, () => Promise<any>> = {
  churches: async () => (await coll('churches', ['name', 'status', 'createdBy', 'createdAt', 'timeZone', 'attendanceSince'])).map((d) => {
    const n = String(d.get('name') ?? '').trim();
    return { id: d.id, status: d.get('status'), by: d.get('createdBy'), at: ms(d.get('createdAt')) ?? ms(d.createTime), tz: d.get('timeZone') ?? 'Asia/Taipei', attend: !!d.get('attendanceSince'), skip: ownChurch.test(n) || isTest(n) };
  }),
  users: async () => (await coll('users', ['email', 'seenOn', 'fcm', 'appLocale', 'locale', 'notificationsSeenAt', 'pushStatus.platform'])).map((d) => ({
    id: d.id, own: ownEmail.test(String(d.get('email') ?? '')), seen: d.get('seenOn') ?? null, tok: Object.keys(d.get('fcm') ?? {}).length,
    lang: d.get('appLocale') ?? d.get('locale') ?? null, plat: d.get('pushStatus.platform') ?? null,
    seenAt: Object.fromEntries(Object.entries(d.get('notificationsSeenAt') ?? {}).map(([k, v]) => [k, ms(v)])),
  })),
  members: async () => (await group('members', ['role', 'joinedAt', 'groups', 'leadTypes', 'leadDuties', 'leadMinistries', 'leadSmallGroups', 'name'])).map((d) => ({
    c: cid(d), u: d.id, n: h(d.get('name')), at: ms(d.get('joinedAt')) ?? ms(d.createTime), admin: d.get('role') === 'admin', groups: d.get('groups') ?? [],
    lead: (d.get('leadTypes')?.length ?? 0) + (d.get('leadMinistries')?.length ?? 0) + (d.get('leadSmallGroups')?.length ?? 0) + (Array.isArray(d.get('leadDuties')) ? d.get('leadDuties').length : 0),
    sched: (d.get('leadTypes')?.length ?? 0) + (Array.isArray(d.get('leadDuties')) ? d.get('leadDuties').length : 0),
  })),
  pending: async () => (await group('pendingMembers', ['name', 'addedAt', 'heardBy'])).map((d) => ({ c: cid(d), id: d.id, n: h(d.get('name')), at: ms(d.get('addedAt')) ?? ms(d.createTime), heard: d.get('heardBy') ?? [] })),
  rosters: async () => (await group('rosters', ['type', 'dateKey', 'duties', 'noService', 'updatedAt', 'via', 'cancelledAt'])).map((d) => ({
    c: cid(d), type: d.get('type') ?? null, day: d.get('dateKey'), no: !!d.get('noService'), cancel: !!d.get('cancelledAt'), up: ms(d.get('updatedAt')), ct: ms(d.createTime), via: d.get('via') ?? null,
    // 每一格：小組的跳過，其餘是 [姓名雜湊, 帳號或未加入同工的 id]
    p: (d.get('duties') ?? []).flatMap((x: any) => (x.people ?? []).filter((p: any) => !x.groups?.[p]).map((p: any) => [h(p), x.uids?.[p] ?? null])),
    any: (d.get('duties') ?? []).some((x: any) => (x.people ?? []).length > 0),
  })),
  unavailable: async () => (await group('unavailable', ['updatedAt', 'asked', 'sentAt'])).map((d) => ({ c: cid(d), id: d.id, ct: ms(d.createTime), up: ms(d.get('updatedAt')), asked: !!d.get('asked'), sent: !!d.get('sentAt') })),
  swaps: async () => (await group('swapRequests', ['kind', 'status', 'dateKey', 'from', 'createdAt'])).map((d) => ({ c: cid(d), kind: d.get('kind'), st: d.get('status'), day: d.get('dateKey'), from: d.get('from'), cr: ms(d.get('createdAt')) ?? ms(d.createTime), ut: ms(d.updateTime) })),
  invites: async () => (await coll('invites', ['cid', 'createdAt'])).map((d) => ({ c: d.get('cid'), at: ms(d.get('createdAt')) ?? ms(d.createTime) })),
  notifications: async () => (await group('notifications', ['cid', 'kind', 'at'])).map((d) => ({ u: d.ref.parent.parent.id, c: d.get('cid'), k: d.get('kind'), at: ms(d.get('at')) })),
  activity: async () => (await Promise.all((await db.collection('activity').listDocuments()).filter((w: any) => /^\d{4}-/.test(w.id)).map(async (w: any) =>
    (await all(w.collection('people').select('opened', 'acts'))).map((d) => ({ w: w.id, u: d.id, opened: d.get('opened') ?? [], acts: d.get('acts') ?? {} }))))).flat(),
  // 下面這些只要「哪間教會、哪天有」，不取內容
  smallGroups: async () => (await group('smallGroups', [])).map((d) => ({ c: cid(d), ct: ms(d.createTime) })),
  notes: async () => (await group('rosterNotes', ['updatedAt'])).map((d) => ({ c: cid(d), ct: ms(d.createTime) })),
  households: async () => (await group('households', [])).map((d) => ({ c: cid(d), ct: ms(d.createTime) })),
  shares: async () => (await group('shareSnapshots', ['sharedAt'])).map((d) => ({ c: cid(d), ct: ms(d.createTime) })),
  feeds: async () => (await coll('calendarFeeds', ['cid', 'createdAt'])).map((d) => ({ c: d.get('cid'), ct: ms(d.get('createdAt')) ?? ms(d.createTime) })),
  attendance: async () => (await group('days', [])).filter((d) => d.ref.path.includes('/attendance/')).map((d) => ({ c: d.ref.path.split('/')[1], ct: ms(d.createTime) })),
  offerings: async () => (await group('filled', [])).filter((d) => d.ref.path.includes('/offerings/')).map((d) => ({ c: d.ref.path.split('/')[1], ct: ms(d.createTime) })),
};

const o: any = { at: Date.now() };
// ponytail: 全部同時查；資料量到幾十萬筆再改成分批
await Promise.all(Object.entries(jobs).map(async ([k, f]) => { o[k] = await f(); }));

// 每間使用中教會的三份設定：只取有沒有
const ids = o.churches.filter((c: any) => c.status === 'active').map((c: any) => c.id);
o.settings = {};
for (const [name, field] of [['calendar', 'connected'], ['webhook', 'events'], ['ministries', 'ministries']]) {
  const have: string[] = [];
  for (let i = 0; i < ids.length; i += 300) {
    const s = await db.getAll(...ids.slice(i, i + 300).map((id: string) => db.doc(`churches/${id}/settings/${name}`)), { fieldMask: [field] });
    reads += s.length;
    for (const d of s) { const v = d.get(field); if (d.exists && (Array.isArray(v) ? v.length : v)) have.push(d.ref.parent.parent!.id); }
  }
  o.settings[name] = have;
}
o.reads = reads;
writeFileSync(`${env('RAW_DIR')}/firestore.json`, JSON.stringify(o), { mode: 0o600 });
console.error(`Firestore 讀了 ${reads} 筆`);
