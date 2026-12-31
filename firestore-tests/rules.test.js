// firestore.rules 的安全規則測試，跑在 Firestore emulator 上。
//
//   cd firestore-tests && npm install && npm test
//
// 所有教會共用同一個 project，路徑裡的 cid 就是唯一的隔離邊界。最重要的
// 一組是「跨教會隔離」：A 教會的管理員在 B 教會什麼都不能做。
import assert from 'node:assert';
import { readFileSync } from 'node:fs';
import { after, before, describe, it } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  collection,
  collectionGroup,
  deleteDoc,
  deleteField,
  doc,
  getDoc,
  getDocs,
  query,
  setDoc,
  updateDoc,
  serverTimestamp,
  Timestamp,
  where,
} from 'firebase/firestore';

// 預設值要跟 firebase.json 的 emulators.firestore.port 一致。
const [host, port] = (process.env.FIRESTORE_EMULATOR_HOST ?? '127.0.0.1:8181').split(':');

let testEnv;

const A = 'church-a';
const B = 'church-b';
const SUSPENDED = 'church-s';

const ADMIN_A = 'admin-a';
const MEMBER_A = 'member-a';
const EDITOR_A = 'editor-a'; // sunday 的負責人（leadTypes），不在任何權限群組
const MINISTRY_LEAD_A = 'ministry-lead-a'; // 事工負責人（2026-12-10：只經 editLedDuties 加服事項目，不能直接寫服事表）
const OFFICE_A = 'office-a'; // 行政：roster-editors 和 calendar-editors
const ADMIN_B = 'admin-b';
const MEMBER_S = 'member-s'; // 停用教會的同工
const STRANGER = 'stranger'; // 有登入，但不屬於任何教會

function memberDoc(uid, role, groups, zoneTypes, leads = {}) {
  const document = { uid, name: `姓名-${uid}`, email: `${uid}@example.com`, role, zones: [] };
  if (groups !== undefined) document.groups = groups;
  if (zoneTypes !== undefined) document.zoneTypes = zoneTypes;
  if (leads.types !== undefined) document.leadTypes = leads.types;
  if (leads.ministries !== undefined) document.leadMinistries = leads.ministries;
  if (leads.smallGroups !== undefined) document.leadSmallGroups = leads.smallGroups;
  if (leads.duties !== undefined) document.leadDuties = leads.duties;
  return document;
}

function services(ids) {
  return { services: ids.map((id) => ({ id, name: id })), ids };
}

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: 'demo-martha',
    firestore: {
      rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'),
      host,
      port: Number(port),
    },
  });
  await testEnv.clearFirestore();

  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    const put = (path, data) => setDoc(doc(db, path), data);

    await put(`churches/${A}`, { name: '恩典堂', status: 'active' });
    await put(`churches/${B}`, { name: '活水堂', status: 'active' });
    await put(`churches/${SUSPENDED}`, { name: '停用堂', status: 'suspended' });

    // 兩間教會都有 sunday —— 同名的聚會別 ID 不能讓權限跨教會生效。
    await put(`churches/${A}/settings/services`, services(['sunday', 'youth']));
    await put(`churches/${B}/settings/services`, services(['sunday', 'kids']));
    await put(`churches/${SUSPENDED}/settings/services`, services(['sunday']));
    await put(`churches/${A}/settings/roster_templates`, { sunday: ['領會'] });
    await put(`churches/${B}/settings/roster_templates`, { sunday: ['司琴'] });

    await put(`churches/${A}/members/${ADMIN_A}`, memberDoc(ADMIN_A, 'admin'));
    await put(`churches/${A}/members/${MEMBER_A}`, memberDoc(MEMBER_A, 'member'));
    await put(`churches/${A}/members/${EDITOR_A}`, memberDoc(EDITOR_A, 'staff', [], ['sunday'], { types: ['sunday'] }));
    await put(`churches/${A}/members/${MINISTRY_LEAD_A}`, memberDoc(MINISTRY_LEAD_A, 'staff', [], ['sunday'], { ministries: ['worship'], duties: ['sunday/攝影'] }));
    await put(`churches/${A}/members/${OFFICE_A}`, memberDoc(OFFICE_A, 'staff', ['roster-editors', 'calendar-editors']));
    await put(`churches/${B}/members/${ADMIN_B}`, memberDoc(ADMIN_B, 'admin'));
    await put(`churches/${SUSPENDED}/members/${MEMBER_S}`, memberDoc(MEMBER_S, 'admin'));

    await put(`churches/${A}/rosters/r-sunday`, { type: 'sunday', serviceName: '主日' });
    await put(`churches/${A}/rosters/r-youth`, { type: 'youth', serviceName: '青崇' });
    await put(`churches/${B}/rosters/r-sunday`, { type: 'sunday', serviceName: '主日' });
    await put(`churches/${SUSPENDED}/rosters/r-sunday`, { type: 'sunday' });
    await put(`churches/${A}/staff_orders/sunday`, { order: [] });

    await put(`users/${MEMBER_A}`, { name: '甲', email: `${MEMBER_A}@example.com` });
  });
});

after(async () => {
  await testEnv?.cleanup();
});

const as = (uid) => testEnv.authenticatedContext(uid).firestore();
const asAnon = () => testEnv.unauthenticatedContext().firestore();

// 每條會寫入的測試都用自己的文件，避免互相依賴執行順序。
async function seed(path, data) {
  await testEnv.withSecurityRulesDisabled((context) =>
    setDoc(doc(context.firestore(), path), data),
  );
}

describe('跨教會隔離', () => {
  it('B 的管理員讀不到 A 的教會、服事表、同工、設定', async () => {
    const db = as(ADMIN_B);
    await assertFails(getDoc(doc(db, `churches/${A}`)));
    await assertFails(getDoc(doc(db, `churches/${A}/rosters/r-sunday`)));
    await assertFails(getDocs(collection(db, `churches/${A}/rosters`)));
    await assertFails(getDocs(collection(db, `churches/${A}/members`)));
    await assertFails(getDoc(doc(db, `churches/${A}/members/${ADMIN_A}`)));
    await assertFails(getDoc(doc(db, `churches/${A}/settings/roster_templates`)));
    await assertFails(getDoc(doc(db, `churches/${A}/staff_orders/sunday`)));
  });

  it('B 的管理員寫不了 A 的任何東西', async () => {
    const db = as(ADMIN_B);
    await assertFails(setDoc(doc(db, `churches/${A}/rosters/from-b`), { type: 'sunday' }));
    await assertFails(updateDoc(doc(db, `churches/${A}/rosters/r-sunday`), { note: 'x' }));
    await assertFails(deleteDoc(doc(db, `churches/${A}/rosters/r-youth`)));
    await assertFails(setDoc(doc(db, `churches/${A}/staff_orders/sunday`), { order: [] }));
    await assertFails(setDoc(doc(db, `churches/${A}/settings/roster_templates`), {}));
    await assertFails(updateDoc(doc(db, `churches/${A}/members/${MEMBER_A}`), { role: 'staff' }));
    await assertFails(deleteDoc(doc(db, `churches/${A}/members/${MEMBER_A}`)));
  });

  it('B 的管理員不能把自己加進 A', async () => {
    await assertFails(
      setDoc(doc(as(ADMIN_B), `churches/${A}/members/${ADMIN_B}`), memberDoc(ADMIN_B, 'admin')),
    );
  });

  it('事工負責人（含已負責某服事項目）不能直接寫服事表，只能經 editLedDuties', async () => {
    const db = as(MINISTRY_LEAD_A);
    await assertSucceeds(getDoc(doc(db, `churches/${A}/rosters/r-sunday`)));
    await assertFails(updateDoc(doc(db, `churches/${A}/rosters/r-sunday`), { duties: [{ role: '攝影', people: [] }] }));
    await assertFails(updateDoc(doc(db, `churches/${A}/rosters/r-sunday`), { dutyOrder: ['攝影'] }));
    await assertFails(setDoc(doc(db, `churches/${A}/rosters/new-day`), { type: 'sunday', duties: [] }));
    await assertFails(deleteDoc(doc(db, `churches/${A}/rosters/r-sunday`)));
  });

  it('A 的 sunday 編輯者動不了 B 的 sunday 服事表', async () => {
    const db = as(EDITOR_A);
    await assertSucceeds(updateDoc(doc(db, `churches/${A}/rosters/r-sunday`), { note: 'ok' }));
    await assertFails(updateDoc(doc(db, `churches/${B}/rosters/r-sunday`), { note: 'x' }));
    await assertFails(setDoc(doc(db, `churches/${B}/rosters/new`), { type: 'sunday' }));
  });

  it('A 的管理員不能把只存在於 B 的聚會別塞進 A 的牧區', async () => {
    await assertFails(
      updateDoc(doc(as(ADMIN_A), `churches/${A}/members/${MEMBER_A}`), { zoneTypes: ['kids'] }),
    );
  });

  it('沒有人能跨教會查服事表（collection group）', async () => {
    await assertFails(getDocs(collectionGroup(as(ADMIN_A), 'rosters')));
    await assertFails(
      getDocs(query(collectionGroup(as(ADMIN_A), 'rosters'), where('type', '==', 'sunday'))),
    );
  });

  it('沒有人能列出所有教會', async () => {
    await assertFails(getDocs(collection(as(ADMIN_A), 'churches')));
    await assertFails(getDocs(collection(as(STRANGER), 'churches')));
  });

  it('不屬於任何教會的人什麼都讀不到', async () => {
    const db = as(STRANGER);
    await assertFails(getDoc(doc(db, `churches/${A}`)));
    await assertFails(getDoc(doc(db, `churches/${A}/rosters/r-sunday`)));
    await assertFails(getDoc(doc(db, `churches/${A}/settings/services`)));
  });

  it('未登入什麼都讀不到', async () => {
    const db = asAnon();
    await assertFails(getDoc(doc(db, `churches/${A}`)));
    await assertFails(getDoc(doc(db, `churches/${A}/rosters/r-sunday`)));
    await assertFails(getDocs(collectionGroup(db, 'members')));
  });
});

describe('教會切換：查自己的 membership', () => {
  it('用 uid == 自己做 collection group 查詢，只拿到自己的', async () => {
    const snap = await assertSucceeds(
      getDocs(query(collectionGroup(as(MEMBER_A), 'members'), where('uid', '==', MEMBER_A))),
    );
    assert.deepStrictEqual(
      snap.docs.map((d) => d.ref.path),
      [`churches/${A}/members/${MEMBER_A}`],
    );
  });

  it('不帶條件、或查別人的 uid，都不行', async () => {
    const db = as(MEMBER_A);
    await assertFails(getDocs(collectionGroup(db, 'members')));
    await assertFails(getDocs(query(collectionGroup(db, 'members'), where('uid', '==', ADMIN_B))));
  });

  it('停用教會的同工還查得到自己的 membership 跟教會狀態', async () => {
    const db = as(MEMBER_S);
    await assertSucceeds(
      getDocs(query(collectionGroup(db, 'members'), where('uid', '==', MEMBER_S))),
    );
    const church = await assertSucceeds(getDoc(doc(db, `churches/${SUSPENDED}`)));
    assert.strictEqual(church.data().status, 'suspended');
  });
});

describe('教會本身', () => {
  it('同工讀得到自己的教會', async () => {
    await assertSucceeds(getDoc(doc(as(MEMBER_A), `churches/${A}`)));
  });

  it('客戶端不能建立、改名、改狀態、刪除教會（交給 Cloud Functions）', async () => {
    await assertFails(
      setDoc(doc(as(STRANGER), 'churches/new-church'), { name: '新教會', status: 'active' }),
    );
    await assertFails(updateDoc(doc(as(ADMIN_A), `churches/${A}`), { name: '改名' }));
    await assertFails(updateDoc(doc(as(MEMBER_S), `churches/${SUSPENDED}`), { status: 'active' }));
    await assertFails(deleteDoc(doc(as(ADMIN_A), `churches/${A}`)));
  });

  it('從哪裡知道我們：只有後端寫（setHeardFrom），管理員也不能從 App 改', async () => {
    await assertFails(updateDoc(doc(as(ADMIN_A), `churches/${A}`), { heardFrom: { answer: 'friend' } }));
    await assertFails(updateDoc(doc(as(ADMIN_A), `churches/${A}`), { 'heardFrom.answer': 'friend' }));
    await assertFails(updateDoc(doc(as(ADMIN_A), `churches/${A}`), { homeName: '民生', heardFrom: { answer: 'friend' } }));
  });

  // 字數上限（8 個字）由 App 把關；規則的 size() 算 UTF-16 code unit，
  // 只擋濫用：上限 × 4 = 32。
  it('主畫面名稱：只有該教會的管理員能設定，最多 32 個 UTF-16 單位，也能拿掉', async () => {
    await seed(`churches/home-name`, { name: '台北靈糧堂民生分堂', status: 'active' });
    await seed(`churches/home-name/members/${ADMIN_A}`, memberDoc(ADMIN_A, 'admin'));
    await seed(`churches/home-name/members/${MEMBER_A}`, memberDoc(MEMBER_A, 'member'));
    const ref = (uid) => doc(as(uid), 'churches/home-name');
    await assertSucceeds(updateDoc(ref(ADMIN_A), { homeName: '民生靈糧堂' }));
    await assertSucceeds(updateDoc(ref(ADMIN_A), { homeName: '一二三四五六七八' }));
    await assertSucceeds(updateDoc(ref(ADMIN_A), { homeName: '👍🏽'.repeat(8) }), '8 characters, 32 units');
    await assertSucceeds(updateDoc(ref(ADMIN_A), { homeName: 'A'.repeat(32) }), 'over 8 characters: the app’s to stop');
    await assertFails(updateDoc(ref(ADMIN_A), { homeName: 'A'.repeat(33) }));
    await assertFails(updateDoc(ref(ADMIN_A), { homeName: '🙏'.repeat(16) + 'A' }), '33 units');
    await assertFails(updateDoc(ref(ADMIN_A), { homeName: '' }));
    await assertFails(updateDoc(ref(ADMIN_A), { homeName: 8 }));
    await assertFails(updateDoc(ref(ADMIN_A), { homeName: '民生', name: '改名' }));
    await assertFails(updateDoc(ref(MEMBER_A), { homeName: '民生' }));
    await assertFails(updateDoc(ref(ADMIN_A), { timeZone: 'America/Chicago' }), 'the time zone through setChurchTimeZone only');
    await assertFails(updateDoc(ref(ADMIN_B), { homeName: '民生' }), 'another church’s admin');
    await assertSucceeds(updateDoc(ref(ADMIN_A), { homeName: deleteField() }));
    await assertFails(updateDoc(doc(as(MEMBER_S), `churches/${SUSPENDED}`), { homeName: '停用' }));
  });

  it('國家或地區：只有該教會的管理員能設定，只能是 13 個國家之一或 other', async () => {
    await seed(`churches/country`, { name: '恩典堂', status: 'active' });
    await seed(`churches/country/members/${ADMIN_A}`, memberDoc(ADMIN_A, 'admin'));
    await seed(`churches/country/members/${MEMBER_A}`, memberDoc(MEMBER_A, 'member'));
    const ref = (uid) => doc(as(uid), 'churches/country');
    for (const code of ['TW', 'HK', 'MO', 'CN', 'SG', 'MY', 'US', 'CA', 'JP', 'KR', 'DE', 'GB', 'AU', 'other']) {
      await assertSucceeds(updateDoc(ref(ADMIN_A), { country: code }), code);
    }
    await assertFails(updateDoc(ref(ADMIN_A), { country: 'FR' }));
    await assertFails(updateDoc(ref(ADMIN_A), { country: 'tw' }));
    await assertFails(updateDoc(ref(ADMIN_A), { country: '' }));
    await assertFails(updateDoc(ref(ADMIN_A), { country: 1 }));
    await assertFails(updateDoc(ref(ADMIN_A), { country: 'TW', name: '改名' }));
    await assertFails(updateDoc(ref(MEMBER_A), { country: 'TW' }), 'staff only see it');
    await assertFails(updateDoc(ref(ADMIN_B), { country: 'TW' }), 'another church’s admin');
    await assertFails(updateDoc(doc(as(MEMBER_S), `churches/${SUSPENDED}`), { country: 'TW' }));
  });

  it('停用的教會：連管理員都讀寫不了裡面的東西', async () => {
    const db = as(MEMBER_S);
    await assertFails(getDoc(doc(db, `churches/${SUSPENDED}/rosters/r-sunday`)));
    await assertFails(setDoc(doc(db, `churches/${SUSPENDED}/rosters/new`), { type: 'sunday' }));
    await assertFails(getDoc(doc(db, `churches/${SUSPENDED}/settings/services`)));
  });
});

describe('同工 (members)', () => {
  it('讀得到自己，讀不到別人；行政、負責人和管理員可以列出全部', async () => {
    await assertSucceeds(getDoc(doc(as(MEMBER_A), `churches/${A}/members/${MEMBER_A}`)));
    await assertFails(getDoc(doc(as(MEMBER_A), `churches/${A}/members/${ADMIN_A}`)));
    await assertFails(getDocs(collection(as(MEMBER_A), `churches/${A}/members`)));
    await assertSucceeds(getDocs(collection(as(EDITOR_A), `churches/${A}/members`)));
    await assertSucceeds(getDocs(collection(as(ADMIN_A), `churches/${A}/members`)));
  });

  it('自己只能改 notificationPrefs', async () => {
    const ref = (db) => doc(db, `churches/${A}/members/${MEMBER_A}`);
    await assertSucceeds(updateDoc(ref(as(MEMBER_A)), { notificationPrefs: { muted: ['rosterChange'] } }));
    await assertSucceeds(updateDoc(ref(as(MEMBER_A)), { 'notificationPrefs.reminderTiming': 'dayBefore' }));
    await assertFails(updateDoc(ref(as(MEMBER_A)), { role: 'admin' }));
    await assertFails(updateDoc(ref(as(MEMBER_A)), { groups: ['roster-editors'] }));
    await assertFails(updateDoc(ref(as(MEMBER_A)), { zoneTypes: ['sunday'] }));
  });

  it('身分（#82）只有管理員能設：負責的聚會要是設定過的，負責的事工要在 settings/ministries 裡', async () => {
    await seed(`churches/${A}/settings/ministries`, { ministries: [{ id: 'worship', name: '敬拜團', duties: [] }], ids: ['worship'] });
    await seed(`churches/${A}/members/to-lead`, memberDoc('to-lead', 'staff'));
    const ref = (db) => doc(db, `churches/${A}/members/to-lead`);
    const identities = [{ kind: 'lead', service: 'sunday' }, { kind: 'lead', ministry: 'worship' }];
    await assertSucceeds(
      updateDoc(ref(as(ADMIN_A)), { identities, leadTypes: ['sunday'], leadMinistries: ['worship'], ministryStaff: ['worship'] }),
    );
    await assertFails(updateDoc(ref(as(ADMIN_A)), { leadTypes: ['kids'] }), 'not a service of this church');
    await assertFails(updateDoc(ref(as(ADMIN_A)), { leadMinistries: ['band'] }), 'no such 事工');
    await assertFails(updateDoc(ref(as(ADMIN_A)), { ministryStaff: ['band'] }));
    await assertFails(updateDoc(ref(as(ADMIN_A)), { identities: 'admin' }));
    await assertFails(updateDoc(ref(as(EDITOR_A)), { leadTypes: ['sunday'] }), 'a lead grants no lead');
    await assertFails(updateDoc(ref(as('to-lead')), { leadTypes: ['youth'] }), 'nor oneself');
    await assertFails(updateDoc(ref(as('to-lead')), { ministryStaff: [] }));
    await assertSucceeds(updateDoc(ref(as(ADMIN_A)), {
      identities: [{ kind: 'dutyLead', service: 'sunday', duty: '攝影' }], leadDuties: ['sunday/攝影'],
    }));
    await assertFails(updateDoc(ref(as(ADMIN_A)), { leadDuties: 'sunday/攝影' }));
    await assertFails(updateDoc(ref(as('to-lead')), { leadDuties: ['sunday/司琴'] }), 'nor oneself');
  });

  it('notificationPrefs 只能是已知的通知種類和提醒時間', async () => {
    const ref = doc(as(MEMBER_A), `churches/${A}/members/${MEMBER_A}`);
    await assertSucceeds(
      updateDoc(ref, { notificationPrefs: { muted: ['reminder', 'rosterChange', 'memberLeft', 'joinRequest'], reminderTiming: 'both' } }),
    );
    await assertSucceeds(updateDoc(ref, { notificationPrefs: { muted: [] } }));
    await assertFails(updateDoc(ref, { notificationPrefs: { roster: true } }));
    await assertFails(updateDoc(ref, { notificationPrefs: { muted: ['spam'] } }));
    await assertFails(updateDoc(ref, { notificationPrefs: { muted: 'reminder' } }));
    await assertFails(updateDoc(ref, { 'notificationPrefs.reminderTiming': 'hourly' }));
    await assertSucceeds(updateDoc(ref, { 'notificationPrefs.reminderHour': 8 }));
    await assertFails(updateDoc(ref, { 'notificationPrefs.reminderHour': 5 }));
    await assertFails(updateDoc(ref, { 'notificationPrefs.reminderHour': 23 }));
    await assertFails(updateDoc(ref, { 'notificationPrefs.reminderHour': '8' }));
    await assertSucceeds(updateDoc(ref, { 'notificationPrefs.reminderDays': 1 }));
    await assertSucceeds(updateDoc(ref, { 'notificationPrefs.reminderDays': 14 }));
    await assertFails(updateDoc(ref, { 'notificationPrefs.reminderDays': 0 }));
    await assertFails(updateDoc(ref, { 'notificationPrefs.reminderDays': 15 }));
    await assertFails(updateDoc(ref, { 'notificationPrefs.reminderDays': 2.5 }));
    await assertFails(updateDoc(ref, { 'notificationPrefs.reminderDays': '3' }));
    await assertFails(updateDoc(ref, { notificationPrefs: 'off' }));
  });

  it('從 self-host 搬來的舊通知種類，不擋住改提醒時間', async () => {
    await testEnv.withSecurityRulesDisabled((ctx) =>
      updateDoc(doc(ctx.firestore(), `churches/${A}/members/${MEMBER_A}`), {
        notificationPrefs: { muted: ['weeklyRoster'], legacy: true },
      }),
    );
    const ref = doc(as(MEMBER_A), `churches/${A}/members/${MEMBER_A}`);
    await assertSucceeds(updateDoc(ref, { 'notificationPrefs.reminderTiming': 'both' }));
    await assertFails(updateDoc(ref, { 'notificationPrefs.muted': ['weeklyRoster', 'spam'] }));
    await assertSucceeds(updateDoc(ref, { 'notificationPrefs.muted': ['reminder'] }));
  });

  it('改不了別人的 notificationPrefs：同教會的同工、別的教會的管理員都不行', async () => {
    const prefs = { notificationPrefs: { muted: ['reminder'] } };
    await assertFails(updateDoc(doc(as(MEMBER_A), `churches/${A}/members/${EDITOR_A}`), prefs));
    await assertFails(updateDoc(doc(as(EDITOR_A), `churches/${A}/members/${MEMBER_A}`), prefs));
    await assertFails(updateDoc(doc(as(ADMIN_B), `churches/${A}/members/${MEMBER_A}`), prefs));
    await assertFails(updateDoc(doc(as(STRANGER), `churches/${A}/members/${MEMBER_A}`), prefs));
  });

  it('客戶端不能自己加入教會（邀請走 Cloud Functions）', async () => {
    await assertFails(
      setDoc(doc(as(STRANGER), `churches/${A}/members/${STRANGER}`), memberDoc(STRANGER, 'member')),
    );
    await assertFails(
      setDoc(doc(as(ADMIN_A), `churches/${A}/members/${STRANGER}`), memberDoc(STRANGER, 'member')),
    );
  });

  it('管理員可以調整別人的角色、群組、牧區', async () => {
    const uid = 'promote-me';
    await seed(`churches/${A}/members/${uid}`, memberDoc(uid, 'member'));
    await assertSucceeds(
      updateDoc(doc(as(ADMIN_A), `churches/${A}/members/${uid}`), {
        role: 'staff',
        groups: ['roster-editors'],
        zoneTypes: ['youth'],
      }),
    );
  });

  it('全教會牧者是 pastors 群組，只有管理員給得了（2026-12-01）', async () => {
    const uid = 'make-pastor';
    await seed(`churches/${A}/members/${uid}`, memberDoc(uid, 'staff'));
    const pastor = { groups: ['pastors'], identities: [{ kind: 'pastor' }] };
    await assertFails(updateDoc(doc(as(OFFICE_A), `churches/${A}/members/${uid}`), pastor));
    await assertFails(updateDoc(doc(as(uid), `churches/${A}/members/${uid}`), pastor));
    await assertSucceeds(updateDoc(doc(as(ADMIN_A), `churches/${A}/members/${uid}`), pastor));
    // A 牧者 gives no 身分 and changes no settings: no admin.
    await assertFails(updateDoc(doc(as(uid), `churches/${A}/members/${MEMBER_A}`), { identities: [{ kind: 'office' }] }));
    await assertFails(setDoc(doc(as(uid), `churches/${A}/settings/services`), { services: [], ids: ['sunday', 'youth'] }));
  });

  it('管理員不能寫不存在的角色、群組、牧區，也不能改 uid', async () => {
    const ref = doc(as(ADMIN_A), `churches/${A}/members/${MEMBER_A}`);
    await assertFails(updateDoc(ref, { role: 'owner' }));
    await assertFails(updateDoc(ref, { groups: ['typo-editors'] }));
    await assertFails(updateDoc(ref, { zoneTypes: ['nope'] }));
    await assertFails(updateDoc(ref, { uid: ADMIN_B }));
    await assertSucceeds(updateDoc(ref, { name: 'A'.repeat(160) }), '40 characters × 4 units');
    await assertFails(updateDoc(ref, { name: 'A'.repeat(161) }));
    await assertFails(updateDoc(ref, { name: 40 }));
  });

  it('管理員不能把自己降級', async () => {
    await assertFails(
      updateDoc(doc(as(ADMIN_A), `churches/${A}/members/${ADMIN_A}`), { role: 'staff' }),
    );
  });

  it('非管理員可以自己退出；管理員不行', async () => {
    const uid = 'leaver';
    await seed(`churches/${A}/members/${uid}`, memberDoc(uid, 'staff'));
    await assertSucceeds(deleteDoc(doc(as(uid), `churches/${A}/members/${uid}`)));
    await assertFails(deleteDoc(doc(as(ADMIN_A), `churches/${A}/members/${ADMIN_A}`)));
  });

  it('管理員可以移除別人，一般同工不行', async () => {
    const uid = 'removed';
    await seed(`churches/${A}/members/${uid}`, memberDoc(uid, 'member'));
    await assertFails(deleteDoc(doc(as(MEMBER_A), `churches/${A}/members/${uid}`)));
    await assertSucceeds(deleteDoc(doc(as(ADMIN_A), `churches/${A}/members/${uid}`)));
  });

  it('被移除的人，舊 token 什麼都讀不到', async () => {
    const uid = 'kicked';
    await seed(`churches/${A}/members/${uid}`, memberDoc(uid, 'member'));
    await assertSucceeds(getDoc(doc(as(uid), `churches/${A}/rosters/r-sunday`)));
    await deleteDoc(doc(as(ADMIN_A), `churches/${A}/members/${uid}`));
    await assertFails(getDoc(doc(as(uid), `churches/${A}/rosters/r-sunday`)));
  });
});

describe('服事表 (rosters)', () => {
  it('同工讀得到，也列得出來', async () => {
    await assertSucceeds(getDoc(doc(as(MEMBER_A), `churches/${A}/rosters/r-sunday`)));
    await assertSucceeds(getDocs(collection(as(MEMBER_A), `churches/${A}/rosters`)));
  });

  it('一般同工寫不了', async () => {
    await assertFails(setDoc(doc(as(MEMBER_A), `churches/${A}/rosters/m1`), { type: 'sunday' }));
  });

  it('聚會負責人只能寫自己負責的聚會別', async () => {
    const db = as(EDITOR_A);
    await assertSucceeds(setDoc(doc(db, `churches/${A}/rosters/e1`), { type: 'sunday' }));
    await assertFails(setDoc(doc(db, `churches/${A}/rosters/e2`), { type: 'youth' }));
    await assertFails(updateDoc(doc(db, `churches/${A}/rosters/r-youth`), { note: 'x' }));
  });

  it('聚會負責人不能把別的聚會的服事表搬進自己負責的', async () => {
    await seed(`churches/${A}/rosters/move-me`, { type: 'youth' });
    await assertFails(
      updateDoc(doc(as(EDITOR_A), `churches/${A}/rosters/move-me`), { type: 'sunday' }),
    );
  });

  it('管理員可以寫任何已設定的聚會別，但不能寫未知的', async () => {
    const db = as(ADMIN_A);
    await assertSucceeds(setDoc(doc(db, `churches/${A}/rosters/a1`), { type: 'youth' }));
    await assertFails(setDoc(doc(db, `churches/${A}/rosters/a2`), { type: 'kids' }));
    await assertFails(setDoc(doc(db, `churches/${A}/rosters/a3`), {}));
  });

  it('dateKey 格式錯就擋', async () => {
    const ref = doc(as(ADMIN_A), `churches/${A}/rosters/dk`);
    await assertSucceeds(setDoc(ref, { type: 'sunday', dateKey: '2030-01-05' }));
    await assertFails(setDoc(ref, { type: 'sunday', dateKey: '2030-13-05' }));
  });

  it('沒有聚會的原因：排得到那天的人寫，要是字串，最多 30 字（規則擋 120 個 UTF-16 單位）', async () => {
    const ref = doc(as(EDITOR_A), `churches/${A}/rosters/2030-01-06_sunday`);
    const day = { type: 'sunday', dateKey: '2030-01-06', duties: [], events: [], noService: true };
    await assertSucceeds(setDoc(ref, { ...day, noServiceReason: '過年暫停' }));
    await assertSucceeds(setDoc(ref, { ...day, noServiceReason: 'x'.repeat(120) }));
    await assertFails(setDoc(ref, { ...day, noServiceReason: 'x'.repeat(121) }));
    await assertFails(setDoc(ref, { ...day, noServiceReason: 3 }));
    await assertSucceeds(setDoc(ref, day));
    await assertFails(
      setDoc(doc(as(MEMBER_A), `churches/${A}/rosters/2030-01-06_sunday`), { ...day, noServiceReason: '聯合聚會' }),
    );
    await assertFails(
      setDoc(doc(as(EDITOR_A), `churches/${A}/rosters/2030-01-05_youth`), {
        ...day, type: 'youth', dateKey: '2030-01-05', noServiceReason: '聯合聚會',
      }),
    );
  });

  it('這天自己的服事項目順序（dutyOrder）：能改這天服事表的人寫，要是字串清單、最多 100 項；別人、服事項目負責人不能；活動的服事表沒有這個欄位', async () => {
    const path = `churches/${A}/rosters/2030-01-06_sunday`;
    const day = { type: 'sunday', dateKey: '2030-01-06', duties: [], events: [] };
    await seed(path, day);
    await assertSucceeds(updateDoc(doc(as(EDITOR_A), path), { dutyOrder: ['司琴', '司會'] }));
    await assertSucceeds(updateDoc(doc(as(OFFICE_A), path), { dutyOrder: ['司會'] }));
    await assertSucceeds(updateDoc(doc(as(EDITOR_A), path), { dutyOrder: deleteField() }));
    await assertSucceeds(setDoc(doc(as(EDITOR_A), path), { ...day, dutyOrder: Array(100).fill('司') }));
    await assertFails(setDoc(doc(as(EDITOR_A), path), { ...day, dutyOrder: Array(101).fill('司') }));
    await assertFails(setDoc(doc(as(EDITOR_A), path), { ...day, dutyOrder: '司琴' }));
    await assertFails(setDoc(doc(as(EDITOR_A), path), { ...day, dutyOrder: { 0: '司琴' } }));
    await seed(path, day);
    const DUTY_LEAD = 'duty-lead-order';
    await seed(`churches/${A}/members/${DUTY_LEAD}`, memberDoc(DUTY_LEAD, 'staff', [], [], { duties: ['sunday/司琴'] }));
    await assertFails(updateDoc(doc(as(DUTY_LEAD), path), { dutyOrder: ['司琴'] }), '服事項目負責人');
    await assertFails(updateDoc(doc(as(MEMBER_A), path), { dutyOrder: ['司琴'] }));
    await assertFails(updateDoc(doc(as(STRANGER), path), { dutyOrder: ['司琴'] }));
    await assertFails(updateDoc(doc(as(ADMIN_B), path), { dutyOrder: ['司琴'] }));
    await assertFails(
      setDoc(doc(as(EDITOR_A), `churches/${A}/rosters/2030-01-05_youth`), {
        type: 'youth', dateKey: '2030-01-05', duties: [], events: [], dutyOrder: ['司琴'],
      }),
    );
    const event = doc(as(OFFICE_A), `churches/${A}/rosters/ev_x`);
    const base = { kind: 'event', eventId: 'x', title: '聚餐', dateKey: '2030-01-06', endDateKey: '2030-01-06', duties: [], events: [] };
    await assertSucceeds(setDoc(event, base));
    await assertFails(setDoc(event, { ...base, dutyOrder: ['司琴'] }));
  });

  it('改到別天：movedTo 只在沒有聚會的那天、movedFrom 在改過去的那天，都是別天的 dateKey', async () => {
    const from = doc(as(EDITOR_A), `churches/${A}/rosters/2030-01-06_sunday`);
    const to = doc(as(EDITOR_A), `churches/${A}/rosters/2030-01-05_sunday`);
    const off = { type: 'sunday', dateKey: '2030-01-06', duties: [], events: [], noService: true };
    const on = { type: 'sunday', dateKey: '2030-01-05', duties: [], events: [] };
    await assertSucceeds(setDoc(from, { ...off, movedTo: '2030-01-05' }));
    await assertSucceeds(setDoc(to, { ...on, movedFrom: '2030-01-06' }));
    await assertFails(setDoc(from, { ...off, noService: false, movedTo: '2030-01-05' }));
    await assertFails(setDoc(from, { ...off, movedTo: '2030-01-06' }));
    await assertFails(setDoc(from, { ...off, movedTo: 'soon' }));
    await assertFails(setDoc(to, { ...on, movedFrom: '2030-01-05' }));
    await assertFails(setDoc(to, { ...on, movedFrom: 20300106 }));
    // A day moved to is not also a day with no meeting.
    await assertFails(setDoc(to, { ...on, movedFrom: '2030-01-06', noService: true }));
    await assertFails(setDoc(to, { ...on, movedFrom: '2030-01-06', noService: true, movedTo: '2030-01-07' }));
    await assertFails(
      setDoc(doc(as(MEMBER_A), `churches/${A}/rosters/2030-01-06_sunday`), { ...off, movedTo: '2030-01-05' }),
    );
  });

  it('舊版 App 寫的 undecided（先空著）照收：排得到那天的人寫，同工不能', async () => {
    const day = {
      type: 'sunday', dateKey: '2030-01-06', events: [],
      duties: [{ role: '司琴', people: [], uids: {}, undecided: true }],
    };
    await assertSucceeds(setDoc(doc(as(EDITOR_A), `churches/${A}/rosters/2030-01-06_sunday`), day));
    await assertFails(setDoc(doc(as(MEMBER_A), `churches/${A}/rosters/2030-01-06_sunday`), day));
  });

  it('聚會負責人可以刪自己負責的，不能刪別的', async () => {
    await seed(`churches/${A}/rosters/del-sunday`, { type: 'sunday' });
    await seed(`churches/${A}/rosters/del-youth`, { type: 'youth' });
    await assertSucceeds(deleteDoc(doc(as(EDITOR_A), `churches/${A}/rosters/del-sunday`)));
    await assertFails(deleteDoc(doc(as(EDITOR_A), `churches/${A}/rosters/del-youth`)));
  });

  it('刪除的聚會（還在 ids）留下的服事表，管理員刪得掉，同工不能（#121）', async () => {
    await seed(`churches/${A}/settings/services`, { services: [{ id: 'sunday', name: 'sunday' }], ids: ['sunday', 'youth'] });
    try {
      await seed(`churches/${A}/rosters/2030-01-05_youth`, { type: 'youth', dateKey: '2030-01-05', duties: [] });
      await assertFails(deleteDoc(doc(as(MEMBER_A), `churches/${A}/rosters/2030-01-05_youth`)));
      await assertSucceeds(deleteDoc(doc(as(ADMIN_A), `churches/${A}/rosters/2030-01-05_youth`)));
    } finally {
      await seed(`churches/${A}/settings/services`, services(['sunday', 'youth']));
    }
  });
});

// 誰能安排服事表：和 App、functions 共用 testdata/church_rules.json 的 rosterEditing。
describe('rosterEditing (testdata/church_rules.json)', () => {
  const rows = JSON.parse(readFileSync(new URL('../testdata/church_rules.json', import.meta.url), 'utf8')).rosterEditing;
  rows.forEach((r, i) => {
    it(r.why, async () => {
      const uid = `table-${i}`;
      await seed(`churches/${A}/members/${uid}`, memberDoc(uid, r.role, r.groups, r.zoneTypes, {
        types: r.leadTypes, ministries: r.leadMinistries, smallGroups: r.leadSmallGroups, duties: r.leadDuties,
      }));
      const write = r.roster === 'event'
        ? setDoc(doc(as(uid), `churches/${A}/rosters/ev_t${i}`), {
          kind: 'event', eventId: `t${i}`, title: '聖誕晚會', dateKey: '2030-12-24', endDateKey: '2030-12-24', duties: [], events: [],
          ...(r.eventGroup ? { group: r.eventGroup } : {}),
          ...(r.eventGroups ? { group: r.eventGroups[0], groups: r.eventGroups } : {}),
        })
        : setDoc(doc(as(uid), `churches/${A}/rosters/table-${i}`), { type: r.roster });
      await (r.may ? assertSucceeds(write) : assertFails(write));
    });
  });
});

// App 能怎麼寫活動的服事表：和 App 共用 testdata/event_rosters.json 的 appWrites。
describe('appWrites (testdata/event_rosters.json)', () => {
  const rows = JSON.parse(readFileSync(new URL('../testdata/event_rosters.json', import.meta.url), 'utf8')).appWrites;
  rows.forEach((r, i) => {
    it(r.why, async () => {
      const id = `aw${i}`;
      const at = (d) => ({
        ...d,
        ...(d.kind === 'event' ? { eventId: id } : {}),
        ...(d.cancelledAt ? { cancelledAt: new Date() } : {}),
      });
      if (r.saved) await seed(`churches/${A}/rosters/ev_${id}`, at(r.saved));
      const write = setDoc(doc(as(OFFICE_A), `churches/${A}/rosters/ev_${id}`), at(r.next));
      await (r.may ? assertSucceeds(write) : assertFails(write));
    });
  });
});

// 誰能讀同工名單：和 App 共用 testdata/church_rules.json 的 memberListReading。
describe('memberListReading (testdata/church_rules.json)', () => {
  const rows = JSON.parse(readFileSync(new URL('../testdata/church_rules.json', import.meta.url), 'utf8')).memberListReading;
  rows.forEach((r, i) => {
    it(r.why, async () => {
      const uid = `reader-${i}`;
      const m = r.member;
      await seed(`churches/${A}/members/${uid}`, memberDoc(uid, m.role ?? 'staff', m.groups, undefined, {
        types: m.leadTypes, ministries: m.leadMinistries, smallGroups: m.leadSmallGroups, duties: m.leadDuties,
      }));
      const read = getDocs(collection(as(uid), `churches/${A}/members`));
      await (r.reads ? assertSucceeds(read) : assertFails(read));
    });
  });
});

// 不能服事的日子 (#91)：誰讀得到，和 App 共用 testdata/church_rules.json 的 unavailableReading。
describe('unavailableReading (testdata/church_rules.json)', () => {
  const rows = JSON.parse(readFileSync(new URL('../testdata/church_rules.json', import.meta.url), 'utf8')).unavailableReading;
  rows.forEach((r, i) => {
    it(r.why, async () => {
      const uid = `away-reader-${i}`;
      const m = r.member;
      await seed(`churches/${A}/members/${uid}`, memberDoc(uid, m.role ?? 'staff', m.groups, undefined, {
        types: m.leadTypes, ministries: m.leadMinistries, smallGroups: m.leadSmallGroups, duties: m.leadDuties,
      }));
      await seed(`churches/${A}/unavailable/${MEMBER_A}`, { spans: [{ from: '2030-12-20', to: '2030-12-27', note: '' }] });
      const read = getDocs(collection(as(uid), `churches/${A}/unavailable`));
      await (r.reads ? assertSucceeds(read) : assertFails(read));
    });
  });
});

describe('不能服事的日子 (unavailable)', () => {
  const mine = (uid, church = A) => doc(as(uid), `churches/${church}/unavailable/${uid}`);
  const span = { from: '2030-12-20', to: '2030-12-27', note: '出國' };

  it('本人讀得到自己的；寫入只經過後端（saveUnavailableDays）', async () => {
    await seed(`churches/${A}/unavailable/${MEMBER_A}`, { spans: [span] });
    await assertSucceeds(getDoc(mine(MEMBER_A)));
    await assertFails(getDocs(collection(as(MEMBER_A), `churches/${A}/unavailable`)));
    await assertFails(setDoc(mine(MEMBER_A), { spans: [span] }));
    await assertFails(deleteDoc(mine(MEMBER_A)));
    await assertFails(setDoc(doc(as(ADMIN_A), `churches/${A}/unavailable/${MEMBER_A}`), { spans: [span] }));
  });

  it('送出到哪個月（sentThrough）、什麼時候送出（sentAt）只有後端寫（sendUnavailableDays）', async () => {
    await seed(`churches/${A}/unavailable/${MEMBER_A}`, { spans: [span], sentThrough: '2030-12' });
    await assertFails(updateDoc(mine(MEMBER_A), { sentThrough: '2031-03' }));
    await assertFails(setDoc(mine(MEMBER_A), { sentThrough: '2031-03' }, { merge: true }));
    await assertFails(updateDoc(mine(MEMBER_A), { sentAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(as(ADMIN_A), `churches/${A}/unavailable/${MEMBER_A}`), { sentThrough: '2031-03' }));
    await assertSucceeds(getDoc(doc(as(ADMIN_A), `churches/${A}/unavailable/${MEMBER_A}`)));
  });

  it('不是這間教會的、停用教會的都讀不到；舊的 unavailableAsks 誰都讀寫不到', async () => {
    await seed(`churches/${SUSPENDED}/unavailable/${MEMBER_S}`, { spans: [span] });
    await assertFails(getDoc(mine(MEMBER_S, SUSPENDED)));
    await assertFails(getDocs(collection(as(ADMIN_B), `churches/${A}/unavailable`)));
    await assertFails(setDoc(doc(as(ADMIN_A), `churches/${A}/unavailableAsks/sunday`), { by: ADMIN_A }));
    await seed(`churches/${A}/unavailableAsks/sunday`, { by: ADMIN_A });
    await assertFails(getDoc(doc(as(ADMIN_A), `churches/${A}/unavailableAsks/sunday`)));
  });
});

describe('備註 (rosterNotes)', () => {
  it('教會的人讀得到，別的教會讀不到；只有後端寫（saveRosterNote）', async () => {
    await seed(`churches/${A}/rosterNotes/2030-12-22_sunday`, { text: '歌單', files: [], dateKey: '2030-12-22' });
    const note = (uid, church = A) => doc(as(uid), `churches/${church}/rosterNotes/2030-12-22_sunday`);
    await assertSucceeds(getDoc(note(MEMBER_A)));
    await assertSucceeds(getDocs(collection(as(MEMBER_A), `churches/${A}/rosterNotes`)));
    await assertFails(getDoc(doc(as(ADMIN_B), `churches/${A}/rosterNotes/2030-12-22_sunday`)));
    await assertFails(setDoc(note(ADMIN_A), { text: 'x', files: [], dateKey: '2030-12-22' }));
    await assertFails(deleteDoc(note(ADMIN_A)));
  });
});

describe('找人代／交換 (swapRequests)', () => {
  it('問的人、被問的人讀得到，其他人讀不到；只有後端寫', async () => {
    await seed(`churches/${A}/swapRequests/c1`, { kind: 'cover', from: MEMBER_A, asked: [EDITOR_A], status: 'open' });
    await seed(`churches/${A}/swapRequests/s1`, { kind: 'swap', from: MEMBER_A, to: OFFICE_A, status: 'open' });
    const read = (uid, id) => getDoc(doc(as(uid), `churches/${A}/swapRequests/${id}`));
    await assertSucceeds(read(MEMBER_A, 'c1'));
    await assertSucceeds(read(EDITOR_A, 'c1'));
    await assertFails(read(OFFICE_A, 'c1'));
    await assertFails(read(ADMIN_A, 'c1'));
    await assertSucceeds(read(OFFICE_A, 's1'));
    await assertFails(read(EDITOR_A, 's1'));
    await assertSucceeds(getDocs(query(collection(as(MEMBER_A), `churches/${A}/swapRequests`), where('from', '==', MEMBER_A))));
    await assertFails(getDocs(collection(as(MEMBER_A), `churches/${A}/swapRequests`)));
    // What asks me, for the home page and the day's (#92).
    const swaps = (uid) => collection(as(uid), `churches/${A}/swapRequests`);
    await assertSucceeds(getDocs(query(swaps(EDITOR_A), where('status', '==', 'open'), where('asked', 'array-contains', EDITOR_A))));
    await assertSucceeds(getDocs(query(swaps(OFFICE_A), where('status', '==', 'open'), where('to', '==', OFFICE_A))));
    await assertFails(getDocs(query(swaps(OFFICE_A), where('status', '==', 'open'), where('asked', 'array-contains', EDITOR_A))));
    await assertFails(setDoc(doc(as(MEMBER_A), `churches/${A}/swapRequests/x`), { kind: 'cover', from: MEMBER_A, status: 'open' }));
    await assertFails(updateDoc(doc(as(EDITOR_A), `churches/${A}/swapRequests/c1`), { status: 'taken' }));
  });
});

describe('還沒有人接手 (openCovers)', () => {
  it('只有自己的那一份讀得到，沒有人能寫，離開教會就讀不到', async () => {
    await seed(`churches/${A}/openCovers/r1_${EDITOR_A}`, { uid: EDITOR_A, requestId: 'r1' });
    await seed(`churches/${A}/openCovers/r1_${OFFICE_A}`, { uid: OFFICE_A, requestId: 'r1' });
    const rows = (uid) => collection(as(uid), `churches/${A}/openCovers`);
    const row = (uid, id) => doc(as(uid), `churches/${A}/openCovers/${id}`);
    await assertSucceeds(getDocs(query(rows(EDITOR_A), where('uid', '==', EDITOR_A))));
    await assertSucceeds(getDoc(row(EDITOR_A, `r1_${EDITOR_A}`)));
    await assertFails(getDoc(row(EDITOR_A, `r1_${OFFICE_A}`)));
    await assertFails(getDoc(row(ADMIN_A, `r1_${OFFICE_A}`)));
    await assertFails(getDocs(rows(ADMIN_A)));
    await assertFails(getDocs(query(rows(EDITOR_A), where('uid', '==', OFFICE_A))));
    await assertFails(getDocs(query(rows(EDITOR_A), where('requestId', '==', 'r1'))));
    await assertFails(setDoc(row(EDITOR_A, 'x'), { uid: EDITOR_A }));
    await assertFails(updateDoc(row(EDITOR_A, `r1_${EDITOR_A}`), { duty: '鼓' }));
    await assertFails(deleteDoc(row(ADMIN_A, `r1_${EDITOR_A}`)));
    // Another church's, or one of theirs left behind after leaving.
    await seed(`churches/${A}/openCovers/r1_outsider`, { uid: 'outsider', requestId: 'r1' });
    await assertFails(getDoc(row('outsider', 'r1_outsider')));
    await assertFails(getDocs(query(rows('outsider'), where('uid', '==', 'outsider'))));
  });
});

describe('家人 (households)', () => {
  it('家裡的人、被邀請的人和管理員讀得到，其他人讀不到；只有後端寫', async () => {
    await seed(`churches/${A}/households/h1`, { people: [MEMBER_A, 'kid'], noAccount: ['kid'], invited: [EDITOR_A] });
    const read = (uid) => getDoc(doc(as(uid), `churches/${A}/households/h1`));
    await assertSucceeds(read(MEMBER_A));
    await assertSucceeds(read(EDITOR_A));
    await assertFails(read(OFFICE_A));
    await assertSucceeds(read(ADMIN_A));
    const families = (uid) => collection(as(uid), `churches/${A}/households`);
    await assertSucceeds(getDocs(query(families(MEMBER_A), where('people', 'array-contains', MEMBER_A))));
    await assertSucceeds(getDocs(query(families(EDITOR_A), where('invited', 'array-contains', EDITOR_A))));
    await assertFails(getDocs(families(MEMBER_A)));
    await assertFails(getDocs(query(families(OFFICE_A), where('people', 'array-contains', MEMBER_A))));
    await assertSucceeds(getDocs(query(families(ADMIN_A), where('people', 'array-contains', MEMBER_A))));
    await assertFails(setDoc(doc(as(MEMBER_A), `churches/${A}/households/h2`), { people: [MEMBER_A] }));
    await assertFails(updateDoc(doc(as(MEMBER_A), `churches/${A}/households/h1`), { people: [MEMBER_A] }));
  });
});

// 人數統計 (#85)：和 App、functions 共用 testdata/church_rules.json 的 attendanceAccess。
describe('attendanceAccess (testdata/church_rules.json)', () => {
  const rows = JSON.parse(readFileSync(new URL('../testdata/church_rules.json', import.meta.url), 'utf8')).attendanceAccess;
  rows.forEach((r, i) => {
    it(r.why, async () => {
      const uid = `att-${i}`;
      const m = r.member;
      await seed(`churches/${A}/members/${uid}`, memberDoc(uid, m.role ?? 'staff', m.groups, undefined, {
        types: m.leadTypes, ministries: m.leadMinistries, smallGroups: m.leadSmallGroups, duties: m.leadDuties,
      }));
      const [kind, id] = r.group.split(':');
      if (kind === 'small') await seed(`churches/${A}/smallGroups/${id}`, { name: id, service: r.smallGroupService });
      if (kind === 'gathering') await seed(`churches/${A}/gatherings/${id}`, { name: id, weekday: 7, every: 1 });
      await seed(`churches/${A}/attendance/${r.group}`, { fillers: r.filler ? [uid] : [] });
      const day = doc(as(uid), `churches/${A}/attendance/${r.group}/days/2030-10-0${(i % 9) + 1}`);
      const write = setDoc(day, { count: 30, note: '', by: uid });
      await (r.writes ? assertSucceeds(write) : assertFails(write));
      await seed(`churches/${A}/attendance/${r.group}/days/2030-11-01`, { count: 1, by: 'x' });
      const read = getDocs(collection(as(uid), `churches/${A}/attendance/${r.group}/days`));
      await (r.reads ? assertSucceeds(read) : assertFails(read));
      const read2 = getDoc(doc(as(uid), `churches/${A}/attendance/${r.group}`));
      // A service's doc is read by every member (not a refused listener); the rest follow the row.
      await ((r.reads || kind === 'service') ? assertSucceeds(read2) : assertFails(read2));
      // When it meets and who else fills them in: not one asked to.
      const manage = setDoc(doc(as(uid), `churches/${A}/attendance/${r.group}`), { fillers: [uid, 'someone'] });
      await ((r.manages ?? r.writes) ? assertSucceeds(manage) : assertFails(manage));
    });
  });
});

// 奉獻統計 (#135)：誰看得到金額，和 App、functions 共用 testdata/church_rules.json 的 offeringAccess。
// 規則藏不了文件裡的欄位，所以填的人不讀金額（days），只讀有沒有填（filled，沒有金額）；
// 金額一律經後端 fillOffering 寫，客戶端誰都不能直接寫。
describe('offeringAccess (testdata/church_rules.json)', () => {
  const rows = JSON.parse(readFileSync(new URL('../testdata/church_rules.json', import.meta.url), 'utf8')).offeringAccess;
  rows.forEach((r, i) => {
    it(r.why, async () => {
      const uid = `off-${i}`;
      const m = r.member;
      await seed(`churches/${A}/members/${uid}`, memberDoc(uid, m.role ?? 'staff', m.groups, undefined, {
        types: m.leadTypes, ministries: m.leadMinistries, smallGroups: m.leadSmallGroups, duties: m.leadDuties,
      }));
      await seed(`churches/${A}/settings/offering`, {
        categories: [{ id: 'tithe', name: '什一', order: 0 }],
        currency: 'TWD',
        finance: r.finance ? [uid] : [],
        officeSees: r.officeSees === true,
      });
      await seed(`churches/${A}/offerings/service:sunday`, { fillers: r.filler ? [uid] : [] });
      await seed(`churches/${A}/offerings/service:sunday/days/2030-11-03`, { amounts: { tithe: 100 }, by: 'x' });
      await seed(`churches/${A}/offerings/service:sunday/filled/2030-11-03`, { by: 'x' });
      const read = (path) => getDoc(doc(as(uid), `churches/${A}/offerings/service:sunday${path}`));
      const list = (path) => getDocs(collection(as(uid), `churches/${A}/offerings/service:sunday/${path}`));
      // 金額：只有看得到的人。填的人讀不到任何一週，包括這週。
      await (r.sees ? assertSucceeds(read('/days/2030-11-03')) : assertFails(read('/days/2030-11-03')));
      await (r.sees ? assertSucceeds(list('days')) : assertFails(list('days')));
      // 有沒有填：填的人也讀得到，沒有金額。
      // （行政不看金額也能填，所以也知道哪天填了。）
      const knows = r.writes;
      await (knows ? assertSucceeds(read('/filled/2030-11-03')) : assertFails(read('/filled/2030-11-03')));
      await (knows ? assertSucceeds(list('filled')) : assertFails(list('filled')));
      // 誰來填（只有 uid，沒有金額）：同工都讀得到，被指定時監聽才不會被拒絕後再也收不到。
      await assertSucceeds(read(''));
      // 誰來填：看得到的人設。
      const set = setDoc(doc(as(uid), `churches/${A}/offerings/service:sunday`), { fillers: [uid, 'someone'] });
      await (r.sees ? assertSucceeds(set) : assertFails(set));
      // 這個聚會的奉獻統計開關（pauses，#282）：能設人數又看得到金額的人。
      const at = doc(as(uid), `churches/${A}/offerings/service:sunday`);
      const off = setDoc(at, { pauses: [{ from: '2030-11-03', until: '9999-12-31' }] }, { merge: true });
      await (r.switches ? assertSucceeds(off) : assertFails(off));
      // 客戶端不直接寫金額和有沒有填，連管理員也一樣。
      await assertFails(setDoc(doc(as(uid), `churches/${A}/offerings/service:sunday/days/2030-11-10`), { amounts: { tithe: 1 }, by: uid }));
      await assertFails(setDoc(doc(as(uid), `churches/${A}/offerings/service:sunday/filled/2030-11-10`), { by: uid }));
      await assertFails(deleteDoc(doc(as(uid), `churches/${A}/offerings/service:sunday/days/2030-11-03`)));
    });
  });

  it('別間教會的管理員、沒加入教會的人、沒登入的人讀不到，也寫不了', async () => {
    await seed(`churches/${A}/offerings/service:sunday`, { fillers: [] });
    await seed(`churches/${A}/offerings/service:sunday/days/2030-11-03`, { amounts: { tithe: 100 }, by: 'x' });
    for (const db of [as(ADMIN_B), as(STRANGER), asAnon()]) {
      await assertFails(getDoc(doc(db, `churches/${A}/offerings/service:sunday`)));
      await assertFails(getDoc(doc(db, `churches/${A}/offerings/service:sunday/days/2030-11-03`)));
      await assertFails(getDocs(collection(db, `churches/${A}/offerings/service:sunday/days`)));
      await assertFails(setDoc(doc(db, `churches/${A}/offerings/service:sunday`), { fillers: ['x'] }));
    }
  });

  it('設定（類型、幣別、財務、行政開關）只有管理員改，同工都讀得到', async () => {
    const cfg = { categories: [{ id: 'tithe', name: '什一', order: 0 }], currency: 'JPY', finance: [MEMBER_A], officeSees: true };
    await assertSucceeds(setDoc(doc(as(ADMIN_A), `churches/${A}/settings/offering`), cfg));
    await assertFails(setDoc(doc(as(OFFICE_A), `churches/${A}/settings/offering`), cfg));
    await assertFails(setDoc(doc(as(MEMBER_A), `churches/${A}/settings/offering`), cfg));
    await assertSucceeds(getDoc(doc(as(MEMBER_A), `churches/${A}/settings/offering`)));
    // 幣別只有清單裡那九種；類型最多 20 個；財務是 uid 清單。
    await assertFails(setDoc(doc(as(ADMIN_A), `churches/${A}/settings/offering`), { ...cfg, currency: 'XXX' }));
    await assertFails(setDoc(doc(as(ADMIN_A), `churches/${A}/settings/offering`), { ...cfg, officeSees: 'yes' }));
    await assertFails(setDoc(doc(as(ADMIN_A), `churches/${A}/settings/offering`), { ...cfg, finance: 'x' }));
    // 拿掉的類型留在裡面（規則算不出有幾個沒拿掉的），所以總數的上限比 20 寬：App 另外擋 20 個在用的。
    const kinds = (n) => Array.from({ length: n }, (_, i) => ({ id: `c${i}`, name: `c${i}`, order: i, removed: i >= 20 }));
    await assertSucceeds(setDoc(doc(as(ADMIN_A), `churches/${A}/settings/offering`), { ...cfg, categories: kinds(100) }));
    await assertFails(setDoc(doc(as(ADMIN_A), `churches/${A}/settings/offering`), { ...cfg, categories: kinds(101) }));
  });

  it('誰來填最多 20 個；一份要有 fillers 或 pauses', async () => {
    const at = doc(as(ADMIN_A), `churches/${A}/offerings/service:sunday`);
    await assertSucceeds(setDoc(at, { fillers: Array.from({ length: 20 }, (_, i) => `u${i}`) }));
    await assertFails(setDoc(at, { fillers: Array.from({ length: 21 }, (_, i) => `u${i}`) }));
    await assertFails(setDoc(at, { updatedAt: 1 }));
  });

  it('開關關過以後，看得到金額的人（財務）照舊版的寫法改負責回報，pauses 留著；改不到 pauses', async () => {
    await seed(`churches/${A}/settings/offering`, { categories: [], currency: 'TWD', finance: [MEMBER_A] });
    const pauses = [{ from: '2030-11-03', until: '9999-12-31' }];
    await seed(`churches/${A}/offerings/service:sunday`, { fillers: [], pauses });
    const at = doc(as(MEMBER_A), `churches/${A}/offerings/service:sunday`);
    await assertSucceeds(setDoc(at, { fillers: [MEMBER_A], updatedAt: serverTimestamp() }, { merge: true }));
    assert.deepEqual((await getDoc(at)).data().pauses, pauses);
    await assertFails(setDoc(at, { pauses: [] }, { merge: true }));
    await assertFails(setDoc(at, { fillers: [], pauses: [] }, { merge: true }));
    // 整份覆寫會把 pauses 拿掉，也是改開關。
    await assertFails(setDoc(at, { fillers: [] }));
  });

  it('pauses 是清單，最多 50 段；還沒指定負責回報也能先按開關', async () => {
    const at = doc(as(ADMIN_A), `churches/${A}/offerings/service:sunday`);
    const spans = (n) => Array.from({ length: n }, () => ({ from: '2030-11-03', until: '2030-11-10' }));
    await assertSucceeds(setDoc(at, { pauses: spans(50) }, { merge: true }));
    await assertFails(setDoc(at, { pauses: spans(51) }, { merge: true }));
    await assertFails(setDoc(at, { pauses: 'off' }, { merge: true }));
  });

  it('「提醒」按過的紀錄（offeringAsks）只給後端，管理員也讀寫不到', async () => {
    await seed(`churches/${A}/offeringAsks/service:sunday`, { on: '2030-11-05', by: ADMIN_A });
    const at = doc(as(ADMIN_A), `churches/${A}/offeringAsks/service:sunday`);
    await assertFails(getDoc(at));
    await assertFails(setDoc(at, { on: '2030-11-06' }));
    await assertFails(deleteDoc(at));
  });

  it('奉獻統計的開關在教會文件的 offeringSince，只有管理員改，格式是日期', async () => {
    await assertSucceeds(updateDoc(doc(as(ADMIN_A), `churches/${A}`), { offeringSince: '2030-11-03' }));
    await assertFails(updateDoc(doc(as(ADMIN_A), `churches/${A}`), { offeringSince: 'today' }));
    await assertFails(updateDoc(doc(as(OFFICE_A), `churches/${A}`), { offeringSince: '2030-11-03' }));
    await assertFails(updateDoc(doc(as(MEMBER_A), `churches/${A}`), { offeringSince: '2030-11-03' }));
  });
});

// 其他聚會的聚會時間：和 App、functions 共用 testdata/church_rules.json 的 meetingTime（gathering 欄）。
describe('meetingTime (testdata/church_rules.json)', () => {
  const rows = JSON.parse(readFileSync(new URL('../testdata/church_rules.json', import.meta.url), 'utf8')).meetingTime;
  rows.forEach((r, i) => {
    it(r.why, async () => {
      // As the app sets one: on a gathering made with its name alone, or one
      // from before, kept as it was. One `restored` is made again, by 復原.
      if (!r.restored) await seed(`churches/${A}/gatherings/mt-${i}`, { name: 'g', ...r.before });
      const write = setDoc(doc(as(ADMIN_A), `churches/${A}/gatherings/mt-${i}`), { name: 'g', ...r.time });
      await (r.gathering ? assertSucceeds(write) : assertFails(write));
    });
  });

  it('a gathering kept off its weekday from before: renamed and placed in the order, saved', async () => {
    const old = { name: 'g', weekday: 1, every: 2, startsOn: '2026-12-08' };
    await seed(`churches/${A}/gatherings/mt-old`, old);
    const g = doc(as(ADMIN_A), `churches/${A}/gatherings/mt-old`);
    await assertSucceeds(updateDoc(g, { name: 'renamed' }));
    await assertSucceeds(updateDoc(g, { order: 3 }));
    // Its weekday changed and its day not: still off it.
    await assertFails(updateDoc(g, { weekday: 3 }));
    await assertFails(updateDoc(g, { weekday: 3, startsOn: '2026-12-08' }));
    // 2026-12-08 is a Tuesday: its weekday put there.
    await assertSucceeds(updateDoc(g, { weekday: 2 }));
  });

  it('a gathering kept off its weekday from before: deleted, then 復原 makes it again as it was', async () => {
    const old = { name: 'g', weekday: 1, every: 2, startsOn: '2026-12-08' };
    await seed(`churches/${A}/gatherings/mt-undo`, old);
    const g = doc(as(ADMIN_A), `churches/${A}/gatherings/mt-undo`);
    await assertSucceeds(deleteDoc(g));
    await assertSucceeds(setDoc(g, old));
    // Back, its 聚會時間 changed again is checked again.
    await assertFails(updateDoc(g, { startsOn: '2026-12-15' }));
  });
});

// 事工的聚會時間（#74）放在 attendance/ministry:<id>，規則和其他聚會一樣（meetingTime 的 gathering 欄）；
// 事工沒有從前的資料，before、restored 的列不跑。
describe('meetingTime of a 事工 (testdata/church_rules.json)', () => {
  const rows = JSON.parse(readFileSync(new URL('../testdata/church_rules.json', import.meta.url), 'utf8')).meetingTime;
  rows.forEach((r, i) => {
    if (r.before || r.restored) return;
    it(r.why, async () => {
      const write = setDoc(doc(as(ADMIN_A), `churches/${A}/attendance/ministry:mt-${i}`), { fillers: [], ...r.time });
      await (r.gathering ? assertSucceeds(write) : assertFails(write));
    });
  });

  it("its 負責人 sets it, with who fills it in; nothing a service's or 其他聚會's has", async () => {
    await seed(`churches/${A}/members/media-lead`, memberDoc('media-lead', 'staff', undefined, undefined, { ministries: ['media'] }));
    const d = doc(as('media-lead'), `churches/${A}/attendance/ministry:media`);
    await assertSucceeds(setDoc(d, { fillers: ['someone'], weekday: 1, every: 2, startsOn: '2026-12-07' }));
    await assertSucceeds(updateDoc(d, { monthWeeks: [1, 3], every: 1 }));
    await assertFails(updateDoc(d, { everyWeek: true }));
    await assertFails(updateDoc(d, { fillerDuties: ['招待'] }));
    await assertFails(updateDoc(d, { name: 'x' }));
    // Not another 事工's.
    await assertFails(setDoc(doc(as('media-lead'), `churches/${A}/attendance/ministry:kids`), { weekday: 1 }));
  });

  it('a service, a 小組 or a 其他聚會 has no weekday there', async () => {
    for (const key of ['service:sunday', 'gathering:kids']) {
      await assertFails(setDoc(doc(as(ADMIN_A), `churches/${A}/attendance/${key}`), { fillers: [], weekday: 7 }));
    }
  });
});

// 誰讀得到一個聚會的人數，含服事項目（負責回報）：和 App、functions 共用 attendanceFillersOn 的 mayRead。
// 照服事項目填人數走 fillAttendanceByDuty（functions），fillsOn 不在這裡跑。
describe('attendanceFillersOn (testdata/church_rules.json)', () => {
  const rows = JSON.parse(readFileSync(new URL('../testdata/church_rules.json', import.meta.url), 'utf8')).attendanceFillersOn;
  rows.forEach((r, i) => {
    it(r.why, async () => {
      const uid = `afo-${i}`;
      const m = r.member;
      await seed(`churches/${A}/members/${uid}`, memberDoc(uid, m.role ?? 'staff', m.groups, undefined, {
        types: m.leadTypes, ministries: m.leadMinistries, smallGroups: m.leadSmallGroups, duties: m.leadDuties,
      }));
      const [kind, id] = r.group.split(':');
      if (kind === 'small') await seed(`churches/${A}/smallGroups/${id}`, { name: id, service: r.smallGroupService });
      if (kind === 'gathering') await seed(`churches/${A}/gatherings/${id}`, { name: id, weekday: 7, every: 1 });
      await seed(`churches/${A}/attendance/${r.group}`, { fillers: r.filler ? [uid] : [], fillerDuties: r.fillerDuties ?? [] });
      await seed(`churches/${A}/attendance/${r.group}/days/2030-11-01`, { count: 1, by: 'x' });
      const read = getDocs(collection(as(uid), `churches/${A}/attendance/${r.group}/days`));
      await (r.mayRead ? assertSucceeds(read) : assertFails(read));
    });
  });
});

// 一天的人數能不能存：和 App、functions 共用 testdata/attendance_day.json。
// 備註字數的列（rules: false）不在這裡跑：rules 數 UTF-16，放寬 4 倍，字數由 App 和 functions 管。
describe('attendance days (testdata/attendance_day.json)', () => {
  const rows = JSON.parse(readFileSync(new URL('../testdata/attendance_day.json', import.meta.url), 'utf8')).days;
  rows.forEach((r, i) => {
    if (r.rules === false) return;
    it(r.why, async () => {
      const note = typeof r.day.note === 'object' ? r.day.note.repeat.repeat(r.day.note.times) : r.day.note;
      const data = { ...r.day, ...(note === undefined ? {} : { note }), by: EDITOR_A };
      const day = doc(as(EDITOR_A), `churches/${A}/attendance/service:sunday/days/2031-01-${String(i + 1).padStart(2, '0')}`);
      await (r.valid ? assertSucceeds(setDoc(day, data)) : assertFails(setDoc(day, data)));
    });
  });
});

describe('人數統計 (attendance) 與小組 (smallGroups)', () => {
  const day = (uid, key, d) => doc(as(uid), `churches/${A}/attendance/${key}/days/${d}`);

  it('人數、這次沒聚會：寫的人記自己，日子是日期，沒有別的欄位；能刪（能存哪些值見上面的 testdata）', async () => {
    await assertSucceeds(setDoc(day(EDITOR_A, 'service:sunday', '2030-10-06'), { none: true, by: EDITOR_A }));
    await assertSucceeds(setDoc(day(EDITOR_A, 'service:sunday', '2030-10-13'), { count: 0, by: EDITOR_A }));
    await assertFails(setDoc(day(EDITOR_A, 'service:sunday', '2030-10-20'), { count: 3, by: ADMIN_A }));
    // 備註最多 500 字；rules 數 UTF-16，放寬 4 倍，字數由 App 和 functions 管。
    await assertSucceeds(setDoc(day(EDITOR_A, 'service:sunday', '2030-11-03'), { count: 3, note: 'x'.repeat(2000), by: EDITOR_A }));
    await assertFails(setDoc(day(EDITOR_A, 'service:sunday', 'tomorrow'), { count: 3, by: EDITOR_A }));
    await assertFails(setDoc(day(EDITOR_A, 'service:sunday', '2030-10-20'), { count: 3, by: EDITOR_A, extra: 1 }));
    await assertSucceeds(deleteDoc(day(EDITOR_A, 'service:sunday', '2030-10-06')));
  });

  it('暫停：一串期間，最多 50 段；負責人可以設，同工不行', async () => {
    const pause = (uid) => doc(as(uid), `churches/${A}/attendance/service:sunday`);
    await assertSucceeds(setDoc(pause(EDITOR_A), { pauses: [{ from: '2030-07-01', until: '2030-09-01' }] }));
    await assertFails(setDoc(pause(EDITOR_A), { pauses: 'summer' }));
    await assertFails(setDoc(pause(EDITOR_A), { pauses: Array(51).fill({ from: '2030-07-01', until: '2030-09-01' }) }));
    await assertFails(setDoc(pause(EDITOR_A), { pausedFrom: '2030-07-01' }));
    await assertFails(setDoc(pause(MEMBER_A), { pauses: [] }));
    await assertSucceeds(setDoc(pause(EDITOR_A), { pauses: [] }));
    await assertSucceeds(getDoc(pause(OFFICE_A)));
    await assertSucceeds(getDoc(pause(MEMBER_A))); // a service's doc: every member
    await assertFails(getDoc(doc(as(MEMBER_A), `churches/${A}/attendance/gathering:g1`)));
  });

  it('每週都填人數（#93）：一個是非值，和暫停同一批人設', async () => {
    const group = (uid) => doc(as(uid), `churches/${A}/attendance/service:sunday`);
    await assertSucceeds(setDoc(group(EDITOR_A), { pauses: [], everyWeek: true }));
    await assertSucceeds(setDoc(group(OFFICE_A), { pauses: [], everyWeek: false }));
    await assertFails(setDoc(group(EDITOR_A), { pauses: [], everyWeek: 'yes' }));
    await assertFails(setDoc(group(MEMBER_A), { pauses: [], everyWeek: true }));
  });

  it('負責回報：一串 uid，最多 20 個；被指定的人查得到自己要填哪些', async () => {
    const group = (uid) => doc(as(uid), `churches/${A}/attendance/service:sunday`);
    await assertSucceeds(setDoc(group(EDITOR_A), { fillers: [MEMBER_A] }));
    await assertFails(setDoc(group(EDITOR_A), { fillers: 'member-a' }));
    await assertFails(setDoc(group(EDITOR_A), { fillers: Array.from({ length: 21 }, (_, i) => `u${i}`) }));
    await assertSucceeds(getDocs(query(collection(as(MEMBER_A), `churches/${A}/attendance`), where('fillers', 'array-contains', MEMBER_A))));
    await assertFails(getDocs(collection(as(MEMBER_A), `churches/${A}/attendance`)));
  });

  it('負責回報取消的負責人（leadsOff）：一串 uid，最多 20 個，每一種聚會都能存', async () => {
    for (const [key, who] of [['service:sunday', EDITOR_A], ['ministry:media', OFFICE_A], ['small:g9', OFFICE_A], ['gathering:kids', OFFICE_A]]) {
      const d = doc(as(who), `churches/${A}/attendance/${key}`);
      await assertSucceeds(setDoc(d, { fillers: [], leadsOff: [MEMBER_A] }));
      await assertSucceeds(setDoc(d, { fillers: [MEMBER_A], leadsOff: [] }));
      await assertFails(setDoc(d, { fillers: [], leadsOff: 'member-a' }));
      await assertFails(setDoc(d, { fillers: [], leadsOff: Array.from({ length: 21 }, (_, i) => `u${i}`) }));
      await assertFails(setDoc(doc(as(MEMBER_A), `churches/${A}/attendance/${key}`), { fillers: [], leadsOff: [MEMBER_A] }));
    }
  });

  it('舊版 App 照舊寫 fillers（merge），文件上已有 leadsOff 也過，leadsOff 留著', async () => {
    for (const [key, who, old] of [
      ['service:sunday', EDITOR_A, { fillers: [MEMBER_A], fillerDuties: ['招待'] }],
      ['ministry:media', OFFICE_A, { fillers: [MEMBER_A] }],
      ['small:g9', OFFICE_A, { fillers: [MEMBER_A] }],
      ['gathering:kids', OFFICE_A, { fillers: [MEMBER_A] }],
    ]) {
      await seed(`churches/${A}/attendance/${key}`, { fillers: [], leadsOff: ['lead-x'] });
      const d = doc(as(who), `churches/${A}/attendance/${key}`);
      await assertSucceeds(setDoc(d, old, { merge: true }));
      await assertSucceeds(setDoc(d, { pauses: [] }, { merge: true }));
      const kept = await assertSucceeds(getDoc(d));
      assert.deepEqual(kept.data().leadsOff, ['lead-x'], key);
    }
  });

  it('負責回報指定服事項目（2026-12-06）：同工都讀得到，寫的人由後端認', async () => {
    const group = (uid) => doc(as(uid), `churches/${A}/attendance/service:sunday`);
    await seed(`churches/${A}/attendance/service:sunday`, { fillers: [] }); // earlier tests left some
    // Before the service names any duty, its days stay closed; its doc is read by every member
    // (a refused listener never listens again, so a member who may be on a duty would never hear).
    await assertSucceeds(getDoc(group(MEMBER_A)));
    await assertFails(getDocs(collection(as(MEMBER_A), `churches/${A}/attendance/service:sunday/days`)));
    await assertFails(setDoc(group(MEMBER_A), { fillerDuties: ['招待'] }));
    // The 負責人 names them; 20 at most; a list.
    await assertSucceeds(setDoc(group(EDITOR_A), { fillerDuties: ['招待', '音控'] }));
    await assertFails(setDoc(group(EDITOR_A), { fillerDuties: 'x' }));
    await assertFails(setDoc(group(EDITOR_A), { fillerDuties: Array.from({ length: 21 }, (_, i) => `r${i}`) }));
    // A 小組's and a 其他聚會's have none.
    await seed(`churches/${A}/smallGroups/g9`, { name: '喜樂', service: 'sunday' });
    await seed(`churches/${A}/attendance/small:g9`, { fillers: [] }); // earlier tests left some
    await assertFails(setDoc(doc(as(EDITOR_A), `churches/${A}/attendance/small:g9`), { fillerDuties: ['招待'] }));
    // Everyone in the church reads the days of a service that names duties, and nobody else.
    await assertSucceeds(getDoc(group(MEMBER_A)));
    await assertSucceeds(getDocs(collection(as(MEMBER_A), `churches/${A}/attendance/service:sunday/days`)));
    await assertFails(getDoc(group(STRANGER)));
    await assertFails(getDoc(doc(as(MEMBER_A), `churches/${A}/attendance/small:g9`)));
    // Writing is the backend's (fillAttendanceByDuty): on a duty is no right here.
    await assertFails(setDoc(day(MEMBER_A, 'service:sunday', '2030-10-06'), { count: 50, by: MEMBER_A }));
  });

  it('聚會時間：聚會的每週、隔週或每月第幾個', async () => {
    const group = (uid) => doc(as(uid), `churches/${A}/attendance/service:sunday`);
    await assertSucceeds(setDoc(group(EDITOR_A), { everyWeek: false, every: 2, startsOn: '2030-10-06' }));
    await assertSucceeds(setDoc(group(EDITOR_A), { everyWeek: false, monthWeeks: [1, 3], startsOn: '2030-10-06' }));
    await assertFails(setDoc(group(EDITOR_A), { every: 3 }));
    await assertFails(setDoc(group(EDITOR_A), { startsOn: 'soon' }));
    await assertFails(setDoc(group(EDITOR_A), { monthWeeks: [1, 2, 3, 4, 5] }));
    await assertFails(setDoc(group(EDITOR_A), { monthWeeks: '1,3' }));
    await assertFails(setDoc(group(EDITOR_A), { monthWeeks: [1, 1] }));
    // A 小組's is on the 小組.
    await seed(`churches/${A}/smallGroups/g9`, { name: '喜樂', service: 'sunday' });
    await assertFails(setDoc(doc(as(EDITOR_A), `churches/${A}/attendance/small:g9`), { every: 2 }));
    await assertSucceeds(setDoc(doc(as(EDITOR_A), `churches/${A}/attendance/small:g9`), { fillers: [MEMBER_A] }));
  });

  it('改到別天：小組、其他聚會、事工的 moves 是 map、最多 50 筆；主日崇拜的不放這裡', async () => {
    await seed(`churches/${A}/smallGroups/g9`, { name: '喜樂', service: 'sunday' });
    const small = doc(as(EDITOR_A), `churches/${A}/attendance/small:g9`);
    await assertSucceeds(setDoc(small, { moves: { '2030-10-11': '2030-10-12' } }));
    await assertFails(setDoc(small, { moves: ['2030-10-11'] }));
    const many = Object.fromEntries(Array.from({ length: 51 }, (_, i) => [`k${i}`, 'x']));
    await assertFails(setDoc(small, { moves: many }));
    await assertSucceeds(
      setDoc(doc(as(ADMIN_A), `churches/${A}/attendance/ministry:worship`), { moves: { '2030-10-11': '2030-10-12' } }),
    );
    await assertFails(
      setDoc(doc(as(EDITOR_A), `churches/${A}/attendance/service:sunday`), { moves: { '2030-10-11': '2030-10-12' } }),
    );
  });

  it('其他聚會：同工都讀得到，管理員和行政新增、改、刪', async () => {
    const g = (uid, id = 'kids') => doc(as(uid), `churches/${A}/gatherings/${id}`);
    const kids = { name: '兒童學習天地', weekday: 7, every: 1, startsOn: '2030-10-06' };
    await assertSucceeds(setDoc(g(ADMIN_A), kids));
    await assertSucceeds(setDoc(g(OFFICE_A, 'pray'), { name: '禱告會', weekday: 5, monthWeeks: [1, 3] }));
    await assertSucceeds(getDoc(g(MEMBER_A)));
    await assertFails(getDoc(g(ADMIN_B)));
    await assertFails(setDoc(g(EDITOR_A, 'x'), kids));
    await assertFails(setDoc(g(ADMIN_A, 'x'), { ...kids, name: '' }));
    await assertFails(setDoc(g(ADMIN_A, 'x'), { ...kids, weekday: 8 }));
    await assertFails(setDoc(g(ADMIN_A, 'x'), { ...kids, extra: 1 }));
    // Where it is in their order.
    await assertSucceeds(updateDoc(g(OFFICE_A), { order: 1 }));
    await assertFails(updateDoc(g(EDITOR_A), { order: 0 }));
    await assertFails(updateDoc(g(ADMIN_A), { order: -1 }));
    await assertFails(updateDoc(g(ADMIN_A), { order: 200 }));
    await assertFails(updateDoc(g(ADMIN_A), { order: '1' }));
    await assertFails(deleteDoc(g(EDITOR_A)));
    await assertSucceeds(deleteDoc(g(OFFICE_A)));
  });

  it('聯合小組（#93）：和別組一起只有後端寫', async () => {
    await assertFails(setDoc(day(EDITOR_A, 'service:sunday', '2030-10-27'), { with: 'small:g1', by: EDITOR_A }));
    await assertFails(setDoc(day(EDITOR_A, 'service:sunday', '2030-10-27'), { count: 3, together: ['small:g1'], by: EDITOR_A }));
  });

  it('小組誰都讀得到，只有後端寫；小組的編號清單也是', async () => {
    await seed(`churches/${A}/smallGroups/g1`, { name: '喜樂小組', service: 'sunday' });
    await assertSucceeds(getDoc(doc(as(MEMBER_A), `churches/${A}/smallGroups/g1`)));
    await assertFails(getDoc(doc(as(ADMIN_B), `churches/${A}/smallGroups/g1`)));
    await assertFails(setDoc(doc(as(ADMIN_A), `churches/${A}/smallGroups/g2`), { name: '平安小組', service: 'sunday' }));
    await assertFails(updateDoc(doc(as(EDITOR_A), `churches/${A}/smallGroups/g1`), { name: '改' }));
    await assertFails(setDoc(doc(as(ADMIN_A), `churches/${A}/settings/smallGroups`), { ids: ['g1', 'fake'] }));
  });

  it('同工的小組和小組長只能是教會有過的小組', async () => {
    await seed(`churches/${A}/settings/smallGroups`, { ids: ['g1'] });
    await seed(`churches/${A}/members/sg-m`, memberDoc('sg-m', 'staff'));
    const m = doc(as(ADMIN_A), `churches/${A}/members/sg-m`);
    await assertSucceeds(updateDoc(m, { smallGroups: ['g1'], leadSmallGroups: ['g1'], identities: [{ kind: 'lead', smallGroup: 'g1' }] }));
    await assertFails(updateDoc(m, { smallGroups: ['nope'] }));
    await assertFails(updateDoc(m, { leadSmallGroups: ['nope'] }));
    await assertFails(updateDoc(doc(as('sg-m'), `churches/${A}/members/sg-m`), { smallGroups: [] }));
  });

  it('小組長讀得到同工名單，能排自己小組活動的服事表', async () => {
    await seed(`churches/${A}/members/sg-lead`, memberDoc('sg-lead', 'staff', [], [], { smallGroups: ['g1'] }));
    await assertSucceeds(getDocs(collection(as('sg-lead'), `churches/${A}/members`)));
    const ev = { kind: 'event', eventId: 'sg1', title: '福音茶會', dateKey: '2030-12-24', endDateKey: '2030-12-24', duties: [], events: [] };
    await assertSucceeds(setDoc(doc(as('sg-lead'), `churches/${A}/rosters/ev_sg1`), { ...ev, group: 'small:g1' }));
    await assertFails(setDoc(doc(as('sg-lead'), `churches/${A}/rosters/ev_sg2`), { ...ev, eventId: 'sg2', group: 'small:g2' }));
  });

  it('管理員開關人數統計：開的那天，或拿掉；不能是別的', async () => {
    await assertSucceeds(updateDoc(doc(as(ADMIN_A), `churches/${A}`), { attendanceSince: '2030-10-01' }));
    await assertSucceeds(updateDoc(doc(as(ADMIN_A), `churches/${A}`), { attendanceSince: deleteField() }));
    await assertFails(updateDoc(doc(as(ADMIN_A), `churches/${A}`), { attendanceSince: true }));
    await assertFails(updateDoc(doc(as(EDITOR_A), `churches/${A}`), { attendanceSince: '2030-10-01' }));
  });

  it('同工可以關掉人數統計提醒', async () => {
    await assertSucceeds(updateDoc(doc(as(EDITOR_A), `churches/${A}/members/${EDITOR_A}`), { notificationPrefs: { muted: ['attendance'] } }));
  });
});

describe('活動的服事表 (rosters/ev_…)', () => {
  const ev = (eventId, extra = {}) => ({
    kind: 'event',
    eventId,
    title: '聖誕晚會',
    dateKey: '2030-12-24',
    endDateKey: '2030-12-24',
    duties: [],
    events: [],
    ...extra,
  });
  const path = (id) => `churches/${A}/rosters/ev_${id}`;

  it('管理員和行政都能寫；一般同工、聚會負責人（#84 之前）、只能編輯行事曆的人不行', async () => {
    await seed(`churches/${A}/members/cal-a`, memberDoc('cal-a', 'staff', ['calendar-editors']));
    await seed(`churches/${A}/members/youth-ed`, memberDoc('youth-ed', 'staff', ['roster-editors'], ['youth']));
    await assertSucceeds(setDoc(doc(as(ADMIN_A), path('e1')), ev('e1')));
    await assertSucceeds(setDoc(doc(as(OFFICE_A), path('e2')), ev('e2')));
    await assertSucceeds(setDoc(doc(as('youth-ed'), path('e3')), ev('e3')));
    await assertSucceeds(updateDoc(doc(as('youth-ed'), path('e2')), { duties: [{ role: '主持', people: [], uids: {} }] }));
    await assertSucceeds(deleteDoc(doc(as(OFFICE_A), path('e3'))));
    await assertFails(setDoc(doc(as(MEMBER_A), path('e4')), ev('e4')));
    await assertFails(setDoc(doc(as(EDITOR_A), path('e4')), ev('e4')));
    await assertFails(setDoc(doc(as('cal-a'), path('e4')), ev('e4')));
    await assertFails(deleteDoc(doc(as(MEMBER_A), path('e1'))));
    await assertSucceeds(getDoc(doc(as(MEMBER_A), path('e1'))));
  });

  it('ID 要是 ev_ 加活動 id，日期要對，名稱有上限', async () => {
    const db = as(ADMIN_A);
    await assertFails(setDoc(doc(db, path('x1')), ev('other')));
    await assertFails(setDoc(doc(db, path('x2')), ev('x2', { dateKey: '2030-13-01' })));
    await assertFails(setDoc(doc(db, path('x3')), ev('x3', { endDateKey: '2030-12-23' })));
    await assertFails(setDoc(doc(db, path('x4')), ev('x4', { title: 'x'.repeat(801) })));
    await assertSucceeds(setDoc(doc(db, path('x5')), ev('x5', { title: 'x'.repeat(800) })));
    await assertFails(setDoc(doc(db, path('x6')), ev('x6', { type: 'sunday' })));
    await assertFails(setDoc(doc(db, path('x7')), ev('x7', { cancelledAt: new Date() })), 'only the backend cancels');
    // Nor does an app writing over a cancelled one bring it back.
    await seed(path('x8'), ev('x8', { cancelledAt: new Date() }));
    await assertFails(setDoc(doc(db, path('x8')), ev('x8')));
    await assertSucceeds(deleteDoc(doc(db, path('x8'))));
  });

  it('一般服事表和活動的服事表不能互相改過去，繞過牧區', async () => {
    await seed(path('m1'), ev('m1'));
    await seed(`churches/${A}/rosters/2030-12-22_youth`, { type: 'youth', dateKey: '2030-12-22' });
    // 行政 may write events, but not turn one into a service's day.
    await assertFails(setDoc(doc(as(OFFICE_A), path('m1')), { type: 'youth', dateKey: '2030-12-24' }));
    await assertFails(setDoc(doc(as(ADMIN_A), path('m1')), { type: 'youth', dateKey: '2030-12-24' }));
    // Nor a youth day into an event, which they could then edit.
    await assertFails(setDoc(doc(as(OFFICE_A), `churches/${A}/rosters/2030-12-22_youth`), ev('m2')));
    await assertFails(setDoc(doc(as(ADMIN_A), `churches/${A}/rosters/2030-12-22_youth`), ev('m2')));
  });

  it('屬於好幾個團隊的活動（#87）：其中任一個的負責人都能排，兩個都不管就不行；只有舊的 group 欄位也照舊', async () => {
    await seed(`churches/${A}/members/w-lead`, memberDoc('w-lead', 'staff', [], [], { ministries: ['worship'] }));
    await seed(`churches/${A}/members/m-lead`, memberDoc('m-lead', 'staff', [], [], { ministries: ['media'] }));
    await seed(`churches/${A}/members/s-lead`, memberDoc('s-lead', 'staff', [], [], { types: ['sunday'] }));
    await seed(`churches/${A}/members/g-lead`, memberDoc('g-lead', 'staff', [], [], { smallGroups: ['joy'] }));
    await seed(`churches/${A}/members/x-lead`, memberDoc('x-lead', 'staff', [], [], { ministries: ['choir'] }));
    const groups = ['ministry:worship', 'ministry:media', 'service:sunday', 'small:joy'];
    const both = { group: 'ministry:worship', groups };
    for (const uid of ['w-lead', 'm-lead', 's-lead', 'g-lead']) {
      await assertSucceeds(setDoc(doc(as(uid), path(`${uid}-1`)), ev(`${uid}-1`, both)), `${uid} 排`);
    }
    await assertFails(setDoc(doc(as('x-lead'), path('x-1')), ev('x-1', both)), '不管任何一個');
    // 第二個團隊的負責人，舊 App 只寫第一個 group 時排不了；有 groups 才行。
    await assertFails(setDoc(doc(as('m-lead'), path('old-1')), ev('old-1', { group: 'ministry:worship' })));
    await assertSucceeds(setDoc(doc(as('w-lead'), path('old-2')), ev('old-2', { group: 'ministry:worship' })));
    // 已經有的服事表：任一個的負責人改服事項目，其他人不行；刪掉也是。
    await seed(path('joint'), ev('joint', both));
    const duty = { duties: [{ role: '主持', people: [], uids: {} }] };
    await assertSucceeds(updateDoc(doc(as('m-lead'), path('joint')), duty));
    await assertSucceeds(updateDoc(doc(as('g-lead'), path('joint')), duty));
    await assertFails(updateDoc(doc(as('x-lead'), path('joint')), duty));
    await assertFails(updateDoc(doc(as('m-lead'), path('joint')), { groups: ['ministry:media'] }), 'App 改不了團隊');
    await assertFails(deleteDoc(doc(as('x-lead'), path('joint'))));
    await assertSucceeds(deleteDoc(doc(as('m-lead'), path('joint'))));
    // 全教會的（沒有團隊）：負責人不能排；行政可以。
    await assertFails(setDoc(doc(as('w-lead'), path('church-1')), ev('church-1')));
    await assertSucceeds(setDoc(doc(as(OFFICE_A), path('church-1')), ev('church-1')));
    // 牧者排任何聚會的活動，但不是事工的。
    await seed(`churches/${A}/members/pastor-1`, memberDoc('pastor-1', 'staff', ['pastors']));
    await assertSucceeds(setDoc(doc(as('pastor-1'), path('p-1')), ev('p-1', { group: 'service:youth', groups: ['ministry:media', 'service:youth'] })));
    await assertFails(setDoc(doc(as('pastor-1'), path('p-2')), ev('p-2', { group: 'ministry:media', groups: ['ministry:media', 'small:joy'] })));
  });

  it('團隊清單最多十個，每個都要是團隊的 key', async () => {
    const db = as(OFFICE_A);
    const ten = Array.from({ length: 10 }, (_, i) => `ministry:m${i}`);
    await assertSucceeds(setDoc(doc(db, path('n-10')), ev('n-10', { group: ten[0], groups: ten })));
    await assertFails(setDoc(doc(db, path('n-11')), ev('n-11', { group: ten[0], groups: [...ten, 'ministry:m10'] })));
    await assertFails(setDoc(doc(db, path('n-bad')), ev('n-bad', { groups: ['ministry:worship', 'worship'] })));
    await assertFails(setDoc(doc(db, path('n-empty')), ev('n-empty', { groups: ['ministry:worship', ''] })));
    await assertFails(setDoc(doc(db, path('n-str')), ev('n-str', { groups: 'ministry:worship' })));
    await assertSucceeds(setDoc(doc(db, path('n-none')), ev('n-none', { groups: [] })));
  });

  it('名稱和日期跟著行事曆，App 改不了；一般服事表也佔不了 ev_ 的 ID', async () => {
    await seed(path('t1'), ev('t1', { movedBy: 'someone' }));
    const db = as(OFFICE_A);
    await assertFails(setDoc(doc(db, path('t1')), ev('t1', { title: '改名' })));
    await assertFails(setDoc(doc(db, path('t1')), ev('t1', { dateKey: '2030-12-23', endDateKey: '2030-12-23' })));
    await assertSucceeds(setDoc(doc(db, path('t1')), ev('t1', { duties: [{ role: '主持', people: [], uids: {} }] })));
    await assertFails(setDoc(doc(db, `churches/${A}/rosters/ev_t2`), { type: 'sunday', dateKey: '2030-12-24' }));
  });

  it('活動在哪本行事曆、哪一串：建立時可以寫，之後 App 改不了', async () => {
    const db = as(OFFICE_A);
    const where = { calendarId: 'cal-1', recurringEventId: 'pray', originalStart: '2030-12-24T11:00:00Z' };
    await assertSucceeds(setDoc(doc(db, path('w1')), ev('w1', where)));
    await assertSucceeds(setDoc(doc(db, path('w1')), ev('w1', { ...where, duties: [{ role: '領禱', people: [], uids: {} }] })));
    await assertFails(setDoc(doc(db, path('w1')), ev('w1', { ...where, calendarId: 'cal-2' })));
    await assertFails(setDoc(doc(db, path('w1')), ev('w1')), 'nor drop them');
  });

  it('App 只能寫自己的 via，不能借後端那種不通知人的（testdata/roster_changes.json）', async () => {
    await seed(path('v1'), ev('v1', { via: 'restore' }));
    const db = as(OFFICE_A);
    await assertFails(setDoc(doc(db, path('v2')), ev('v2', { via: 'relink' })));
    await assertSucceeds(setDoc(doc(db, path('v2')), ev('v2', { via: 'plan' })));
    await assertFails(updateDoc(doc(db, path('v2')), { via: 'restore' }));
    await assertFails(updateDoc(doc(db, path('v1')), { duties: [] }), 'nor keep the backend\'s');
    await assertSucceeds(updateDoc(doc(db, path('v1')), { via: 'app' }));
    await assertFails(setDoc(doc(db, `churches/${A}/rosters/v3`), { type: 'sunday', via: 'timeZone' }));
    await assertSucceeds(setDoc(doc(db, `churches/${A}/rosters/v3`), { type: 'sunday', via: 'import' }));
  });

  it('B 的管理員寫不了 A 的活動服事表', async () => {
    await seed(path('b1'), ev('b1'));
    await assertFails(setDoc(doc(as(ADMIN_B), path('b2')), ev('b2')));
    await assertFails(updateDoc(doc(as(ADMIN_B), path('b1')), { title: '改' }));
    await assertFails(getDoc(doc(as(ADMIN_B), path('b1'))));
  });
});

describe('同工排序 (staff_orders)', () => {
  it('跟服事表同樣的權限', async () => {
    await assertSucceeds(getDoc(doc(as(MEMBER_A), `churches/${A}/staff_orders/sunday`)));
    await assertSucceeds(
      setDoc(doc(as(EDITOR_A), `churches/${A}/staff_orders/sunday`), { order: ['x'] }),
    );
    await assertFails(
      setDoc(doc(as(EDITOR_A), `churches/${A}/staff_orders/youth`), { order: ['x'] }),
    );
    await assertFails(
      setDoc(doc(as(MEMBER_A), `churches/${A}/staff_orders/sunday`), { order: [] }),
    );
  });
});

describe('分享成圖片的上次那張 (shareSnapshots)', () => {
  const snap = (uid, over = {}) => ({
    type: 'sunday',
    month: '2026-12',
    duties: ['司會'],
    days: [{ date: '2026-12-06', duties: [{ role: '司會', people: [{ name: '甲', id: MEMBER_A }] }] }],
    sharedAt: serverTimestamp(),
    by: uid,
    ...over,
  });
  const at = (uid, id) => doc(as(uid), `churches/${A}/shareSnapshots/${id}`);

  it('能排這個聚會的人讀寫：管理員、行政、聚會負責人、它的服事項目負責人', async () => {
    const DUTY_LEAD = 'duty-lead-share';
    const OTHER_LEAD = 'other-duty-lead-share';
    await seed(`churches/${A}/members/${DUTY_LEAD}`, memberDoc(DUTY_LEAD, 'staff', [], [], { duties: ['youth/音控', 'sunday/攝影'] }));
    await seed(`churches/${A}/members/${OTHER_LEAD}`, memberDoc(OTHER_LEAD, 'staff', [], [], { duties: ['youth/sunday/x'] }));
    for (const uid of [ADMIN_A, OFFICE_A, EDITOR_A, DUTY_LEAD]) {
      await assertSucceeds(getDoc(at(uid, 'sunday_2026-11')), `${uid} 讀還沒有的`);
      await assertSucceeds(setDoc(at(uid, 'sunday_2026-12'), snap(uid)), `${uid} 寫`);
      await assertSucceeds(getDoc(at(uid, 'sunday_2026-12')), `${uid} 讀`);
    }
    await assertFails(getDoc(at(EDITOR_A, 'youth_2026-12')), '別的聚會的負責人');
    await assertFails(
      setDoc(at(EDITOR_A, 'youth_2026-12'), snap(EDITOR_A, { type: 'youth' })),
      '別的聚會的負責人',
    );
    await assertFails(getDoc(at(OTHER_LEAD, 'sunday_2026-12')), '別的聚會的服事項目');
    await assertFails(getDoc(at(MEMBER_A, 'sunday_2026-12')), '同工');
    await assertFails(setDoc(at(MEMBER_A, 'sunday_2026-12'), snap(MEMBER_A)), '同工');
    await assertFails(getDoc(doc(as(ADMIN_B), `churches/${A}/shareSnapshots/sunday_2026-12`)), '別的教會');
    await assertFails(deleteDoc(at(ADMIN_A, 'sunday_2026-12')), '不刪');
  });

  it('只分享幾天時，其他日子帶著各自的分享時間 (#320)', async () => {
    const days = [{ ...snap(EDITOR_A).days[0], at: '2026-11-28T03:00:00.000Z' }, { date: '2026-12-13', duties: [] }];
    await assertSucceeds(setDoc(at(EDITOR_A, 'sunday_2026-12'), snap(EDITOR_A, { days })));
  });

  it('形狀：id 是聚會加月份，分享的人是自己，時間是現在', async () => {
    await assertFails(setDoc(at(ADMIN_A, 'sunday_2026-12'), snap(MEMBER_A)), '替別人');
    await assertFails(setDoc(at(ADMIN_A, 'sunday_2026-12'), snap(ADMIN_A, { sharedAt: Timestamp.fromMillis(0) })));
    await assertFails(setDoc(at(ADMIN_A, 'sunday_2026-11'), snap(ADMIN_A)), '月份對不上');
    await assertFails(setDoc(at(ADMIN_A, 'youth_2026-12'), snap(ADMIN_A)), '聚會對不上');
    await assertFails(setDoc(at(ADMIN_A, 'nope_2026-12'), snap(ADMIN_A, { type: 'nope' })), '沒有的聚會');
    await assertFails(setDoc(at(ADMIN_A, 'sunday_2026-13'), snap(ADMIN_A, { month: '2026-13' })));
    await assertFails(setDoc(at(ADMIN_A, 'sunday_2026-12'), snap(ADMIN_A, { extra: 1 })));
    await assertFails(setDoc(at(ADMIN_A, 'sunday_2026-12'), snap(ADMIN_A, { days: 'x' })));
  });
});

describe('設定 (settings)', () => {
  it('同工讀得到，只有管理員寫得了', async () => {
    await assertSucceeds(getDoc(doc(as(MEMBER_A), `churches/${A}/settings/roster_templates`)));
    await assertFails(setDoc(doc(as(EDITOR_A), `churches/${A}/settings/roster_templates`), {}));
    await assertSucceeds(
      setDoc(doc(as(ADMIN_A), `churches/${A}/settings/roster_templates`), { sunday: ['領會', '司琴'] }),
    );
  });

  it('services 的 ids 只能增加，不能刪除整份', async () => {
    const ref = doc(as(ADMIN_A), `churches/${A}/settings/services`);
    await assertFails(setDoc(ref, services(['sunday'])));
    await assertSucceeds(setDoc(ref, services(['sunday', 'youth', 'prayer'])));
    await assertFails(deleteDoc(ref));
  });

  it('聚會負責人改自己聚會的服事項目要經 editService，不能直接寫 settings/services（2026-12-02）', async () => {
    // 規則逐筆擋不住「只改自己那個聚會的 duties」，所以直接寫一律只有管理員；後端驗權（serviceDutyEditing）。
    const all = services(['sunday', 'youth']);
    for (const uid of [EDITOR_A, OFFICE_A, MEMBER_A]) {
      await assertFails(setDoc(doc(as(uid), `churches/${A}/settings/services`), all));
      await assertFails(updateDoc(doc(as(uid), `churches/${A}/settings/services`), { services: all.services }));
    }
    // 也不能自己給自己服事項目的負責人（身分只有管理員給）。
    await assertFails(
      updateDoc(doc(as(EDITOR_A), `churches/${A}/members/${EDITOR_A}`), {
        identities: [{ kind: 'lead', service: 'sunday' }, { kind: 'dutyLead', service: 'sunday', duty: '司琴' }],
        leadDuties: ['sunday/司琴'],
      }),
    );
    await assertFails(
      updateDoc(doc(as(EDITOR_A), `churches/${A}/members/${MEMBER_A}`), {
        identities: [{ kind: 'dutyLead', service: 'sunday', duty: '司琴' }],
        leadDuties: ['sunday/司琴'],
      }),
    );
  });

  it('聚會可以刪到一個都不剩，ids 留著', async () => {
    const ref = doc(as(ADMIN_A), `churches/${A}/settings/services`);
    await assertSucceeds(setDoc(ref, { services: [], ids: ['sunday', 'youth', 'prayer'] }));
    await assertFails(setDoc(ref, { services: [], ids: ['sunday'] }));
  });

  it('有聚會好幾天（severalDays）之後，沒寫 severalDays 的舊版 App 不能整份覆蓋掉', async () => {
    const ref = doc(as(ADMIN_A), `churches/${A}/settings/services`);
    const all = services(['sunday', 'youth', 'prayer']);
    await assertSucceeds(setDoc(ref, { ...all, severalDays: true }));
    await assertFails(setDoc(ref, all));
    await assertSucceeds(setDoc(ref, { ...all, severalDays: false }));
    await assertSucceeds(setDoc(ref, all));
  });

  it('有隔週或每月的聚會（repeats）之後，沒寫 repeats 的舊版 App 不能整份覆蓋掉', async () => {
    const ref = doc(as(ADMIN_A), `churches/${A}/settings/services`);
    const all = services(['sunday', 'youth', 'prayer']);
    await assertSucceeds(setDoc(ref, { ...all, severalDays: false, repeats: true }));
    await assertFails(setDoc(ref, { ...all, severalDays: false }));
    await assertSucceeds(setDoc(ref, { ...all, severalDays: false, repeats: false }));
    await assertSucceeds(setDoc(ref, { ...all, severalDays: false }));
  });

  it('services 不能夾帶其他欄位', async () => {
    await assertFails(
      setDoc(doc(as(ADMIN_A), `churches/${A}/settings/services`), {
        ...services(['sunday', 'youth', 'prayer']),
        extra: true,
      }),
    );
  });
});

describe('事工 (settings/ministries)', () => {
  const worship = { id: 'worship', name: '敬拜團', duties: [{ service: 'sunday', duty: '司琴' }] };
  const path = `churches/${A}/settings/ministries`;

  it('只有管理員能寫，同工讀得到', async () => {
    await assertSucceeds(setDoc(doc(as(ADMIN_A), path), { ministries: [worship], ids: ['worship'] }));
    await assertSucceeds(getDoc(doc(as(MEMBER_A), path)));
    await assertFails(setDoc(doc(as(EDITOR_A), path), { ministries: [], ids: ['worship'] }));
    await assertFails(setDoc(doc(as(OFFICE_A), path), { ministries: [], ids: ['worship'] }));
  });

  it('ids 只能增加：刪掉的事工 id 不會再被用', async () => {
    await seed(path, { ministries: [worship], ids: ['worship'] });
    await assertSucceeds(setDoc(doc(as(ADMIN_A), path), { ministries: [], ids: ['worship'] }));
    await assertFails(setDoc(doc(as(ADMIN_A), path), { ministries: [], ids: [] }));
    await assertFails(setDoc(doc(as(ADMIN_A), path), { ministries: [worship], ids: ['worship'], extra: 1 }));
    await assertFails(deleteDoc(doc(as(ADMIN_A), path)));
  });
});

describe('教會連結 (settings/link)', () => {
  const link = { title: '主日奉獻', body: '線上奉獻', url: 'https://grace.example/give' };

  it('只有管理員能寫，同工讀得到，其他教會讀寫不了', async () => {
    const path = `churches/${A}/settings/link`;
    await assertSucceeds(setDoc(doc(as(ADMIN_A), path), link));
    await assertSucceeds(getDoc(doc(as(MEMBER_A), path)));
    await assertFails(setDoc(doc(as(MEMBER_A), path), link));
    await assertFails(setDoc(doc(as(EDITOR_A), path), link));
    await assertFails(getDoc(doc(as(ADMIN_B), path)));
    await assertFails(setDoc(doc(as(ADMIN_B), path), link));
    await assertSucceeds(deleteDoc(doc(as(ADMIN_A), path)));
  });

  // 標題 30 字、敘述 120 字由 App 把關；規則只擋超過上限 × 4 個 UTF-16 單位。
  it('標題必填、最多 120 個 UTF-16 單位，敘述最多 480，連結限 https', async () => {
    const ref = doc(as(ADMIN_A), `churches/${A}/settings/link`);
    await assertFails(setDoc(ref, { ...link, title: '' }));
    await assertSucceeds(setDoc(ref, { ...link, title: '👍🏽'.repeat(30), body: '👍🏽'.repeat(120) }), 'limits in 4-unit emoji');
    await assertSucceeds(setDoc(ref, { ...link, title: '字'.repeat(120), body: '字'.repeat(480) }));
    await assertFails(setDoc(ref, { ...link, title: '字'.repeat(121) }));
    await assertFails(setDoc(ref, { ...link, body: '字'.repeat(481) }));
    await assertFails(setDoc(ref, { ...link, title: '🙏'.repeat(61) }), '122 units');
    await assertFails(setDoc(ref, { ...link, url: 'http://grace.example' }));
    await assertFails(setDoc(ref, { ...link, url: 'javascript:alert(1)' }));
    await assertFails(setDoc(ref, { ...link, extra: true }));
    await assertSucceeds(setDoc(ref, { title: '只有標題', url: 'https://grace.example' }));
  });

  it('內容來源和抓取時間只能經由後端設定，改標題時保留', async () => {
    const path = `churches/${A}/settings/link`;
    await assertFails(setDoc(doc(as(ADMIN_A), path), { ...link, source: 'https://feed.example' }));
    await seed(path, { ...link, source: 'https://feed.example', fetchMinute: 270 });
    await assertSucceeds(setDoc(doc(as(ADMIN_A), path), { title: '新標題', body: '', url: link.url }, { merge: true }));
    await assertFails(updateDoc(doc(as(ADMIN_A), path), { fetchMinute: 300 }));
    await assertFails(setDoc(doc(as(ADMIN_A), path), link), '整份覆寫會拿掉來源');
    await seed(`linkSources/${A}`, { source: 'https://feed.example' });
    await assertFails(getDoc(doc(as(ADMIN_A), `linkSources/${A}`)));
    await assertFails(setDoc(doc(as(ADMIN_A), `linkSources/${A}`), { source: 'x' }));
  });

  it('後端寫的設定（行事曆、教會連結內容、外部通知）管理員也寫不了', async () => {
    for (const name of ['calendar', 'linkContent', 'webhook']) {
      await assertFails(setDoc(doc(as(ADMIN_A), `churches/${A}/settings/${name}`), { x: 1 }));
    }
    await seed(`churches/${A}/settings/linkContent`, { title: 'x' });
    await assertFails(deleteDoc(doc(as(ADMIN_A), `churches/${A}/settings/linkContent`)));
    await assertSucceeds(getDoc(doc(as(MEMBER_A), `churches/${A}/settings/linkContent`)));
  });

  it('設定的副本（settings/shared）教會的人讀得到，只有後端寫', async () => {
    const path = `churches/${A}/settings/shared`;
    await seed(path, { services: null, link: null });
    await assertSucceeds(getDoc(doc(as(MEMBER_A), path)));
    await assertFails(getDoc(doc(as(ADMIN_B), path)));
    await assertFails(setDoc(doc(as(ADMIN_A), path), { link: { title: 'x' } }));
    await assertFails(deleteDoc(doc(as(ADMIN_A), path)));
  });
});

describe('外部通知 (webhook)', () => {
  it('管理員讀得到設定但不能寫；同工、其他教會讀不到', async () => {
    const path = `churches/${A}/settings/webhook`;
    await seed(path, { url: 'https://n8n.example/hook', events: { calendar: true, roster: false } });
    await assertSucceeds(getDoc(doc(as(ADMIN_A), path)));
    await assertFails(setDoc(doc(as(ADMIN_A), path), { url: 'https://evil.example' }));
    await assertFails(updateDoc(doc(as(ADMIN_A), path), { 'events.roster': true }));
    await assertFails(deleteDoc(doc(as(ADMIN_A), path)));
    await assertFails(getDoc(doc(as(MEMBER_A), path)));
    await assertFails(getDoc(doc(as(EDITOR_A), path)));
    await assertFails(getDoc(doc(as(ADMIN_B), path)));
  });

  it('密鑰任何 client 都不能讀寫', async () => {
    await seed(`webhookSecrets/${A}`, { secret: 'sealed' });
    for (const uid of [ADMIN_A, MEMBER_A, ADMIN_B]) {
      await assertFails(getDoc(doc(as(uid), `webhookSecrets/${A}`)));
      await assertFails(setDoc(doc(as(uid), `webhookSecrets/${A}`), { secret: 'x' }));
    }
    await assertFails(getDoc(doc(asAnon(), `webhookSecrets/${A}`)));
  });

  it('服事加到手機日曆的連結任何 client 都不能讀寫，本人也一樣', async () => {
    const path = 'calendarFeeds/hash1';
    await seed(path, { uid: MEMBER_A, cid: A, token: 'sealed', body: 'BEGIN:VCALENDAR' });
    for (const uid of [MEMBER_A, EDITOR_A, ADMIN_A, ADMIN_B]) {
      await assertFails(getDoc(doc(as(uid), path)));
      await assertFails(getDocs(query(collection(as(uid), 'calendarFeeds'), where('uid', '==', uid))));
      await assertFails(setDoc(doc(as(uid), path), { uid, cid: A }));
      await assertFails(setDoc(doc(as(uid), 'calendarFeeds/mine'), { uid, cid: A }));
      await assertFails(deleteDoc(doc(as(uid), path)));
    }
    await assertFails(getDoc(doc(asAnon(), path)));
    await assertFails(getDocs(collection(asAnon(), 'calendarFeeds')));
  });

  it('服事表異動的待送區任何 client 都不能讀寫', async () => {
    const path = `webhookOutbox/${A}/rosterChanges/ev1`;
    await seed(path, { date: '2026-10-04' });
    for (const uid of [ADMIN_A, EDITOR_A, ADMIN_B]) {
      await assertFails(getDoc(doc(as(uid), path)));
      await assertFails(getDocs(collection(as(uid), `webhookOutbox/${A}/rosterChanges`)));
      await assertFails(setDoc(doc(as(uid), `webhookOutbox/${A}/rosterChanges/fake`), { date: 'x' }));
    }
    await assertFails(getDocs(collectionGroup(as(ADMIN_A), 'rosterChanges')));
  });

  it('安排服事等著通知的：讀名單的人（管理員、行政、負責人）查得到自己教會的，沒有人能寫', async () => {
    const path = `plannedPushes/${A}_r-sunday_${MEMBER_A}`;
    const entry = { cid: A, rosterId: 'r-sunday', uid: MEMBER_A, roles: [], serviceId: 'sunday', sendAt: null };
    await seed(path, entry);
    await seed(`plannedPushes/${B}_r-sunday_x`, { ...entry, cid: B, uid: 'x' });
    const waiting = (db, cid) =>
      getDocs(query(collection(db, 'plannedPushes'), where('cid', '==', cid), where('serviceId', '==', 'sunday'), where('sendAt', '==', null)));
    for (const uid of [ADMIN_A, EDITOR_A, OFFICE_A]) {
      await assertSucceeds(waiting(as(uid), A));
      await assertFails(setDoc(doc(as(uid), path), entry));
      await assertFails(deleteDoc(doc(as(uid), path)));
    }
    await assertFails(waiting(as(MEMBER_A), A));
    await assertFails(waiting(as(ADMIN_B), A));
    await assertFails(waiting(as(ADMIN_A), B));
    await assertFails(getDocs(collection(as(ADMIN_A), 'plannedPushes')));
  });
});

describe('待認領的同工 (pendingMembers) 與索引', () => {
  it('管理員、行政和負責人讀得到，只有管理員能刪；沒有人能建立或修改', async () => {
    const path = `churches/${A}/pendingMembers/old-1`;
    await seed(path, { name: '舊同工', email: 'old@example.com', role: 'staff' });
    await assertSucceeds(getDoc(doc(as(ADMIN_A), path)));
    await assertSucceeds(getDocs(collection(as(EDITOR_A), `churches/${A}/pendingMembers`)));
    await assertFails(getDoc(doc(as(MEMBER_A), path)));
    await assertFails(getDoc(doc(as(ADMIN_B), path)));
    await assertFails(setDoc(doc(as(ADMIN_A), `churches/${A}/pendingMembers/new`), { name: 'x' }));
    await assertFails(updateDoc(doc(as(ADMIN_A), path), { role: 'admin' }));
    await assertFails(updateDoc(doc(as(ADMIN_A), path), { identities: [{ kind: 'office' }], role: 'admin' }));
    await assertFails(deleteDoc(doc(as(EDITOR_A), path)));
    await assertFails(deleteDoc(doc(as(ADMIN_B), path)));
    await assertSucceeds(deleteDoc(doc(as(ADMIN_A), path)));
  });

  it('只有管理員能先設定他們認領後的身分（identities），別的欄位都不行（#107）', async () => {
    const path = `churches/${A}/pendingMembers/old-1`;
    await seed(path, { name: '舊同工', email: 'old@example.com', role: 'staff' });
    await assertSucceeds(updateDoc(doc(as(ADMIN_A), path), { identities: [{ kind: 'office' }, { kind: 'pastor' }] }));
    await assertSucceeds(updateDoc(doc(as(ADMIN_A), path), { identities: [] }));
    await assertFails(updateDoc(doc(as(ADMIN_A), path), { identities: 'admin' }));
    await assertFails(updateDoc(doc(as(EDITOR_A), path), { identities: [{ kind: 'office' }] }));
    await assertFails(updateDoc(doc(as(MEMBER_A), path), { identities: [{ kind: 'office' }] }));
    await assertFails(updateDoc(doc(as(ADMIN_B), path), { identities: [{ kind: 'office' }] }));
  });

  it('待認領索引任何 client 都不能讀寫', async () => {
    await seed('pendingIndex/abc', { churches: { [A]: 'old-1' } });
    for (const uid of [ADMIN_A, MEMBER_A, STRANGER]) {
      await assertFails(getDoc(doc(as(uid), 'pendingIndex/abc')));
      await assertFails(setDoc(doc(as(uid), 'pendingIndex/abc'), { churches: {} }));
    }
    await assertFails(getDocs(collection(as(ADMIN_A), 'pendingIndex')));
  });
});

describe('申請加入 (joinRequests)', () => {
  it('只有那間教會的管理員讀得到；沒有人能直接寫，申請的人自己也讀不到', async () => {
    const path = `churches/${A}/joinRequests/${STRANGER}`;
    await seed(path, { uid: STRANGER, name: '新朋友', email: 'new@example.com', createdAt: Timestamp.now() });
    await assertSucceeds(getDoc(doc(as(ADMIN_A), path)));
    await assertSucceeds(getDocs(collection(as(ADMIN_A), `churches/${A}/joinRequests`)));
    for (const uid of [MEMBER_A, EDITOR_A, OFFICE_A, ADMIN_B, STRANGER]) {
      await assertFails(getDoc(doc(as(uid), path)), uid);
    }
    for (const uid of [ADMIN_A, STRANGER]) {
      await assertFails(setDoc(doc(as(uid), `churches/${A}/joinRequests/${uid}`), { uid, name: 'x' }), uid);
      await assertFails(updateDoc(doc(as(uid), path), { rejectedAt: Timestamp.now() }), uid);
      await assertFails(deleteDoc(doc(as(uid), path)), uid);
    }
    // When the admins were last told of someone: the backend's alone.
    const pushed = `churches/${A}/joinRequestPushes/${STRANGER}`;
    await seed(pushed, { uid: STRANGER, at: Timestamp.now() });
    for (const uid of [ADMIN_A, STRANGER]) {
      await assertFails(getDoc(doc(as(uid), pushed)), uid);
      await assertFails(setDoc(doc(as(uid), pushed), { uid, at: Timestamp.now() }), uid);
    }
  });

  it('管理員可以關掉申請、再打開；其他人不行', async () => {
    const church = (uid) => doc(as(uid), `churches/${A}`);
    await assertFails(updateDoc(church(MEMBER_A), { joinRequestsClosed: true }));
    await assertFails(updateDoc(church(ADMIN_B), { joinRequestsClosed: true }));
    await assertFails(updateDoc(church(ADMIN_A), { joinRequestsClosed: false }), 'open is no field');
    await assertFails(updateDoc(church(ADMIN_A), { joinRequestsClosed: 'yes' }));
    await assertSucceeds(updateDoc(church(ADMIN_A), { joinRequestsClosed: true }));
    await assertSucceeds(updateDoc(church(ADMIN_A), { joinRequestsClosed: deleteField() }));
  });
});

describe('認領申請 (claimAsks)', () => {
  it('那間教會的管理員和申請的人自己讀得到；沒有人能直接寫', async () => {
    const path = `churches/${A}/claimAsks/${MEMBER_A}`;
    await seed(path, { uid: MEMBER_A, name: '小明', pendingId: 'old-ming', pendingName: '王小明', at: Timestamp.now() });
    await assertSucceeds(getDoc(doc(as(ADMIN_A), path)));
    await assertSucceeds(getDocs(collection(as(ADMIN_A), `churches/${A}/claimAsks`)));
    await assertSucceeds(getDoc(doc(as(MEMBER_A), path)));
    for (const uid of [EDITOR_A, OFFICE_A, ADMIN_B, STRANGER]) {
      await assertFails(getDoc(doc(as(uid), path)), uid);
    }
    await assertFails(getDocs(collection(as(MEMBER_A), `churches/${A}/claimAsks`)), 'only their own');
    for (const uid of [ADMIN_A, MEMBER_A]) {
      await assertFails(setDoc(doc(as(uid), `churches/${A}/claimAsks/${uid}`), { uid, pendingId: 'x' }), uid);
      await assertFails(updateDoc(doc(as(uid), path), { pendingId: 'y' }), uid);
      await assertFails(deleteDoc(doc(as(uid), path)), uid);
    }
  });
});

describe('全域個資 (users)', () => {
  it('只有本人讀得到', async () => {
    await assertSucceeds(getDoc(doc(as(MEMBER_A), `users/${MEMBER_A}`)));
    await assertFails(getDoc(doc(as(ADMIN_A), `users/${MEMBER_A}`)));
    await assertFails(getDocs(collection(as(ADMIN_A), 'users')));
  });

  it('推播 token 只能由本人寫，而且是最多 50 支裝置的 map', async () => {
    const mine = doc(as(MEMBER_A), `users/${MEMBER_A}`);
    await assertSucceeds(setDoc(mine, { name: '同工', email: 'm@example.com', fcm: { d1: 't1' } }));
    await assertFails(updateDoc(mine, { fcm: 'token' }));
    const many = Object.fromEntries(Array.from({ length: 51 }, (_, i) => [`d${i}`, 't']));
    await assertFails(updateDoc(mine, { fcm: many }), 'at most 50 devices');
    for (const uid of [ADMIN_A, ADMIN_B, STRANGER]) {
      await assertFails(updateDoc(doc(as(uid), `users/${MEMBER_A}`), { 'fcm.theirs': 'token' }));
      await assertFails(setDoc(doc(as(uid), `users/${MEMBER_A}`), { name: 'x', fcm: { theirs: 'token' } }));
    }
  });

  it('本人可以建立、更新允許的欄位', async () => {
    const ref = doc(as(STRANGER), `users/${STRANGER}`);
    await assertSucceeds(setDoc(ref, { name: '新人', email: 's@example.com', locale: 'zh-TW' }));
    await assertSucceeds(updateDoc(ref, { fcm: { 'device-1': 'token' } }));
    await assertSucceeds(updateDoc(ref, { 'fcm.device-2': 'token-2' }));
    await assertSucceeds(updateDoc(ref, { name: '🙏'.repeat(40) }), '40 characters, 80 units');
    await assertSucceeds(updateDoc(ref, { name: 'A'.repeat(160) }), 'over 40 characters: the app’s to stop');
    await assertFails(updateDoc(ref, { name: 'A'.repeat(161) }));
    await assertFails(updateDoc(ref, { name: 40 }));
  });

  it('本人記下 App 顯示的語言，給推播用：短的字串', async () => {
    const ref = doc(as(STRANGER), `users/${STRANGER}`);
    await assertSucceeds(setDoc(ref, { name: '新人', email: 's@example.com' }));
    await assertSucceeds(updateDoc(ref, { appLocale: 'en' }));
    await assertFails(updateDoc(ref, { appLocale: 'x'.repeat(17) }));
    await assertFails(updateDoc(ref, { appLocale: 1 }));
    await assertFails(updateDoc(doc(as(MEMBER_A), `users/${STRANGER}`), { appLocale: 'en' }));
  });

  it('只有通知狀態的個人檔：本人可以補上名字、email、createdAt（#175）', async () => {
    const ref = doc(as(STRANGER), `users/${STRANGER}`);
    await assertSucceeds(setDoc(ref, { pushStatus: { permission: 'granted', platform: 'iOS', tokenSaved: false, updatedAt: Timestamp.now() } }));
    await assertSucceeds(
      setDoc(
        ref,
        { name: '新人', email: 's@example.com', createdAt: serverTimestamp(), updatedAt: serverTimestamp() },
        { merge: true },
      ),
    );
  });

  it('本人記下這台裝置的通知狀態：只能是約定的幾個值', async () => {
    const ref = doc(as(STRANGER), `users/${STRANGER}`);
    await assertSucceeds(setDoc(ref, { name: '新人', email: 's@example.com' }));
    const status = { permission: 'granted', platform: 'iOS', tokenSaved: true, updatedAt: Timestamp.now() };
    await assertSucceeds(updateDoc(ref, { pushStatus: status }));
    await assertSucceeds(updateDoc(ref, { pushStatus: { ...status, tokenSaved: false, failure: 'apns-not-set' } }));
    // Which device turned it off (#341), its key in fcm; older apps say none.
    const denied = { ...status, permission: 'denied', tokenSaved: false };
    await assertSucceeds(updateDoc(ref, { pushStatus: denied }));
    await assertSucceeds(updateDoc(ref, { pushStatus: { ...denied, device: '0123456789abcdef' } }));
    for (const device of ['', 'x'.repeat(65), 'a.b', 7, null]) {
      await assertFails(updateDoc(ref, { pushStatus: { ...denied, device } }), String(device));
    }
    await assertFails(updateDoc(ref, { pushStatus: { ...status, permission: 'maybe' } }));
    await assertFails(updateDoc(ref, { pushStatus: { ...status, failure: 'long message with details' } }));
    await assertFails(updateDoc(ref, { pushStatus: { ...status, token: 'abc' } }), 'no other fields');
    await assertFails(updateDoc(ref, { pushStatus: { ...status, tokenSaved: 'yes' } }));
    await assertFails(updateDoc(ref, { pushStatus: 'granted' }));
    await assertFails(updateDoc(doc(as(MEMBER_A), `users/${STRANGER}`), { pushStatus: status }));
  });

  it('本人記下今天打開過 App，給平台統計：只能是日期', async () => {
    const ref = doc(as(STRANGER), `users/${STRANGER}`);
    await assertSucceeds(setDoc(ref, { name: '新人', email: 's@example.com' }));
    await assertSucceeds(updateDoc(ref, { seenOn: '2026-10-01' }));
    await assertFails(updateDoc(ref, { seenOn: 'yesterday' }));
    await assertFails(updateDoc(ref, { seenOn: 20261001 }));
    await assertFails(updateDoc(doc(as(MEMBER_A), `users/${STRANGER}`), { seenOn: '2026-10-01' }));
  });

  it('本人記下同意照片辨識送到 Gemini：只能是時間', async () => {
    const ref = doc(as(STRANGER), `users/${STRANGER}`);
    await assertSucceeds(setDoc(ref, { name: '新人', email: 's@example.com' }));
    await assertSucceeds(updateDoc(ref, { photoAiConsentAt: serverTimestamp() }));
    await assertFails(updateDoc(ref, { photoAiConsentAt: true }));
    await assertFails(updateDoc(doc(as(MEMBER_A), `users/${STRANGER}`), { photoAiConsentAt: serverTimestamp() }));
  });

  it('本人記下每間教會的通知列表看到哪裡：最多 100 間的 map，別人不能改', async () => {
    const ref = doc(as(STRANGER), `users/${STRANGER}`);
    await assertSucceeds(setDoc(ref, { name: '新人', email: 's@example.com' }));
    await assertSucceeds(updateDoc(ref, { [`notificationsSeenAt.${A}`]: Timestamp.now() }));
    await assertFails(updateDoc(ref, { notificationsSeenAt: 'all' }));
    const many = Object.fromEntries(Array.from({ length: 101 }, (_, i) => [`c${i}`, Timestamp.now()]));
    await assertFails(updateDoc(ref, { notificationsSeenAt: many }), 'at most 100 churches');
    await assertFails(updateDoc(doc(as(MEMBER_A), `users/${STRANGER}`), { [`notificationsSeenAt.${A}`]: Timestamp.now() }));
  });

  it('通知列表 (#89)：只有本人讀得到、本人可以刪，只有後端寫', async () => {
    await seed(`users/${MEMBER_A}/notifications/n1`, { cid: A, kind: 'reminder', title: 't', body: 'b', link: '/home', at: Timestamp.now() });
    await assertSucceeds(getDoc(doc(as(MEMBER_A), `users/${MEMBER_A}/notifications/n1`)));
    await assertSucceeds(getDocs(query(collection(as(MEMBER_A), `users/${MEMBER_A}/notifications`), where('cid', '==', A))));
    // 同教會的管理員、別間教會的管理員、陌生人都讀不到。
    for (const uid of [ADMIN_A, ADMIN_B, STRANGER]) {
      await assertFails(getDoc(doc(as(uid), `users/${MEMBER_A}/notifications/n1`)));
      await assertFails(getDocs(collection(as(uid), `users/${MEMBER_A}/notifications`)));
    }
    await assertFails(getDocs(collectionGroup(as(ADMIN_A), 'notifications')));
    // 本人不能自己加、改；刪只有本人（別人的刪不掉）。
    const mine = collection(as(MEMBER_A), `users/${MEMBER_A}/notifications`);
    await assertFails(setDoc(doc(mine, 'n2'), { cid: A, kind: 'reminder', title: '假的', body: 'b', link: '/home', at: Timestamp.now() }));
    await assertFails(updateDoc(doc(mine, 'n1'), { title: '改過' }));
    for (const uid of [ADMIN_A, STRANGER]) {
      await assertFails(deleteDoc(doc(as(uid), `users/${MEMBER_A}/notifications/n1`)));
    }
    await assertSucceeds(deleteDoc(doc(mine, 'n1')));
  });

  it('不能夾帶權限欄位、不能寫別人的、不能自己刪（帳號刪除走 Cloud Functions）', async () => {
    await assertFails(setDoc(doc(as(MEMBER_A), `users/${MEMBER_A}`), { name: '甲', role: 'admin' }));
    await assertFails(setDoc(doc(as(MEMBER_A), `users/${ADMIN_A}`), { name: '冒充' }));
    await assertFails(deleteDoc(doc(as(MEMBER_A), `users/${MEMBER_A}`)));
  });
});

describe('邀請 (invites)', () => {
  const inFuture = (days) => Timestamp.fromMillis(Date.now() + days * 86400e3);
  const invite = (cid, by, extra = {}) => ({
    cid,
    churchName: cid,
    expiresAt: inFuture(7),
    revoked: false,
    createdBy: by,
    createdAt: serverTimestamp(),
    ...extra,
  });

  it('管理員可以建立、列出、撤回自己教會的邀請', async () => {
    const db = as(ADMIN_A);
    await assertSucceeds(setDoc(doc(db, 'invites/AAAA1111'), invite(A, ADMIN_A)));
    await assertSucceeds(getDocs(query(collection(db, 'invites'), where('cid', '==', A))));
    await assertSucceeds(updateDoc(doc(db, 'invites/AAAA1111'), { revoked: true }));
  });

  it('撤回後不能恢復，也不能改成別的教會', async () => {
    await seed('invites/AAAA2222', { ...invite(A, ADMIN_A), expiresAt: inFuture(7) });
    const db = as(ADMIN_A);
    await assertFails(updateDoc(doc(db, 'invites/AAAA2222'), { cid: B }));
    await assertSucceeds(updateDoc(doc(db, 'invites/AAAA2222'), { revoked: true }));
    await assertFails(updateDoc(doc(db, 'invites/AAAA2222'), { revoked: false }));
    await assertFails(updateDoc(doc(db, 'invites/AAAA2222'), { expiresAt: inFuture(20) }), 'a revoked one stays ended');
  });

  it('還有效的邀請可以重新算期限，最多 31 天；過期的不行', async () => {
    await seed('invites/AAAA5555', { ...invite(A, ADMIN_A), expiresAt: inFuture(3) });
    await seed('invites/AAAA6666', { ...invite(A, ADMIN_A), expiresAt: inFuture(-1) });
    const db = as(ADMIN_A);
    await assertSucceeds(updateDoc(doc(db, 'invites/AAAA5555'), { expiresAt: inFuture(30) }));
    await assertFails(updateDoc(doc(db, 'invites/AAAA5555'), { expiresAt: inFuture(40) }));
    await assertFails(updateDoc(doc(db, 'invites/AAAA5555'), { expiresAt: inFuture(30), zoneTypes: ['sunday'] }));
    await assertFails(updateDoc(doc(db, 'invites/AAAA6666'), { expiresAt: inFuture(30) }));
    await assertFails(updateDoc(doc(as(ADMIN_B), 'invites/AAAA5555'), { expiresAt: inFuture(30) }));
    await assertFails(updateDoc(doc(as(MEMBER_A), 'invites/AAAA5555'), { expiresAt: inFuture(30) }));
  });

  it('跨教會：B 的管理員不能建立、讀取、撤回 A 的邀請', async () => {
    await seed('invites/AAAA3333', invite(A, ADMIN_A));
    const db = as(ADMIN_B);
    await assertFails(setDoc(doc(db, 'invites/BBBB1111'), invite(A, ADMIN_B)));
    await assertFails(getDoc(doc(db, 'invites/AAAA3333')));
    await assertFails(getDocs(query(collection(db, 'invites'), where('cid', '==', A))));
    await assertFails(updateDoc(doc(db, 'invites/AAAA3333'), { revoked: true }));
  });

  it('一般同工、roster editor、陌生人都不能建立或讀取', async () => {
    await seed('invites/AAAA4444', invite(A, ADMIN_A));
    for (const uid of [MEMBER_A, EDITOR_A, STRANGER]) {
      await assertFails(setDoc(doc(as(uid), 'invites/CCCC1111'), invite(A, uid)));
      await assertFails(getDoc(doc(as(uid), 'invites/AAAA4444')));
    }
    await assertFails(getDoc(doc(asAnon(), 'invites/AAAA4444')));
  });

  it('邀請可以帶加入後屬於的牧區，最多 20 個', async () => {
    const db = as(ADMIN_A);
    const many = (n) => Array.from({ length: n }, (_, i) => `s${i}`);
    await assertSucceeds(setDoc(doc(db, 'invites/EEEE1111'), invite(A, ADMIN_A, { zoneTypes: ['sunday'] })));
    await assertSucceeds(setDoc(doc(db, 'invites/EEEE2222'), invite(A, ADMIN_A, { zoneTypes: many(20) })));
    await assertFails(setDoc(doc(db, 'invites/EEEE3333'), invite(A, ADMIN_A, { zoneTypes: many(21) })));
    await assertFails(setDoc(doc(db, 'invites/EEEE4444'), invite(A, ADMIN_A, { zoneTypes: 'sunday' })));
    // Another church's admin cannot invite into A's 牧區.
    await assertFails(setDoc(doc(as(ADMIN_B), 'invites/EEEE5555'), invite(A, ADMIN_B, { zoneTypes: ['sunday'] })));
  });

  it('不能建立超過 31 天、已撤回、冒名或格式不對的邀請', async () => {
    const db = as(ADMIN_A);
    await assertFails(setDoc(doc(db, 'invites/DDDD1111'), invite(A, ADMIN_A, { expiresAt: inFuture(40) })));
    await assertFails(setDoc(doc(db, 'invites/DDDD2222'), invite(A, ADMIN_A, { revoked: true })));
    await assertFails(setDoc(doc(db, 'invites/DDDD3333'), invite(A, MEMBER_A)));
    await assertFails(setDoc(doc(db, 'invites/short'), invite(A, ADMIN_A)));
    await assertFails(setDoc(doc(db, 'invites/DDDD4444'), invite(A, ADMIN_A, { role: 'admin' })));
  });

  it('停用中教會的管理員不能建立邀請', async () => {
    await assertFails(setDoc(doc(as(MEMBER_S), 'invites/SSSS1111'), invite(SUSPENDED, MEMBER_S)));
  });
});

describe('平台統計與名稱保留', () => {
  it('stats 只有營運者讀得到，沒有人能寫', async () => {
    await seed('stats/2026-10-01', { date: '2026-10-01', users: 3 });
    const op = testEnv.authenticatedContext('hans', { operator: true }).firestore();
    await assertSucceeds(getDoc(doc(op, 'stats/2026-10-01')));
    await assertFails(setDoc(doc(op, 'stats/2026-10-02'), { users: 1 }));
    await assertFails(getDoc(doc(as(ADMIN_A), 'stats/2026-10-01')));
  });

  it('雲端費用進度：誰都讀得到摘要（網站的支持頁不用登入），費用清單、每月與每筆收入只有後端碰', async () => {
    await seed('platform/funding', { month: '2026-10', target: 500, received: 120 });
    await seed('platform/fundingCosts', { items: [] });
    await seed('fundingMonths/2026-10', { received: 120, target: 500 });
    await seed('fundingPayments/apple_1', { amountTwd: 120 });
    await assertSucceeds(getDoc(doc(as(STRANGER), 'platform/funding')));
    await assertSucceeds(getDoc(doc(testEnv.unauthenticatedContext().firestore(), 'platform/funding')));
    await assertFails(setDoc(doc(testEnv.unauthenticatedContext().firestore(), 'platform/funding'), { received: 1 }));
    const op = testEnv.authenticatedContext('hans', { operator: true }).firestore();
    await assertFails(setDoc(doc(op, 'platform/funding'), { received: 99999 }));
    await assertFails(getDoc(doc(as(STRANGER), 'platform/fundingCosts')));
    await assertFails(getDoc(doc(as(STRANGER), 'fundingMonths/2026-10')));
    await assertFails(getDoc(doc(as(STRANGER), 'fundingPayments/apple_1')));
  });

  it('最低版本：誰都讀得到（沒登入的舊 App 也要能擋），沒有人能從 App 改', async () => {
    await seed('platform/app', { minBuild: { android: 12, ios: 12, web: 202611291030 } });
    await assertSucceeds(getDoc(doc(testEnv.unauthenticatedContext().firestore(), 'platform/app')));
    await assertSucceeds(getDoc(doc(as(STRANGER), 'platform/app')));
    const op = testEnv.authenticatedContext('hans', { operator: true }).firestore();
    for (const db of [testEnv.unauthenticatedContext().firestore(), as(ADMIN_A), op]) {
      await assertFails(setDoc(doc(db, 'platform/app'), { minBuild: { android: 1 } }));
      // Nor lower the web's, to keep an old tab running.
      await assertFails(updateDoc(doc(db, 'platform/app'), { 'minBuild.web': 0 }));
      await assertFails(updateDoc(doc(db, 'platform/app'), { askHeardFrom: true }));
    }
  });

  it('線上支持（綠界）的訂單和每小時計數只有後端碰：沒登入、同工、營運者都不能讀寫', async () => {
    await seed('ecpayOrders/20261007a1b2c3d4e5f6', { amount: 300, status: 'pending' });
    await seed('platform/ecpayRate', { hour: '2026-10-07T01', count: 1 });
    await seed('fundingPayments/ecpay_20261007a1b2c3d4e5f6', { amountTwd: 291 });
    const op = testEnv.authenticatedContext('hans', { operator: true }).firestore();
    for (const db of [testEnv.unauthenticatedContext().firestore(), as(STRANGER), as(ADMIN_A), op]) {
      await assertFails(getDoc(doc(db, 'ecpayOrders/20261007a1b2c3d4e5f6')));
      await assertFails(getDocs(collection(db, 'ecpayOrders')));
      await assertFails(setDoc(doc(db, 'ecpayOrders/20261007ffffffffffff'), { amount: 30, status: 'pending' }));
      await assertFails(setDoc(doc(db, 'ecpayOrders/20261007a1b2c3d4e5f6'), { amount: 300, status: 'paid' }));
      await assertFails(deleteDoc(doc(db, 'ecpayOrders/20261007a1b2c3d4e5f6')));
      await assertFails(getDoc(doc(db, 'platform/ecpayRate')));
      await assertFails(setDoc(doc(db, 'platform/ecpayRate'), { hour: '2026-10-07T01', count: 0 }));
      await assertFails(getDoc(doc(db, 'fundingPayments/ecpay_20261007a1b2c3d4e5f6')));
      await assertFails(setDoc(doc(db, 'fundingPayments/ecpay_x'), { amountTwd: 1 }));
    }
  });

  it('照片辨識的次數、花費和預留只有後端碰：沒登入、外人、同工、管理員、營運者都不能讀寫', async () => {
    const kept = { photos: 3, costUsd: 0.2, held: { a: { costUsd: 3.6, until: 1 } } };
    const paths = [`churches/${A}/usage/2026-10`, 'platform/photoBudget_2026-10'];
    for (const path of paths) await seed(path, kept);
    const op = testEnv.authenticatedContext('hans', { operator: true }).firestore();
    for (const db of [testEnv.unauthenticatedContext().firestore(), as(STRANGER), as(MEMBER_A), as(ADMIN_A), op]) {
      for (const path of paths) {
        await assertFails(getDoc(doc(db, path)));
        await assertFails(setDoc(doc(db, path), { photos: 0, costUsd: 0 }));
        await assertFails(updateDoc(doc(db, path), { held: {} }));
        await assertFails(deleteDoc(doc(db, path)));
      }
    }
  });

  it('每人每週紀錄（activity）只有後端碰：本人、管理員、營運者、沒登入都不能讀寫', async () => {
    await seed('activity/2026-12-07/people/mei', { opened: ['2026-12-08'], acts: { report: ['A'] } });
    const op = testEnv.authenticatedContext('hans', { operator: true }).firestore();
    for (const db of [testEnv.unauthenticatedContext().firestore(), as(STRANGER), as(ADMIN_A), as('mei'), op]) {
      await assertFails(getDoc(doc(db, 'activity/2026-12-07/people/mei')));
      await assertFails(getDocs(collection(db, 'activity/2026-12-07/people')));
      await assertFails(setDoc(doc(db, 'activity/2026-12-07/people/mei'), { opened: [] }));
      await assertFails(setDoc(doc(db, 'activity/2026-12-07/people/new'), { opened: ['2026-12-08'] }));
      await assertFails(deleteDoc(doc(db, 'activity/2026-12-07/people/mei')));
    }
  });
});

describe('行事曆的授權', () => {
  it('refresh token、OAuth state、快取、搬移工作都只有後端能碰（管理員也不行）', async () => {
    await seed(`calendarTokens/${A}`, { token: 'sealed' });
    await seed('calendarStates/abc', { cid: A });
    await seed(`calendarCache/${A}_2026-10`, { cid: A, events: [] });
    await seed(`calendarMoves/${A}`, { calendarId: 'cal-1', pending: true });
    for (const path of [`calendarTokens/${A}`, 'calendarStates/abc', `calendarCache/${A}_2026-10`, `calendarMoves/${A}`]) {
      await assertFails(getDoc(doc(as(ADMIN_A), path)));
      await assertFails(setDoc(doc(as(ADMIN_A), path), { x: 1 }));
    }
  });

  it('App 自己的活動只有後端能碰：同工、行政、管理員、別的教會、沒登入的都不能直接讀寫', async () => {
    const path = `churches/${A}/calendarEvents/0123456789abcdef0123456789abcdef`;
    await seed(path, { title: '練唱', start: '2026-10-17', end: '2026-10-18', allDay: true, groups: [] });
    for (const db of [as(MEMBER_A), as(OFFICE_A), as(ADMIN_A), as(ADMIN_B), asAnon()]) {
      await assertFails(getDoc(doc(db, path)));
      await assertFails(getDocs(collection(db, `churches/${A}/calendarEvents`)));
      await assertFails(setDoc(doc(db, path), { title: 'x' }, { merge: true }));
      await assertFails(deleteDoc(doc(db, path)));
    }
  });

  it('同工讀得到自己教會的行事曆設定，其他教會讀不到', async () => {
    await seed(`churches/${A}/settings/calendar`, { connected: true, calendarName: '教會' });
    await assertSucceeds(getDoc(doc(as(MEMBER_A), `churches/${A}/settings/calendar`)));
    await assertFails(getDoc(doc(as(ADMIN_B), `churches/${A}/settings/calendar`)));
  });
});

// 牧者只有一種：負責全部聚會，扣掉 pastorOff（移出名單）。
describe('牧者負責的聚會（pastorOff，testdata/pastor_services.json）', () => {
  const C = 'church-pastors';
  const { rows, noService } = JSON.parse(readFileSync(new URL('../testdata/pastor_services.json', import.meta.url), 'utf8'));
  const all = ['sunday', 'youth', 'old'];
  // 沒掛聚會的小組，每種存法（''、null、沒有欄位）各一個，都照 small:lone 的答案。
  const lone = noService.map((_, i) => `small:lone${i}`);
  const each = (keys) => keys.flatMap((k) => (k === 'small:lone' ? lone : [k]));
  const groups = each(['service:sunday', 'service:youth', 'service:old', 'small:joy', 'small:hope', 'small:lone', 'small:gone', 'ministry:worship', 'gathering:prayer']);
  const live = { services: [{ id: 'sunday', name: 'sunday' }, { id: 'youth', name: 'youth' }], ids: all };
  const past = (pastorOff, more = {}) => ({ role: 'staff', groups: ['pastors'], identities: [{ kind: 'pastor' }], pastorOff, ...more });
  const put = (uid, m) => seed(`churches/${C}/members/${uid}`, { ...memberDoc(uid, 'staff'), ...m });
  const day = (key) => `churches/${C}/attendance/${key}/days/2030-01-06`;
  const allowed = async (p) => {
    try {
      await p;
      return true;
    } catch (e) {
      if (e.code !== 'permission-denied') throw e;
      assert.doesNotMatch(e.message, /maximum of 1000 expressions/, 'refused by the rules, not by their limits');
      return false;
    }
  };
  /** Which of [of] [act] is let do. */
  const those = async (of, act) => {
    const may = await Promise.all(of.map((x) => allowed(act(x))));
    return of.filter((_, i) => may[i]);
  };
  const sorted = (list) => [...list].sort();

  before(async () => {
    await seed(`churches/${C}`, { name: '牧者堂', status: 'active' });
    await seed(`churches/${C}/settings/services`, live);
    await seed(`churches/${C}/settings/ministries`, { ministries: [{ id: 'worship', name: '敬拜' }], ids: ['worship'] });
    await seed(`churches/${C}/settings/offering`, { finance: rows.flatMap((r, i) => (r.member.finance ? [`row-${i}`] : [])) });
    await seed(`churches/${C}/smallGroups/joy`, { name: '喜樂', service: 'sunday' });
    await seed(`churches/${C}/smallGroups/hope`, { name: '盼望', service: 'youth' });
    for (const [i, kept] of noService.entries()) await seed(`churches/${C}/smallGroups/lone${i}`, { name: `獨立${i}`, ...kept });
    await put('boss', { role: 'admin' });
    for (const key of groups) await seed(day(key), { count: 1, by: 'boss' });
    for (const id of all) {
      await seed(`churches/${C}/offerings/service:${id}/days/2030-01-06`, { by: 'boss' });
      await seed(`churches/${C}/offerings/service:${id}/filled/2030-01-06`, { by: 'boss' });
    }
    await seed(`churches/${C}/unavailable/boss`, { spans: [] });
    await seed(`churches/${C}/pendingMembers/p1`, { name: '沒帳號' });
    await seed('plannedPushes/pastors-1', { cid: C, uid: 'boss' });
  });

  rows.forEach((r, i) => {
    it(r.why, async () => {
      const uid = `row-${i}`;
      const { finance: _, ...m } = r.member;
      await put(uid, m);
      const db = as(uid);
      const at = (path) => doc(db, path);
      assert.deepEqual(
        await those(all, (s) => setDoc(at(`churches/${C}/rosters/${uid}-${s}`), { type: s, serviceName: s })),
        all.filter((s) => r.rosters.includes(s)),
        'rosters',
      );
      assert.deepEqual(sorted(await those(groups, (k) => getDoc(at(day(k))))), sorted(each(r.reads)), 'reads');
      assert.deepEqual(
        sorted(await those(groups, (k) => setDoc(at(`churches/${C}/attendance/${k}/days/2030-02-03`), { count: 2, by: uid }))),
        sorted(each(r.writes)),
        'writes',
      );
      const offering = await those(all, (s) => getDoc(at(`churches/${C}/offerings/service:${s}/days/2030-01-06`)));
      assert.deepEqual(offering, all.filter((s) => r.offering.includes(s)), 'offering');
      assert.deepEqual(
        await those(all, (s) => setDoc(at(`churches/${C}/offerings/service:${s}`), { fillers: [] })),
        offering,
        'who fills in the offering',
      );
      assert.equal(await allowed(getDocs(collection(db, `churches/${C}/members`))), r.members, 'members');
      assert.equal(await allowed(getDocs(collection(db, `churches/${C}/pendingMembers`))), r.members, 'pendingMembers');
      assert.equal(await allowed(getDocs(query(collection(db, 'plannedPushes'), where('cid', '==', C)))), r.members, 'plannedPushes');
      assert.equal(await allowed(getDoc(at(`churches/${C}/unavailable/boss`))), r.unavailable, 'unavailable');
      assert.equal(await allowed(getDocs(collection(db, `churches/${C}/unavailable`))), r.unavailable, 'unavailable list');
      await assertSucceeds(getDocs(collection(db, `churches/${C}/rosters`)));
    });
  });

  it('被移出的牧者仍是大家看得到的那些人之一：負責回報的人、服事項目填人數的聚會', async () => {
    const key = 'service:asked';
    await put('asked', past(all));
    await seed(day(key), { count: 1, by: 'boss' });
    const read = () => getDoc(doc(as('asked'), day(key)));
    await assertFails(getDoc(doc(as('asked'), day('service:sunday'))));
    await seed(`churches/${C}/attendance/${key}`, { fillerDuties: ['招待'] });
    await assertSucceeds(read());
    await seed(`churches/${C}/attendance/small:hope`, { fillers: ['asked'] });
    await assertSucceeds(getDoc(doc(as('asked'), day('small:hope'))));
    await assertSucceeds(setDoc(doc(as('asked'), `churches/${C}/attendance/small:hope/days/2030-03-03`), { count: 5, note: '三位新朋友', newcomers: 3, decisions: 1, by: 'asked', updatedAt: serverTimestamp() }));
    await seed(`churches/${C}/attendance/small:hope`, {});
  });

  it('牧者設負責的聚會和小組的人數統計，移出的不行', async () => {
    await put('sets', past(['youth']));
    const set = (key, more = {}) => setDoc(doc(as('sets'), `churches/${C}/attendance/${key}`), {
      pauses: [], fillers: ['sets'], leadsOff: [], updatedAt: serverTimestamp(), ...more,
    });
    await assertSucceeds(set('service:sunday', { everyWeek: true, fillerDuties: ['招待'], every: 2, startsOn: '2030-01-06', monthWeeks: [1, 3] }));
    await assertSucceeds(set('small:joy', { moves: { '2030-01-06': '2030-01-07' } }));
    for (const key of ['service:youth', 'small:hope', 'ministry:worship', ...lone]) await assertFails(set(key));
    await seed(`churches/${C}/attendance/service:sunday`, {});
    await seed(`churches/${C}/attendance/small:joy`, {});
  });

  it('填了沒有（filled）跟著看得到金額的聚會', async () => {
    await put('filled', past(['youth']));
    const seen = await those(all, (s) => getDoc(doc(as('filled'), `churches/${C}/offerings/service:${s}/filled/2030-01-06`)));
    assert.deepEqual(seen, ['sunday', 'old']);
  });

  it('活動的服事表：只有掛在負責的聚會才排得動', async () => {
    await put('events', past(['youth', 'old']));
    const event = (id, keys) => seed(`churches/${C}/rosters/ev_${id}`, { kind: 'event', eventId: id, title: id, dateKey: '2030-01-06', endDateKey: '2030-01-06', duties: [], events: [], groups: keys });
    const kinds = { s: ['service:sunday'], y: ['service:youth'], both: ['service:youth', 'service:sunday'], gone: ['service:old', 'service:youth'], w: ['ministry:worship'], church: [] };
    for (const [id, keys] of Object.entries(kinds)) await event(id, keys);
    assert.deepEqual(await those(Object.keys(kinds), (id) => deleteDoc(doc(as('events'), `churches/${C}/rosters/ev_${id}`))), ['s', 'both']);
  });

  it('之後新增的聚會自動負責；移出最後一個後新增的也是', async () => {
    await put('later', past(['sunday', 'youth', 'old']));
    const members = () => getDocs(collection(as('later'), `churches/${C}/members`));
    await assertFails(members());
    await seed(`churches/${C}/settings/services`, { services: [...live.services, { id: 'new', name: '新' }], ids: [...all, 'new'] });
    await seed(day('service:new'), { count: 1, by: 'boss' });
    await assertSucceeds(members());
    await assertSucceeds(getDoc(doc(as('later'), day('service:new'))));
    await seed(`churches/${C}/settings/services`, live);
  });

  it('刪除聚會：被移出的那個刪了、復原了都看不到；負責的最後一個刪了就看不到同工名單', async () => {
    const D = 'church-pastors-2';
    await seed(`churches/${D}`, { name: '牧者堂二', status: 'active' });
    const settings = `churches/${D}/settings/services`;
    const services = (...ids) => ({ services: ids.map((id) => ({ id, name: id })), ids: ['sunday', 'youth'] });
    await seed(settings, services('sunday', 'youth'));
    await seed(`churches/${D}/members/boss`, memberDoc('boss', 'admin'));
    await seed(`churches/${D}/members/p`, { ...memberDoc('p', 'staff'), ...past(['youth']) });
    const db = as('p');
    const members = () => getDocs(collection(db, `churches/${D}/members`));
    const youth = () => getDoc(doc(db, `churches/${D}/attendance/service:youth/days/2030-01-06`));
    const gifts = () => getDoc(doc(db, `churches/${D}/offerings/service:youth/days/2030-01-06`));
    const boss = doc(as('boss'), settings);
    await assertSucceeds(members());
    await assertSucceeds(setDoc(boss, services('sunday')));
    await assertFails(youth());
    await assertFails(gifts());
    await assertSucceeds(members());
    await assertSucceeds(setDoc(boss, services('sunday', 'youth')));
    await assertFails(youth());
    await assertFails(gifts());
    await assertSucceeds(setDoc(boss, services('youth')));
    await assertFails(members());
    // 舊資料用 enabled: false 表示刪除。
    await assertSucceeds(setDoc(boss, { services: [{ id: 'sunday', name: 'sunday', enabled: false }, { id: 'youth', name: 'youth' }], ids: ['sunday', 'youth'] }));
    await assertFails(members());
  });

  it('聚會到上限（20 個、ids 100 個）仍在規則的運算上限內', async () => {
    const D = 'church-pastors-3';
    const ids = Array.from({ length: 100 }, (_, i) => `service-with-a-long-id-${i}`);
    await seed(`churches/${D}`, { name: '大堂', status: 'active' });
    await seed(`churches/${D}/settings/services`, { services: ids.slice(80).map((id) => ({ id, name: id })), ids });
    await seed(`churches/${D}/members/boss`, memberDoc('boss', 'admin'));
    await seed(`churches/${D}/members/p`, { ...memberDoc('p', 'staff'), ...past(ids.slice(0, 99)) });
    await seed(`churches/${D}/members/none`, { ...memberDoc('none', 'staff'), ...past(ids) });
    await seed(`churches/${D}/smallGroups/g`, { name: 'g', service: ids[99] });
    for (const c of ['members', 'unavailable', 'pendingMembers']) {
      await assertSucceeds(getDocs(collection(as('p'), `churches/${D}/${c}`)));
      await assertFails(getDocs(collection(as('none'), `churches/${D}/${c}`)));
    }
    await assertSucceeds(getDoc(doc(as('p'), `churches/${D}/attendance/small:g/days/2030-01-06`)));
    await assertSucceeds(updateDoc(doc(as('boss'), `churches/${D}/members/p`), { pastorOff: ids, identities: [{ kind: 'pastor' }], groups: ['pastors'], zoneTypes: ids, leadTypes: [] }));
    const event = { kind: 'event', eventId: 'e', title: 'e', dateKey: '2030-01-06', endDateKey: '2030-01-06', duties: [], events: [], groups: ids.slice(90).map((id) => `service:${id}`) };
    await seed(`churches/${D}/rosters/ev_e`, event);
    await assertFails(deleteDoc(doc(as('p'), `churches/${D}/rosters/ev_e`)));
    await seed(`churches/${D}/members/q`, { ...memberDoc('q', 'staff'), ...past(ids.slice(0, 99)) });
    await assertSucceeds(updateDoc(doc(as('q'), `churches/${D}/rosters/ev_e`), { ...event, via: 'app', updatedAt: serverTimestamp() }));
  });

  it('只有管理員改得了移出名單，牧者改不了自己的', async () => {
    await put('mine', past(['youth']));
    const ref = (uid) => doc(as(uid), `churches/${C}/members/mine`);
    await put('office', { groups: ['roster-editors', 'calendar-editors'] });
    await put('leader', { leadTypes: ['youth'] });
    for (const pastorOff of [[], ['youth', 'sunday'], deleteField()]) {
      for (const uid of ['mine', 'office', 'leader']) await assertFails(updateDoc(ref(uid), { pastorOff }));
    }
    await assertFails(updateDoc(ref('mine'), { pastorOff: [], notificationPrefs: { muted: [] } }));
    await assertSucceeds(updateDoc(ref('mine'), { notificationPrefs: { muted: [] } }));
    await assertSucceeds(updateDoc(ref('boss'), { pastorOff: ['youth', 'sunday'] }));
    await assertSucceeds(updateDoc(ref('boss'), { pastorOff: [] }));
    await assertFails(updateDoc(ref('boss'), { pastorOff: ['nope'] }));
    await assertFails(updateDoc(ref('boss'), { pastorOff: 'youth' }));
  });

  it('沒有帳號的同工：管理員先設移出名單', async () => {
    const ref = (uid) => doc(as(uid), `churches/${C}/pendingMembers/p1`);
    await put('p-pastor', past([]));
    await assertSucceeds(updateDoc(ref('boss'), { identities: [{ kind: 'pastor' }], pastorOff: ['youth'] }));
    await assertFails(updateDoc(ref('boss'), { pastorOff: ['nope'] }));
    await assertFails(updateDoc(ref('boss'), { pastorOff: 'youth' }));
    await assertFails(updateDoc(ref('p-pastor'), { pastorOff: [] }));
    // 舊版 App 只寫 identities。
    await assertSucceeds(updateDoc(ref('boss'), { identities: [{ kind: 'pastor', services: ['sunday'] }] }));
  });

  it('舊版 App 的寫法照樣存得進去，不動移出名單', async () => {
    await put('old-app', past(['youth']));
    const ref = doc(as('boss'), `churches/${C}/members/old-app`);
    await assertSucceeds(updateDoc(ref, { role: 'staff', groups: ['roster-editors', 'calendar-editors', 'pastors'], identities: [{ kind: 'pastor' }, { kind: 'office' }], leadTypes: [] }));
    assert.deepEqual((await getDoc(ref)).get('pastorOff'), ['youth']);
    await assertSucceeds(updateDoc(ref, { groups: [], identities: [{ kind: 'pastor', services: ['sunday'] }], leadTypes: ['sunday'] }));
  });
});
