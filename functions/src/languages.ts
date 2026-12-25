// The languages the backend writes in, and everything it writes in each:
// pushes, the church page before the app starts, a new church's services.
// Matches AppLanguage in app/lib/core/languages.dart; terms per
// docs/i18n-glossary.md.

/** An AppLanguage tag, as users/{uid}.appLocale holds it. */
export type Language = 'zh-Hant' | 'zh-Hans' | 'en' | 'ja' | 'ko' | 'it' | 'de' | 'es' | 'pt-PT';

export const LANGUAGES: readonly Language[] = ['zh-Hant', 'zh-Hans', 'en', 'ja', 'ko', 'it', 'de', 'es', 'pt-PT'];

/**
 * The language for a BCP 47 tag the app speaks, as AppLanguage.of: Chinese
 * is Simplified when it says so, or comes from where Simplified is written
 * (China, Singapore, Malaysia) without saying Traditional; else Traditional.
 */
const speaks = (tag: string): Language | null => {
  const [primary, ...rest] = tag.toLowerCase().split(/[-_]/);
  if (primary === 'en' || primary === 'ja' || primary === 'ko' || primary === 'it' || primary === 'de' || primary === 'es') return primary;
  if (primary === 'pt') return 'pt-PT';
  // Cantonese (yue) is written as Chinese is.
  if (primary !== 'zh' && primary !== 'yue') return null;
  const script = rest.find((s) => s.length === 4);
  const region = rest.find((s) => s.length === 2);
  return script === 'hans' || (!script && ['cn', 'sg', 'my'].includes(region ?? '')) ? 'zh-Hans' : 'zh-Hant';
};

/**
 * The language to write to a person in, from the AppLanguage tag their
 * app says it shows (users/{uid}.appLocale, or sent with a call). No tag:
 * Traditional Chinese, the only language of apps from before there were
 * others. One these functions do not know yet (an app newer than them):
 * English, as the app falls back to.
 */
export function languageOf(tag: unknown): Language {
  if (typeof tag !== 'string' || !tag) return 'zh-Hant';
  return speaks(tag) ?? 'en';
}

/**
 * The language for a browser sending [acceptLanguage], as the app picks
 * one following the device (AppLanguage.resolve): the first on its list,
 * by weight, the app speaks, else English.
 */
export function browserLanguage(acceptLanguage: string | undefined): Language {
  const ranked = (acceptLanguage ?? '')
    .split(',')
    .map((part, i) => {
      const [tag, ...params] = part.trim().split(';');
      const weight = params.find((p) => /^\s*q=/i.test(p));
      // A weight that is not a number leaves the entry out.
      const q = weight === undefined ? 1 : Number(/^\s*q=([\d.]+)\s*$/i.exec(weight)?.[1] ?? NaN);
      return { tag: tag.trim(), q, i };
    })
    .filter((l) => l.tag && l.q > 0)
    .sort((a, b) => b.q - a.q || a.i - b.i);
  return ranked.map((l) => speaks(l.tag)).find((l) => l !== null) ?? 'en';
}

const ymd = (dateKey: string) => dateKey.split('-').map(Number);
const weekday = (dateKey: string) => {
  const [y, m, d] = ymd(dateKey);
  return new Date(Date.UTC(y, m - 1, d)).getUTCDay();
};

const ZH_WEEKDAYS = ['日', '一', '二', '三', '四', '五', '六'];
const EN_WEEKDAYS = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
const JA_WEEKDAYS = ['日', '月', '火', '水', '木', '金', '土'];
const KO_WEEKDAYS = ['일', '월', '화', '수', '목', '금', '토'];
const IT_WEEKDAYS = ['dom', 'lun', 'mar', 'mer', 'gio', 'ven', 'sab'];
const IT_MONTHS = ['gen', 'feb', 'mar', 'apr', 'mag', 'giu', 'lug', 'ago', 'set', 'ott', 'nov', 'dic'];
const IT_MONTH_NAMES = ['gennaio', 'febbraio', 'marzo', 'aprile', 'maggio', 'giugno', 'luglio', 'agosto', 'settembre', 'ottobre', 'novembre', 'dicembre'];
const DE_WEEKDAYS = ['So.', 'Mo.', 'Di.', 'Mi.', 'Do.', 'Fr.', 'Sa.'];
const DE_MONTHS = ['Jan.', 'Feb.', 'März', 'Apr.', 'Mai', 'Juni', 'Juli', 'Aug.', 'Sept.', 'Okt.', 'Nov.', 'Dez.'];
const DE_MONTH_NAMES = ['Januar', 'Februar', 'März', 'April', 'Mai', 'Juni', 'Juli', 'August', 'September', 'Oktober', 'November', 'Dezember'];
const ES_WEEKDAYS = ['dom', 'lun', 'mar', 'mié', 'jue', 'vie', 'sáb'];
const ES_MONTHS = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sept', 'oct', 'nov', 'dic'];
const ES_MONTH_NAMES = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];
const PT_WEEKDAYS = ['domingo', 'segunda', 'terça', 'quarta', 'quinta', 'sexta', 'sábado'];
const PT_MONTH_NAMES = ['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'];
const EN_MONTH_NAMES = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
const EN_MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/** A new church's services. Its name and duties are the church's own from then on. */
export interface NewService {
  id: string;
  name: string;
  weekday: number;
  enabled: boolean;
  duties: string[];
  events: { name: string; color: number }[];
}

/** Everything the backend writes in one language. */
export interface Words {
  /** A `YYYY-MM-DD` day as pushes say it: 10/18, Oct 18, 10月18日. */
  shortDate(dateKey: string): string;
  /** The day with its weekday: 10/18（週日）, Oct 18 (Sun), 10月18日(日). */
  dateWithWeekday(dateKey: string): string;

  /**
   * Evening reminders' titles (notifications.ts): a greeting by [name]
   * (null when the member has none), then what follows. The days are in
   * the body, one a line, so the title gives no dates.
   */
  weekReminder(name: string | null): string;
  tomorrowReminder(name: string | null): string;
  /** Of the duties [days] (2–14) days ahead. */
  daysAheadReminder(name: string | null, days: number): string;
  /** Someone's duties on one day; [name] is the service's or event's. */
  dutyLine(name: string, duties: string[]): string;
  /** The same as an event in their phone's calendar (calendarFeed.ts): the duties first, which a month's small boxes still show. */
  calendarEntry(name: string, duties: string[]): string;
  /** A duty given to 小組 [group], held as one of it (服事交給小組). */
  groupDuty(duty: string, group: string): string;
  /** [day] is dateWithWeekday's. */
  datedDutyLine(day: string, line: string): string;
  /** Between the days of a reminder: one a line, as the self-hosted reminders had them. */
  lineSeparator: string;

  /** Roster changes (rosterNewsPeople.ts). [day] is the short date and the service's name; put on and taken off read alike. */
  eventMoved(title: string, day: string): string;
  /** A ministry's new event, and its cancelling: written apart, not as one 異動. */
  eventAdded(title: string, day: string): string;
  eventCancelled(title: string, day: string): string;
  putOn(day: string, duties: string[]): string;
  takenOff(day: string, duties: string[]): string;
  /** [day] (date and service) has no meeting: the people who were on it. */
  noService(day: string): string;
  /** [day]'s meeting (date and service) moved to [to] (改到別天, #93; dateWithWeekday's): the people who were on it. */
  meetingMoved(day: string, to: string): string;
  /**
   * 安排服事's 通知同工 (rosterNewsPeople.ts): one push to a person for every
   * day of [service] they were put on ([on]) or taken off ([off]), each
   * line dutyLine's of a short date.
   */
  planned(service: string, on: string[], off: string[]): string;
  /**
   * 家人 (family.ts): [name] asked you into their family; and the pushes
   * and reminders above, about [who] in your family without an account.
   */
  familyAsked(name: string): string;
  familyPutOn(who: string, day: string, duties: string[]): string;
  familyTakenOff(who: string, day: string, duties: string[]): string;
  familyPlanned(who: string, service: string, on: string[], off: string[]): string;
  /**
   * One push for everything that changed for a person on the days held for
   * them (rosterNewsPeople.ts tellHeld): a line a day, [changeLine]'s of a
   * day (its short date and the service's name) and the duties put on
   * and taken off, or a line of its own (沒有聚會, moved).
   */
  rosterChanged(lines: string[]): string;
  familyRosterChanged(who: string, lines: string[]): string;
  changeLine(day: string, on: string[], off: string[]): string;
  /** A reminder's line ([line]) of [who]'s. */
  familyLine(who: string, line: string): string;

  /**
   * 服事表異動 to who oversees the day (rosterOversight.ts): [editors]
   * (none: nobody known) changed [day] (the short date and the service's
   * name), one [dutyChange] a line; one line alone follows the first.
   */
  rosterEdited(editors: string[], day: string, lines: string[]): string;
  /** One duty's change: [removed] for [added] (in and out: replaced), or only put on, or only taken off. */
  dutyChange(duty: string, added: string[], removed: string[]): string;
  /** A member left (triggers.ts) still on [days]: per service (or event), its name and the `YYYY-MM-DD`s. */
  memberLeftServing(name: string | null, days: [string, string[]][]): string;

  /** [count] people joined by invite (joinedPushes.ts), [names] those of them with one. */
  memberJoined(names: string[], count: number): string;
  /** A member left (triggers.ts); [name] is theirs, null when they had none. */
  memberLeft(name: string | null): string;
  /** To admins (claimAsks.ts): [name] says they are [pending], one of the 同工 without an account. */
  claimAsked(name: string, pending: string): string;

  /** To someone given [given] (triggers.ts): what they are now, one or several. */
  identityGiven(given: NamedIdentity[]): string;

  /** 申請加入 (joinRequests.ts): to admins, [name] asked to join (null when they have none), with what they wrote, if anything; to them, they were let in. */
  joinRequested(name: string | null, note: string): string;
  joinAllowed: string;

  /** To admins (calendar.ts): Google refused the church's calendar link, so it has to be connected again. */
  calendarLinkBroken: { title: string; body: string };
  /** To the admins (calendar.ts): the church's calendar was disconnected, as whoever connected it left the church; or, no admin any more, disconnected it. */
  calendarReleased: { title: string; body: string };
  calendarWithdrawn: { title: string; body: string };

  /** 人數統計 (attendance.ts): the title, and the body for [group]'s meeting on [day] (dateWithWeekday's). */
  attendanceTitle: string;
  attendanceBody(group: string, day: string): string;
  /** 人數統計: asked again, the next day or by 提醒 (#93). */
  attendanceAgainBody(group: string, day: string): string;
  /** 奉獻統計 (offering.ts): the title, and the body for [group]'s meeting on [day] (dateWithWeekday's), then asked again. */
  offeringTitle: string;
  offeringBody(group: string, day: string): string;
  offeringAgainBody(group: string, day: string): string;
  /** 通知同工填 (#91): the months `YYYY-MM` [from] to [to]. */
  askUnavailable(from: string, to: string): string;
  /**
   * 找人代／交換 (#92): [name] is who asked or answered, each day
   * dateWithWeekday's, [line] dutyLine's of the service and the duty.
   */
  coverAsked(name: string, day: string, line: string): string;
  swapAsked(name: string, theirDay: string, yourDay: string, line: string): string;
  swapDeclined(name: string, day: string, line: string): string;
  coverTaken(name: string, day: string, line: string): string;
  swapTaken(name: string, yourDay: string, line: string): string;
  takenBack(name: string, day: string, line: string): string;
  /** 交換 given back by [name]: [day] is who asked's again. */
  swapUndone(name: string, day: string, line: string): string;
  /** 找一位同工代: the one asked, [name], said 不方便, or gave it back: [day] is who asked's again. */
  coverDeclined(name: string, day: string, line: string): string;
  coverUndone(name: string, day: string, line: string): string;
  /** To the leads, either given back by [name]: [day] is [from]'s again. */
  backTo(name: string, day: string, line: string, from: string): string;
  /** To the leads: [name] undid the swap with [from], both days as they were. */
  swapBackTo(name: string, from: string): string;
  /** To the leads: who took whose, and a cover nobody took three days before. */
  covered(day: string, line: string, from: string, taker: string): string;
  swapped(line: string, from: string, fromDay: string, to: string, toDay: string): string;
  uncovered(day: string, line: string): string;
  /** To the leads and the others serving that day: [name] cannot serve and nobody on the list could be asked. */
  cannotServe(day: string, line: string, name: string): string;
  /** [cannotServe] with [days] left before the day, 0 on it; [asked] were asked to cover, 0 when nobody could be (#191). */
  cannotServeSoon(day: string, line: string, name: string, days: number, asked: number): string;

  /** The church page before the app starts (churchPage.ts). */
  appName: string;
  description: string;
  loading: string;
  inviteInvalid: string;
  inviteExpired: string;
  /** An invite link's preview in LINE and the like, as the app's invite message (inviteMessage) words it. */
  invited(church: string): string;

  /** 線上支持 on ECPay's page and in its back office (ItemName, TradeDesc): plain words, at most 200 characters (fundingEcpay.ts). */
  supportItem: string;

  /** A new church's services (church.ts). */
  newChurchServices: NewService[];

  /** Written in a duty's people for "nobody yet", as the app shows it (nobodyYet). */
  placeholder: string;
}

/** A 身分 as a push names it, with its services', 事工's or 小組's names; a 牧者 of the one kind has none. */
export type NamedIdentity =
  | { kind: 'admin' }
  | { kind: 'office' }
  | { kind: 'pastor'; of: string[] | null }
  | { kind: 'lead'; of: string }
  | { kind: 'smallGroupLead'; of: string };

/** [i] by [say]'s word for each kind. */
const naming = (say: { [K in NamedIdentity['kind']]: (i: Extract<NamedIdentity, { kind: K }>) => string }) => (i: NamedIdentity) =>
  (say[i.kind] as (i: NamedIdentity) => string)(i);

const sunday = (name: string, duties: string[], events: string[]): NewService => ({
  id: 'sunday',
  name,
  weekday: 7,
  enabled: true,
  duties,
  events: [
    { name: events[0], color: 0 },
    { name: events[1], color: 4 },
  ],
});

/** The months `YYYY-MM` [from] to [to], each as [month] says it; one when they are the same. */
const months = (from: string, to: string, month: (m: number) => string, joiner: string) =>
  from === to ? month(Number(from.slice(5))) : `${month(Number(from.slice(5)))}${joiner}${month(Number(to.slice(5)))}`;

const zhHant: Words = {
  shortDate: (k) => `${ymd(k)[1]}/${ymd(k)[2]}`,
  dateWithWeekday: (k) => `${zhHant.shortDate(k)}（週${ZH_WEEKDAYS[weekday(k)]}）`,
  weekReminder: (name) => `平安${name ? ` ${name}` : ''}，這週的服事`,
  tomorrowReminder: (name) => `平安${name ? ` ${name}` : ''}，明天的服事`,
  daysAheadReminder: (name, days) => `平安${name ? ` ${name}` : ''}，${days} 天後的服事`,
  dutyLine: (name, duties) => `${name} ${duties.join('、')}`,
  calendarEntry: (name, duties) => `${duties.join('、')} · ${name}`,
  groupDuty: (duty, group) => `${duty}（${group}）`,
  datedDutyLine: (day, line) => `${day}${line}`,
  lineSeparator: '\n',
  // A name the church typed sits in 「」: no space to judge between it and Chinese.
  eventMoved: (title, day) => `「${title}」改到 ${day}`,
  eventAdded: (title, day) => `新增了 ${day}「${title}」`,
  eventCancelled: (title, day) => `${day}「${title}」取消了`,
  putOn: (day, duties) => `你被排進 ${day}：${duties.join('、')}`,
  takenOff: (day, duties) => `你被移出 ${day}：${duties.join('、')}`,
  noService: (day) => `${day} 沒有聚會`,
  meetingMoved: (day, to) => `${day} 改到 ${to}`,
  planned: (service, on, off) => [`${service}的服事排好了`, ...on.map((l) => `排進 ${l}`), ...off.map((l) => `移出 ${l}`)].join('\n'),
  familyAsked: (name) => `「${name}」想加你為家人`,
  familyPutOn: (who, day, duties) => `「${who}」被排進 ${day}：${duties.join('、')}`,
  familyTakenOff: (who, day, duties) => `「${who}」被移出 ${day}：${duties.join('、')}`,
  familyPlanned: (who, service, on, off) => [`「${who}」的${service}服事排好了`, ...on.map((l) => `排進 ${l}`), ...off.map((l) => `移出 ${l}`)].join('\n'),
  rosterChanged: (lines) => [`你的服事有異動`, ...lines].join('\n'),
  familyRosterChanged: (who, lines) => [`「${who}」的服事有異動`, ...lines].join('\n'),
  changeLine: (day, on, off) =>
    `${day} ${[...(on.length ? [`排進${on.join('、')}`] : []), ...(off.length ? [`移出${off.join('、')}`] : [])].join('；')}`,
  familyLine: (who, line) => `${who}：${line}`,
  rosterEdited: (editors, day, lines) => {
    const head = editors.length ? `${editors.map((x) => `「${x}」`).join('、')}改了 ${day}` : `${day} 有異動`;
    return lines.length === 1 ? `${head}：${lines[0]}` : [head, ...lines].join('\n');
  },
  dutyChange: (duty, added, removed) => {
    const q = (xs: string[]) => xs.map((x) => `「${x}」`).join('、');
    if (added.length && removed.length) return `${duty}${q(removed)}→${q(added)}`;
    return added.length ? `${duty} 排進${q(added)}` : `${duty} 移出${q(removed)}`;
  },
  memberLeftServing: (name, days) =>
    `${name ? `「${name}」退出了教會` : '有人退出了教會'}，還排在 ${days.map(([s, ks]) => `${ks.map((k) => zhHant.shortDate(k)).join('、')} ${s}`).join('、')}`,
  memberJoined: (names, n) => {
    const named = names.map((x) => `「${x}」`).join('、');
    if (!names.length) return n > 1 ? `${n} 人加入了教會` : '有人加入了教會';
    return n > names.length ? `${named}等 ${n} 人加入了教會` : `${named}加入了教會`;
  },
  memberLeft: (name) => (name ? `「${name}」退出了教會` : '有人退出了教會'),
  claimAsked: (name, pending) => `「${name}」說自己是服事表上的「${pending}」`,
  identityGiven: (given) =>
    `你現在是${given
      .map(
        naming({
          admin: () => '管理員',
          office: () => '行政',
          pastor: ({ of }) => (of ? `${of.map((n) => `「${n}」`).join('、')}的牧者` : '牧者'),
          lead: ({ of }) => `「${of}」的負責人`,
          smallGroupLead: ({ of }) => `「${of}」的小組長`,
        }),
      )
      .join('、')}`,
  joinRequested: (name, note) => `${name ? `「${name}」申請加入教會` : '有人申請加入教會'}${note ? `：${note}` : ''}`,
  joinAllowed: '管理員允許你加入了，歡迎！',
  calendarLinkBroken: { title: 'Google 日曆連結已中斷', body: '點一下重新連結' },
  calendarReleased: { title: 'Google 日曆已中斷連接', body: '連接的人已離開教會，點一下重新連接' },
  calendarWithdrawn: { title: 'Google 日曆已中斷連接', body: '連接的人自己中斷了，點一下重新連接' },
  attendanceTitle: '填寫人數',
  attendanceBody: (group, day) => `「${group}」${day}的聚會有幾個人？`,
  attendanceAgainBody: (group, day) => `「${group}」${day}的聚會人數還沒填`,
  offeringTitle: '填寫奉獻',
  offeringBody: (group, day) => `「${group}」${day}的奉獻記了多少？`,
  offeringAgainBody: (group, day) => `「${group}」${day}的奉獻還沒填`,
  askUnavailable: (from, to) => `請填 ${months(from, to, (m) => `${m} 月`, '到 ')}不能服事的日子`,
  coverAsked: (name, day, line) => `「${name}」想請你代 ${day}${line}`,
  swapAsked: (name, theirDay, yourDay, line) => `「${name}」想用 ${theirDay}和你交換 ${yourDay}${line}`,
  swapDeclined: (name, day, line) => `「${name}」不方便和你交換 ${day}${line}`,
  coverTaken: (name, day, line) => `「${name}」接手了你 ${day}${line}`,
  swapTaken: (name, yourDay, line) => `「${name}」和你交換了，你改成 ${yourDay}${line}`,
  takenBack: (name, day, line) => `「${name}」取消了接手 ${day}${line}，還在找人`,
  swapUndone: (name, day, line) => `「${name}」取消了交換，${day}${line}還是你`,
  coverDeclined: (name, day, line) => `「${name}」不方便代 ${day}${line}`,
  coverUndone: (name, day, line) => `「${name}」取消了接手，${day}${line}還是你`,
  backTo: (name, day, line, from) => `「${name}」取消了接手，${day}${line}還是「${from}」`,
  swapBackTo: (name, from) => `「${name}」取消了和「${from}」的交換，兩天都換回原本的人`,
  covered: (day, line, from, taker) => `${day}${line}：「${from}」→「${taker}」`,
  swapped: (line, from, fromDay, to, toDay) => `${line}：「${from}」${fromDay}和「${to}」${toDay}交換了`,
  uncovered: (day, line) => `${day}${line}還沒人代`,
  cannotServe: (day, line, name) => `${day}${line}：「${name}」不行`,
  cannotServeSoon: (day, line, name, days, asked) =>
    `${day}${line}：「${name}」不行，${days === 0 ? '就在今天' : `只剩 ${days} 天`}${asked === 0 ? '' : `，已請 ${asked} 位同工代`}`,
  appName: '馬大別忙',
  supportItem: '支持馬大別忙的雲端費用',
  description:
    '馬大！馬大！你為許多的事思慮煩擾，但是不可少的只有一件；馬利亞已經選擇那上好的福分，是不能奪去的。（路加福音 10:41–42）',
  loading: '載入中…',
  // The app's errInviteInvalid and errInviteExpired (app/lib/l10n/app_zh.arb), word for word.
  inviteInvalid: '找不到這個邀請，請向管理員要新的邀請',
  inviteExpired: '這個邀請過期了，請向管理員要新的邀請',
  invited: (church) => `邀請你加入〈${church}〉`,
  placeholder: '待定',
  newChurchServices: [sunday('主日崇拜', ['司會', '敬拜', '司琴', '音控', '投影', '招待'], ['聖餐', '浸禮'])],
};

const zhHans: Words = {
  shortDate: zhHant.shortDate,
  dateWithWeekday: (k) => `${zhHans.shortDate(k)}（周${ZH_WEEKDAYS[weekday(k)]}）`,
  weekReminder: (name) => `平安${name ? ` ${name}` : ''}，这周的服事`,
  tomorrowReminder: (name) => `平安${name ? ` ${name}` : ''}，明天的服事`,
  daysAheadReminder: (name, days) => `平安${name ? ` ${name}` : ''}，${days} 天后的服事`,
  dutyLine: zhHant.dutyLine,
  calendarEntry: zhHant.calendarEntry,
  groupDuty: zhHant.groupDuty,
  datedDutyLine: zhHant.datedDutyLine,
  lineSeparator: '\n',
  eventMoved: (title, day) => `“${title}”改到 ${day}`,
  eventAdded: (title, day) => `新增了 ${day}“${title}”`,
  eventCancelled: (title, day) => `${day}“${title}”取消了`,
  putOn: (day, duties) => `你被排入 ${day}：${duties.join('、')}`,
  takenOff: (day, duties) => `你被移出 ${day}：${duties.join('、')}`,
  noService: (day) => `${day} 没有聚会`,
  meetingMoved: (day, to) => `${day} 改到 ${to}`,
  planned: (service, on, off) => [`${service}的服事排好了`, ...on.map((l) => `排入 ${l}`), ...off.map((l) => `移出 ${l}`)].join('\n'),
  familyAsked: (name) => `“${name}”想加你为家人`,
  familyPutOn: (who, day, duties) => `“${who}”被排入 ${day}：${duties.join('、')}`,
  familyTakenOff: (who, day, duties) => `“${who}”被移出 ${day}：${duties.join('、')}`,
  familyPlanned: (who, service, on, off) => [`“${who}”的${service}服事排好了`, ...on.map((l) => `排入 ${l}`), ...off.map((l) => `移出 ${l}`)].join('\n'),
  rosterChanged: (lines) => [`你的服事有变动`, ...lines].join('\n'),
  familyRosterChanged: (who, lines) => [`“${who}”的服事有变动`, ...lines].join('\n'),
  changeLine: (day, on, off) =>
    `${day} ${[...(on.length ? [`排入${on.join('、')}`] : []), ...(off.length ? [`移出${off.join('、')}`] : [])].join('；')}`,
  familyLine: (who, line) => `${who}：${line}`,
  rosterEdited: (editors, day, lines) => {
    const head = editors.length ? `${editors.map((x) => `“${x}”`).join('、')}改了 ${day}` : `${day} 有变动`;
    return lines.length === 1 ? `${head}：${lines[0]}` : [head, ...lines].join('\n');
  },
  dutyChange: (duty, added, removed) => {
    const q = (xs: string[]) => xs.map((x) => `“${x}”`).join('、');
    if (added.length && removed.length) return `${duty}${q(removed)}→${q(added)}`;
    return added.length ? `${duty} 排入${q(added)}` : `${duty} 移出${q(removed)}`;
  },
  memberLeftServing: (name, days) =>
    `${name ? `“${name}”退出了教会` : '有人退出了教会'}，还排在 ${days.map(([s, ks]) => `${ks.map((k) => zhHans.shortDate(k)).join('、')} ${s}`).join('、')}`,
  memberJoined: (names, n) => {
    const named = names.map((x) => `“${x}”`).join('、');
    if (!names.length) return n > 1 ? `${n} 人加入了教会` : '有人加入了教会';
    return n > names.length ? `${named}等 ${n} 人加入了教会` : `${named}加入了教会`;
  },
  memberLeft: (name) => (name ? `“${name}”退出了教会` : '有人退出了教会'),
  claimAsked: (name, pending) => `“${name}”说自己是服事表上的“${pending}”`,
  identityGiven: (given) =>
    `你现在是${given
      .map(
        naming({
          admin: () => '管理员',
          office: () => '行政',
          pastor: ({ of }) => (of ? `${of.map((n) => `“${n}”`).join('、')}的牧者` : '牧者'),
          lead: ({ of }) => `“${of}”的负责人`,
          smallGroupLead: ({ of }) => `“${of}”的小组长`,
        }),
      )
      .join('、')}`,
  joinRequested: (name, note) => `${name ? `“${name}”申请加入教会` : '有人申请加入教会'}${note ? `：${note}` : ''}`,
  joinAllowed: '管理员允许你加入了，欢迎！',
  calendarLinkBroken: { title: 'Google 日历连接已中断', body: '点一下重新连接' },
  calendarReleased: { title: 'Google 日历已断开连接', body: '连接的人已离开教会，点一下重新连接' },
  calendarWithdrawn: { title: 'Google 日历已断开连接', body: '连接的人自己断开了，点一下重新连接' },
  attendanceTitle: '填写人数',
  attendanceBody: (group, day) => `“${group}”${day}的聚会有几个人？`,
  attendanceAgainBody: (group, day) => `“${group}”${day}的聚会人数还没填`,
  offeringTitle: '填写奉献',
  offeringBody: (group, day) => `“${group}”${day}的奉献记了多少？`,
  offeringAgainBody: (group, day) => `“${group}”${day}的奉献还没填`,
  askUnavailable: (from, to) => `请填 ${months(from, to, (m) => `${m} 月`, '到 ')}不能服事的日子`,
  coverAsked: (name, day, line) => `“${name}”想请你代 ${day}${line}`,
  swapAsked: (name, theirDay, yourDay, line) => `“${name}”想用 ${theirDay}和你交换 ${yourDay}${line}`,
  swapDeclined: (name, day, line) => `“${name}”不方便和你交换 ${day}${line}`,
  coverTaken: (name, day, line) => `“${name}”接手了你 ${day}${line}`,
  swapTaken: (name, yourDay, line) => `“${name}”和你交换了，你改成 ${yourDay}${line}`,
  takenBack: (name, day, line) => `“${name}”取消了接手 ${day}${line}，还在找人`,
  swapUndone: (name, day, line) => `“${name}”取消了交换，${day}${line}还是你`,
  coverDeclined: (name, day, line) => `“${name}”不方便代 ${day}${line}`,
  coverUndone: (name, day, line) => `“${name}”取消了接手，${day}${line}还是你`,
  backTo: (name, day, line, from) => `“${name}”取消了接手，${day}${line}还是“${from}”`,
  swapBackTo: (name, from) => `“${name}”取消了和“${from}”的交换，两天都换回原本的人`,
  covered: (day, line, from, taker) => `${day}${line}：“${from}”→“${taker}”`,
  swapped: (line, from, fromDay, to, toDay) => `${line}：“${from}”${fromDay}和“${to}”${toDay}交换了`,
  uncovered: (day, line) => `${day}${line}还没人代`,
  cannotServe: (day, line, name) => `${day}${line}：“${name}”不行`,
  cannotServeSoon: (day, line, name, days, asked) =>
    `${day}${line}：“${name}”不行，${days === 0 ? '就在今天' : `只剩 ${days} 天`}${asked === 0 ? '' : `，已请 ${asked} 位同工代`}`,
  appName: '马大别忙',
  supportItem: '支持马大别忙的云端费用',
  description:
    '马大！马大！你为许多的事思虑烦扰，但是不可少的只有一件；马利亚已经选择那上好的福分，是不能夺去的。（路加福音 10:41–42）',
  loading: '加载中…',
  // app/lib/l10n/app_zh_Hans.arb's.
  inviteInvalid: '找不到这个邀请，请向管理员要新的邀请',
  inviteExpired: '这个邀请已过期，请向管理员要新的邀请',
  invited: (church) => `邀请你加入“${church}”`,
  placeholder: '待定',
  newChurchServices: [sunday('主日崇拜', ['领会', '敬拜主领', '司琴', '音控', '投影', '招待'], ['圣餐', '浸礼'])],
};

const en: Words = {
  shortDate: (k) => `${EN_MONTHS[ymd(k)[1] - 1]} ${ymd(k)[2]}`,
  dateWithWeekday: (k) => `${en.shortDate(k)} (${EN_WEEKDAYS[weekday(k)]})`,
  weekReminder: (name) => (name ? `Hi ${name}, your serving this week` : 'Your serving this week'),
  tomorrowReminder: (name) => (name ? `Hi ${name}, your serving tomorrow` : 'Your serving tomorrow'),
  daysAheadReminder: (name, days) => (name ? `Hi ${name}, your serving in ${days} days` : `Your serving in ${days} days`),
  dutyLine: (name, duties) => `${name}: ${duties.join(', ')}`,
  calendarEntry: (name, duties) => `${duties.join(', ')} · ${name}`,
  groupDuty: (duty, group) => `${duty} (${group})`,
  datedDutyLine: (day, line) => `${day} ${line}`,
  lineSeparator: '\n',
  eventMoved: (title, day) => `${title} moved to ${day}`,
  eventAdded: (title, day) => `New event: ${title}, ${day}`,
  eventCancelled: (title, day) => `${title} on ${day} was canceled`,
  putOn: (day, duties) => `You’re on ${day}: ${duties.join(', ')}`,
  takenOff: (day, duties) => `You’re no longer on ${day}: ${duties.join(', ')}`,
  noService: (day) => `No service on ${day}`,
  meetingMoved: (day, to) => `${day} moved to ${to}`,
  planned: (service, on, off) => [`${service}: your serving is arranged`, ...on.map((l) => `On ${l}`), ...off.map((l) => `Off ${l}`)].join('\n'),
  familyAsked: (name) => `${name} wants to add you as family`,
  familyPutOn: (who, day, duties) => `${who} is on ${day}: ${duties.join(', ')}`,
  familyTakenOff: (who, day, duties) => `${who} is no longer on ${day}: ${duties.join(', ')}`,
  familyPlanned: (who, service, on, off) => [`${service}: ${who}’s serving is arranged`, ...on.map((l) => `On ${l}`), ...off.map((l) => `Off ${l}`)].join('\n'),
  rosterChanged: (lines) => [`Your serving changed`, ...lines].join('\n'),
  familyRosterChanged: (who, lines) => [`${who}’s serving changed`, ...lines].join('\n'),
  changeLine: (day, on, off) =>
    `${day}: ${[...(on.length ? [`On ${on.join(', ')}`] : []), ...(off.length ? [`Off ${off.join(', ')}`] : [])].join('; ')}`,
  familyLine: (who, line) => `${who}: ${line}`,
  rosterEdited: (editors, day, lines) => {
    const head = editors.length ? `${editors.join(', ')} changed ${day}` : `${day} changed`;
    return lines.length === 1 ? `${head}: ${lines[0]}` : [head, ...lines].join('\n');
  },
  dutyChange: (duty, added, removed) => {
    if (added.length && removed.length) return `${duty}: ${removed.join(', ')} → ${added.join(', ')}`;
    return added.length ? `${duty}: added ${added.join(', ')}` : `${duty}: removed ${removed.join(', ')}`;
  },
  memberLeftServing: (name, days) =>
    `${name ?? 'Someone'} left the church, still on ${days.map(([s, ks]) => `${ks.map((k) => en.shortDate(k)).join(', ')} ${s}`).join('; ')}`,
  memberJoined: (names, n) => {
    const more = n - names.length;
    if (!names.length) return n > 1 ? `${n} people joined the church` : 'Someone joined the church';
    if (more > 0) return `${names.join(', ')} and ${more} ${more === 1 ? 'other' : 'others'} joined the church`;
    const listed = names.length === 1 ? names[0] : `${names.slice(0, -1).join(', ')} and ${names[names.length - 1]}`;
    return `${listed} joined the church`;
  },
  memberLeft: (name) => `${name ?? 'Someone'} left the church`,
  claimAsked: (name, pending) => `${name} says they are “${pending}” on the schedule`,
  // As the app labels each 身分 (identityLabel).
  identityGiven: (given) =>
    `${given.length > 1 ? 'New roles' : 'New role'}: ${given
      .map(
        naming({
          admin: () => 'Admin',
          office: () => 'Office',
          pastor: ({ of }) => (of ? `Pastor · ${of.join(', ')}` : 'Pastor'),
          lead: ({ of }) => `${of} lead`,
          smallGroupLead: ({ of }) => `${of} small group leader`,
        }),
      )
      .join('; ')}`,
  joinRequested: (name, note) => `${name ?? 'Someone'} asked to join the church${note ? `: ${note}` : ''}`,
  joinAllowed: 'An admin let you in. Welcome!',
  calendarLinkBroken: { title: 'Google Calendar link lost', body: 'Tap to reconnect' },
  calendarReleased: { title: 'Google Calendar disconnected', body: 'The person who connected it left the church. Tap to reconnect' },
  calendarWithdrawn: { title: 'Google Calendar disconnected', body: 'The person who connected it has disconnected it. Tap to reconnect' },
  attendanceTitle: 'Attendance',
  attendanceBody: (group, day) => `How many came to ${group} on ${day}?`,
  attendanceAgainBody: (group, day) => `${group} on ${day} has no attendance yet`,
  offeringTitle: 'Offering',
  offeringBody: (group, day) => `How much was the offering for ${group} on ${day}?`,
  offeringAgainBody: (group, day) => `${group} on ${day} has no offering recorded yet`,
  askUnavailable: (from, to) => `Please mark the days you can't serve in ${months(from, to, (m) => EN_MONTH_NAMES[m - 1], '–')}`,
  coverAsked: (name, day, line) => `${name} asks you to cover ${line} on ${day}`,
  swapAsked: (name, theirDay, yourDay, line) => `${name} asks to swap ${line}: their ${theirDay} for your ${yourDay}`,
  swapDeclined: (name, day, line) => `${name} can't swap ${line} on ${day}`,
  coverTaken: (name, day, line) => `${name} is covering your ${line} on ${day}`,
  swapTaken: (name, yourDay, line) => `${name} swapped with you: you now have ${line} on ${yourDay}`,
  takenBack: (name, day, line) => `${name} can no longer cover ${line} on ${day}; still looking`,
  swapUndone: (name, day, line) => `${name} called off the swap; ${line} on ${day} is yours again`,
  coverDeclined: (name, day, line) => `${name} can't cover ${line} on ${day}`,
  coverUndone: (name, day, line) => `${name} can no longer cover ${line} on ${day}; it's yours again`,
  backTo: (name, day, line, from) => `${name} called it off; ${line} on ${day} is ${from}'s again`,
  swapBackTo: (name, from) => `${name} called off the swap with ${from}; both days are as they were`,
  covered: (day, line, from, taker) => `${line} on ${day}: ${from} → ${taker}`,
  swapped: (line, from, fromDay, to, toDay) => `${line}: ${from} (${fromDay}) and ${to} (${toDay}) swapped`,
  uncovered: (day, line) => `Nobody has covered ${line} on ${day} yet`,
  cannotServe: (day, line, name) => `${line} on ${day}: ${name} can't make it`,
  cannotServeSoon: (day, line, name, days, asked) =>
    `${line} on ${day}: ${name} can't make it, ${days === 0 ? "and it's today" : `only ${days} ${days === 1 ? 'day' : 'days'} left`}${asked === 0 ? '' : `; asked ${asked} team ${asked === 1 ? 'member' : 'members'} to cover`}`,
  appName: 'Martha, sit',
  supportItem: 'Support for the server costs of Martha, sit',
  description:
    '“Martha, Martha,” the Lord answered, “you are worried and upset about many things, but few things are needed—or indeed only one. Mary has chosen what is better, and it will not be taken away from her.” (Luke 10:41–42)',
  loading: 'Loading…',
  // app/lib/l10n/app_en.arb's.
  inviteInvalid: 'Couldn’t find this invite. Ask an admin for a new one.',
  inviteExpired: 'This invite has expired. Ask an admin for a new one.',
  invited: (church) => `You’re invited to join ${church}`,
  placeholder: 'TBD',
  newChurchServices: [sunday('Sunday Service', ['Host', 'Worship Leader', 'Piano', 'Sound', 'Slides', 'Usher'], ['Communion', 'Baptism'])],
};

// CLDR's MMMd and MMMEd, as the app shows them.
const ja: Words = {
  shortDate: (k) => `${ymd(k)[1]}月${ymd(k)[2]}日`,
  dateWithWeekday: (k) => `${ja.shortDate(k)}(${JA_WEEKDAYS[weekday(k)]})`,
  weekReminder: (name) => (name ? `${name}さん、今週の奉仕` : '今週の奉仕'),
  tomorrowReminder: (name) => (name ? `${name}さん、明日の奉仕` : '明日の奉仕'),
  daysAheadReminder: (name, days) => (name ? `${name}さん、${days}日後の奉仕` : `${days}日後の奉仕`),
  dutyLine: zhHant.dutyLine,
  calendarEntry: zhHant.calendarEntry,
  groupDuty: zhHant.groupDuty,
  datedDutyLine: (day, line) => `${day} ${line}`,
  lineSeparator: '\n',
  eventMoved: (title, day) => `${title}の日程が${day}に変更されました`,
  eventAdded: (title, day) => `${day}に「${title}」が追加されました`,
  eventCancelled: (title, day) => `${day}の「${title}」は中止になりました`,
  putOn: (day, duties) => `${day}の担当になりました：${duties.join('、')}`,
  takenOff: (day, duties) => `${day}の担当から外れました：${duties.join('、')}`,
  noService: (day) => `${day}は集会なしになりました`,
  meetingMoved: (day, to) => `${day}は${to}に変更されました`,
  planned: (service, on, off) => [`${service}の奉仕が決まりました`, ...on.map((l) => `担当 ${l}`), ...off.map((l) => `解除 ${l}`)].join('\n'),
  familyAsked: (name) => `${name}さんが家族に追加したいと言っています`,
  familyPutOn: (who, day, duties) => `${who}さんが${day}の担当になりました：${duties.join('、')}`,
  familyTakenOff: (who, day, duties) => `${who}さんが${day}の担当から外れました：${duties.join('、')}`,
  familyPlanned: (who, service, on, off) => [`${who}さんの${service}の奉仕が決まりました`, ...on.map((l) => `担当 ${l}`), ...off.map((l) => `解除 ${l}`)].join('\n'),
  rosterChanged: (lines) => [`奉仕に変更があります`, ...lines].join('\n'),
  familyRosterChanged: (who, lines) => [`${who}さんの奉仕に変更があります`, ...lines].join('\n'),
  changeLine: (day, on, off) =>
    `${day} ${[...(on.length ? [`担当 ${on.join('、')}`] : []), ...(off.length ? [`解除 ${off.join('；')}`] : [])].join('；')}`,
  familyLine: (who, line) => `${who}：${line}`,
  rosterEdited: (editors, day, lines) => {
    const head = editors.length ? `${editors.join('、')}が${day}を変更しました` : `${day}が変更されました`;
    return lines.length === 1 ? `${head}：${lines[0]}` : [head, ...lines].join('\n');
  },
  dutyChange: (duty, added, removed) => {
    if (added.length && removed.length) return `${duty}：${removed.join('、')} → ${added.join('、')}`;
    return added.length ? `${duty}：${added.join('、')}を追加` : `${duty}：${removed.join('、')}を解除`;
  },
  memberLeftServing: (name, days) =>
    `${name ?? 'メンバー'}が教会を退出しました。${days.map(([s, ks]) => `${ks.map((k) => ja.shortDate(k)).join('、')}の${s}`).join('、')}に担当が残っています`,
  memberJoined: (names, n) => {
    const more = n - names.length;
    if (!names.length) return n > 1 ? `${n}人が教会に参加しました` : 'メンバーが教会に参加しました';
    return more > 0 ? `${names.join('、')}ほか${more}人が教会に参加しました` : `${names.join('、')}が教会に参加しました`;
  },
  memberLeft: (name) => `${name ?? 'メンバー'}が教会を退出しました`,
  claimAsked: (name, pending) => `${name}さんが、奉仕表の「${pending}」は自分だと言っています`,
  identityGiven: (given) =>
    `${given
      .map(
        naming({
          admin: () => '管理者',
          office: () => '事務',
          pastor: ({ of }) => (of ? `${of.map((n) => `「${n}」`).join('、')}の牧師` : '牧師'),
          lead: ({ of }) => `「${of}」のリーダー`,
          smallGroupLead: ({ of }) => `「${of}」の小グループリーダー`,
        }),
      )
      .join('、')}になりました`,
  joinRequested: (name, note) => `${name ?? 'どなたか'}が教会への参加を申請しました${note ? `：${note}` : ''}`,
  joinAllowed: '管理者が参加を承認しました。ようこそ！',
  calendarLinkBroken: { title: 'Googleカレンダーの連携が切れました', body: 'タップして再連携' },
  calendarReleased: { title: 'Googleカレンダーの接続が解除されました', body: '接続した人が教会を退出しました。タップして再接続' },
  calendarWithdrawn: { title: 'Googleカレンダーの接続が解除されました', body: '接続した人が接続を解除しました。タップして再接続' },
  attendanceTitle: '人数を記録',
  attendanceBody: (group, day) => `${day}の「${group}」には何人集まりましたか？`,
  attendanceAgainBody: (group, day) => `${day}の「${group}」の人数がまだ記録されていません`,
  offeringTitle: '献金を入力',
  offeringBody: (group, day) => `${day}の「${group}」の献金額を記録してください`,
  offeringAgainBody: (group, day) => `${day}の「${group}」の献金がまだ記録されていません`,
  askUnavailable: (from, to) => `${months(from, to, (m) => `${m}月`, '〜')}で奉仕できない日を入力してください`,
  coverAsked: (name, day, line) => `${name}さんから${day}の${line}の代わりを頼まれています`,
  swapAsked: (name, theirDay, yourDay, line) => `${name}さんが${line}の交換を希望しています：${name}さんの${theirDay}とあなたの${yourDay}`,
  swapDeclined: (name, day, line) => `${name}さんは${day}の${line}の交換ができません`,
  coverTaken: (name, day, line) => `${name}さんが${day}の${line}を代わってくれます`,
  swapTaken: (name, yourDay, line) => `${name}さんと交換しました。あなたは${yourDay}の${line}になりました。`,
  takenBack: (name, day, line) => `${name}さんが${day}の${line}の代わりを取り消しました。引き続き探しています。`,
  swapUndone: (name, day, line) => `${name}さんが交換を取り消しました。${day}の${line}はあなたのままです。`,
  coverDeclined: (name, day, line) => `${name}さんは${day}の${line}の代わりができません`,
  coverUndone: (name, day, line) => `${name}さんが代わりを取り消しました。${day}の${line}はあなたのままです。`,
  backTo: (name, day, line, from) => `${name}さんが取り消しました。${day}の${line}は${from}さんのままです。`,
  swapBackTo: (name, from) => `${name}さんが${from}さんとの交換を取り消しました。どちらの日も元のままです。`,
  covered: (day, line, from, taker) => `${day}の${line}：${from} → ${taker}`,
  swapped: (line, from, fromDay, to, toDay) => `${line}：${from}（${fromDay}）と${to}（${toDay}）が交換しました`,
  uncovered: (day, line) => `${day}の${line}はまだ代わりが見つかっていません`,
  cannotServe: (day, line, name) => `${day}の${line}：${name}さんは都合がつきません`,
  cannotServeSoon: (day, line, name, days, asked) =>
    `${day}の${line}：${name}さんは都合がつきません。${days === 0 ? '今日の奉仕です' : `あと${days}日です`}。${asked === 0 ? '' : `${asked}人のメンバーに代わりを頼みました。`}`,
  appName: 'マルタ、ひと休み',
  supportItem: 'Martha, sit サーバー費用の応援',
  description: '「マルタ、マルタ、あなたは多くのことに思い悩み、心を乱している。しかし、必要なことはただ一つだけである。マリアは良い方を選んだ。それを取り上げてはならない。」（ルカによる福音書 10:41–42）',
  loading: '読み込み中…',
  // app/lib/l10n/app_ja.arb's.
  inviteInvalid: 'この招待が見つかりません。管理者に新しい招待をもらってください。',
  inviteExpired: 'この招待は期限切れです。管理者に新しい招待をもらってください。',
  invited: (church) => `「${church}」へのご招待です`,
  placeholder: '未定',
  newChurchServices: [sunday('主日礼拝', ['司会', '賛美リード', '奏楽', '音響', 'スライド', '受付'], ['聖餐式', '洗礼式'])],
};

const ko: Words = {
  shortDate: (k) => `${ymd(k)[1]}월 ${ymd(k)[2]}일`,
  dateWithWeekday: (k) => `${ko.shortDate(k)} (${KO_WEEKDAYS[weekday(k)]})`,
  weekReminder: (name) => (name ? `${name} 님, 이번 주 봉사` : '이번 주 봉사'),
  tomorrowReminder: (name) => (name ? `${name} 님, 내일 봉사` : '내일 봉사'),
  daysAheadReminder: (name, days) => (name ? `${name} 님, ${days}일 후 봉사` : `${days}일 후 봉사`),
  dutyLine: en.dutyLine,
  calendarEntry: en.calendarEntry,
  groupDuty: en.groupDuty,
  datedDutyLine: (day, line) => `${day} ${line}`,
  lineSeparator: '\n',
  eventMoved: (title, day) => `${title} 일정 변경: ${day}`,
  eventAdded: (title, day) => `${day} “${title}” 일정이 추가됐어요`,
  eventCancelled: (title, day) => `${day} “${title}” 일정이 취소됐어요`,
  putOn: (day, duties) => `${day} 봉사에 배정됐어요: ${duties.join(', ')}`,
  takenOff: (day, duties) => `${day} 봉사에서 빠졌어요: ${duties.join(', ')}`,
  noService: (day) => `${day} 모임이 없어요`,
  meetingMoved: (day, to) => `${day} 일정 변경: ${to}`,
  planned: (service, on, off) => [`${service} 봉사가 정해졌어요`, ...on.map((l) => `배정 ${l}`), ...off.map((l) => `제외 ${l}`)].join('\n'),
  familyAsked: (name) => `${name} 님이 가족으로 추가하려고 해요`,
  familyPutOn: (who, day, duties) => `${who} 님이 ${day} 봉사에 배정됐어요: ${duties.join(', ')}`,
  familyTakenOff: (who, day, duties) => `${who} 님이 ${day} 봉사에서 빠졌어요: ${duties.join(', ')}`,
  familyPlanned: (who, service, on, off) => [`${who} 님의 ${service} 봉사가 정해졌어요`, ...on.map((l) => `배정 ${l}`), ...off.map((l) => `제외 ${l}`)].join('\n'),
  rosterChanged: (lines) => [`봉사가 변경됐어요`, ...lines].join('\n'),
  familyRosterChanged: (who, lines) => [`${who} 님의 봉사가 변경됐어요`, ...lines].join('\n'),
  changeLine: (day, on, off) =>
    `${day} ${[...(on.length ? [`배정 ${on.join(', ')}`] : []), ...(off.length ? [`제외 ${off.join('; ')}`] : [])].join('; ')}`,
  familyLine: (who, line) => `${who}: ${line}`,
  rosterEdited: (editors, day, lines) => {
    const head = editors.length ? `${editors.join(', ')} 님이 ${day}을(를) 바꿨어요` : `${day}이(가) 바뀌었어요`;
    return lines.length === 1 ? `${head}: ${lines[0]}` : [head, ...lines].join('\n');
  },
  dutyChange: (duty, added, removed) => {
    if (added.length && removed.length) return `${duty}: ${removed.join(', ')} → ${added.join(', ')}`;
    return added.length ? `${duty}: ${added.join(', ')} 배정` : `${duty}: ${removed.join(', ')} 제외`;
  },
  memberLeftServing: (name, days) =>
    `${name ? `${name} 님이 교회를 나갔어요` : '멤버 한 명이 교회를 나갔어요'}. ${days.map(([s, ks]) => `${ks.map((k) => ko.shortDate(k)).join(', ')} ${s}`).join(', ')}에 아직 배정돼 있어요`,
  memberJoined: (names, n) => {
    const more = n - names.length;
    const listed = names.map((x) => `${x} 님`).join(', ');
    if (!names.length) return n > 1 ? `${n}명이 교회에 들어왔어요` : '멤버 한 명이 교회에 들어왔어요';
    return more > 0 ? `${listed} 외 ${more}명이 교회에 들어왔어요` : `${listed}이 교회에 들어왔어요`;
  },
  memberLeft: (name) => (name ? `${name} 님이 교회를 나갔어요` : '멤버 한 명이 교회를 나갔어요'),
  claimAsked: (name, pending) => `${name} 님이 봉사표의 ‘${pending}’ 님이 본인이라고 해요`,
  identityGiven: (given) =>
    `이제 ${given
      .map(
        naming({
          admin: () => '관리자',
          office: () => '행정',
          pastor: ({ of }) => (of ? `${of.join('·')} 목회자` : '목회자'),
          lead: ({ of }) => `${of} 리더`,
          smallGroupLead: ({ of }) => `${of} 소그룹 리더`,
        }),
      )
      .join(', ')} 역할을 맡았어요`,
  joinRequested: (name, note) =>
    `${name ? `${name} 님이 교회 가입을 신청했어요` : '누군가 교회 가입을 신청했어요'}${note ? `: ${note}` : ''}`,
  joinAllowed: '관리자가 가입을 승인했어요. 환영해요!',
  calendarLinkBroken: { title: 'Google 캘린더 연결이 끊어졌어요', body: '탭해서 다시 연결' },
  calendarReleased: { title: 'Google 캘린더 연결이 해제됐어요', body: '연결한 사람이 교회를 나갔어요. 탭해서 다시 연결' },
  calendarWithdrawn: { title: 'Google 캘린더 연결이 해제됐어요', body: '연결한 사람이 연결을 해제했어요. 탭해서 다시 연결' },
  attendanceTitle: '인원 기록하기',
  attendanceBody: (group, day) => `${day} ${group}에 몇 명이 모였나요?`,
  attendanceAgainBody: (group, day) => `${day} ${group}의 인원이 아직 기록되지 않았어요`,
  offeringTitle: '헌금 입력하기',
  offeringBody: (group, day) => `${day} ${group}의 헌금은 얼마였나요?`,
  offeringAgainBody: (group, day) => `${day} ${group}의 헌금이 아직 기록되지 않았어요`,
  askUnavailable: (from, to) => `${months(from, to, (m) => `${m}월`, '~')} 중 봉사할 수 없는 날을 입력해 주세요`,
  coverAsked: (name, day, line) => `${name} 님이 ${day} ${line} 대신 봉사를 부탁했어요`,
  swapAsked: (name, theirDay, yourDay, line) => `${name} 님이 ${line} 교환을 원해요: ${name} 님의 ${theirDay} ↔ 내 ${yourDay}`,
  swapDeclined: (name, day, line) => `${name} 님은 ${day} ${line} 교환이 어려워요`,
  coverTaken: (name, day, line) => `${name} 님이 ${day} ${line}을(를) 대신해 줘요`,
  swapTaken: (name, yourDay, line) => `${name} 님과 교환했어요. 이제 ${yourDay} ${line}이에요.`,
  takenBack: (name, day, line) => `${name} 님이 ${day} ${line} 대신 봉사를 취소했어요. 다시 찾는 중이에요.`,
  swapUndone: (name, day, line) => `${name} 님이 교환을 취소했어요. ${day} ${line}은(는) 그대로 내 차례예요.`,
  coverDeclined: (name, day, line) => `${name} 님은 ${day} ${line} 대신 봉사가 어려워요`,
  coverUndone: (name, day, line) => `${name} 님이 대신 봉사를 취소했어요. ${day} ${line}은(는) 그대로 내 차례예요.`,
  backTo: (name, day, line, from) => `${name} 님이 취소했어요. ${day} ${line}은(는) 그대로 ${from} 님 차례예요.`,
  swapBackTo: (name, from) => `${name} 님이 ${from} 님과의 교환을 취소했어요. 두 날 모두 원래대로예요.`,
  covered: (day, line, from, taker) => `${day} ${line}: ${from} → ${taker}`,
  swapped: (line, from, fromDay, to, toDay) => `${line}: ${from}(${fromDay})와 ${to}(${toDay})가 교환했어요`,
  uncovered: (day, line) => `${day} ${line}은(는) 아직 대신할 사람이 없어요`,
  cannotServe: (day, line, name) => `${day} ${line}: ${name} 님이 못 하게 됐어요`,
  cannotServeSoon: (day, line, name, days, asked) =>
    `${day} ${line}: ${name} 님이 못 하게 됐어요. ${days === 0 ? '바로 오늘이에요' : `${days}일 남았어요`}.${asked === 0 ? '' : ` 멤버 ${asked}명에게 대신 봉사를 부탁했어요.`}`,
  appName: '마르다의 쉼표',
  supportItem: '마르다의 쉼표 서버 비용 후원',
  description: '마르다야 마르다야 네가 많은 일로 염려하고 근심하나 몇 가지만 하든지 혹은 한 가지만이라도 족하니라 마리아는 이 좋은 편을 택하였으니 빼앗기지 아니하리라 (누가복음 10:41–42)',
  loading: '불러오는 중…',
  // app/lib/l10n/app_ko.arb's.
  inviteInvalid: '초대를 찾을 수 없어요. 관리자에게 새 초대를 요청해 주세요.',
  inviteExpired: '만료된 초대예요. 관리자에게 새 초대를 요청해 주세요.',
  invited: (church) => `${church}에 초대합니다`,
  placeholder: '미정',
  newChurchServices: [sunday('주일예배', ['사회', '찬양 인도', '반주', '음향', '자막', '안내'], ['성찬', '세례'])],
};

// CLDR's MMMd and MMMEd, as the app shows them.
const it: Words = {
  shortDate: (k) => `${ymd(k)[2]} ${IT_MONTHS[ymd(k)[1] - 1]}`,
  dateWithWeekday: (k) => `${IT_WEEKDAYS[weekday(k)]} ${it.shortDate(k)}`,
  weekReminder: (name) => (name ? `Ciao ${name}, i tuoi turni di questa settimana` : 'I tuoi turni di questa settimana'),
  tomorrowReminder: (name) => (name ? `Ciao ${name}, i tuoi turni di domani` : 'I tuoi turni di domani'),
  daysAheadReminder: (name, days) => (name ? `Ciao ${name}, i tuoi turni tra ${days} giorni` : `I tuoi turni tra ${days} giorni`),
  dutyLine: en.dutyLine,
  calendarEntry: en.calendarEntry,
  groupDuty: en.groupDuty,
  datedDutyLine: (day, line) => `${day} ${line}`,
  lineSeparator: '\n',
  eventMoved: (title, day) => `${title} spostato a ${day}`,
  eventAdded: (title, day) => `Nuova occasione: ${title}, ${day}`,
  eventCancelled: (title, day) => `${title} del ${day} è stato annullato`,
  putOn: (day, duties) => `Sei in turno ${day}: ${duties.join(', ')}`,
  takenOff: (day, duties) => `Non sei più in turno ${day}: ${duties.join(', ')}`,
  noService: (day) => `Nessun incontro ${day}`,
  meetingMoved: (day, to) => `${day} spostato a ${to}`,
  planned: (service, on, off) => [`${service}: i turni sono stati definiti`, ...on.map((l) => `In turno ${l}`), ...off.map((l) => `Tolto ${l}`)].join('\n'),
  familyAsked: (name) => `${name} vuole aggiungerti ai suoi familiari`,
  familyPutOn: (who, day, duties) => `${who} è in turno ${day}: ${duties.join(', ')}`,
  familyTakenOff: (who, day, duties) => `${who} non è più in turno ${day}: ${duties.join(', ')}`,
  familyPlanned: (who, service, on, off) => [`${service}: i turni di ${who} sono stati definiti`, ...on.map((l) => `In turno ${l}`), ...off.map((l) => `Tolto ${l}`)].join('\n'),
  rosterChanged: (lines) => [`I tuoi turni sono cambiati`, ...lines].join('\n'),
  familyRosterChanged: (who, lines) => [`I turni di ${who} sono cambiati`, ...lines].join('\n'),
  changeLine: (day, on, off) =>
    `${day}: ${[...(on.length ? [`In turno ${on.join(', ')}`] : []), ...(off.length ? [`Tolto ${off.join(', ')}`] : [])].join('; ')}`,
  familyLine: (who, line) => `${who}: ${line}`,
  rosterEdited: (editors, day, lines) => {
    const head = editors.length ? `${editors.join(', ')} ha modificato ${day}` : `${day} è stato modificato`;
    return lines.length === 1 ? `${head}: ${lines[0]}` : [head, ...lines].join('\n');
  },
  dutyChange: (duty, added, removed) => {
    if (added.length && removed.length) return `${duty}: ${removed.join(', ')} → ${added.join(', ')}`;
    return added.length ? `${duty}: aggiunto ${added.join(', ')}` : `${duty}: rimosso ${removed.join(', ')}`;
  },
  memberLeftServing: (name, days) =>
    `${name ?? 'Un membro'} ha lasciato la chiesa, ma è ancora in turno: ${days.map(([s, ks]) => `${ks.map((k) => it.shortDate(k)).join(', ')} ${s}`).join('; ')}`,
  memberJoined: (names, n) => {
    const more = n - names.length;
    if (!names.length) return n > 1 ? `${n} nuovi ingressi nella chiesa` : 'Nuovo ingresso nella chiesa';
    if (more > 0) return `Nuovi ingressi nella chiesa: ${names.join(', ')} e altri ${more}`;
    return `${names.length === 1 ? 'Nuovo ingresso' : 'Nuovi ingressi'} nella chiesa: ${names.join(', ')}`;
  },
  memberLeft: (name) => `${name ?? 'Un membro'} ha lasciato la chiesa`,
  claimAsked: (name, pending) => `${name} dice di essere “${pending}” nei turni`,
  identityGiven: (given) =>
    `${given.length > 1 ? 'Nuovi ruoli' : 'Nuovo ruolo'}: ${given
      .map(
        naming({
          admin: () => 'Admin',
          office: () => 'Segreteria',
          pastor: ({ of }) => (of ? `Pastore · ${of.join(', ')}` : 'Pastore'),
          lead: ({ of }) => `Responsabile di ${of}`,
          smallGroupLead: ({ of }) => `Responsabile del piccolo gruppo ${of}`,
        }),
      )
      .join('; ')}`,
  joinRequested: (name, note) => `${name ?? 'Qualcuno'} ha chiesto di entrare nella chiesa${note ? `: ${note}` : ''}`,
  joinAllowed: 'Un admin ha approvato la tua richiesta. Ti diamo il benvenuto!',
  calendarLinkBroken: { title: 'Collegamento a Google Calendar interrotto', body: 'Tocca per ricollegare' },
  calendarReleased: { title: 'Google Calendar scollegato', body: 'Chi l’aveva collegato ha lasciato la chiesa. Tocca per ricollegare' },
  calendarWithdrawn: { title: 'Google Calendar scollegato', body: 'Chi l’aveva collegato lo ha scollegato. Tocca per ricollegare' },
  attendanceTitle: 'Presenze',
  attendanceBody: (group, day) => `Quante persone c’erano a ${group} ${day}?`,
  attendanceAgainBody: (group, day) => `Per ${group} ${day} non sono ancora state registrate le presenze`,
  offeringTitle: 'Offerte',
  offeringBody: (group, day) => `Quanto è stata l'offerta di ${group} del ${day}?`,
  offeringAgainBody: (group, day) => `Per ${group} ${day} non è ancora stata registrata l'offerta`,
  askUnavailable: (from, to) => `Segna i giorni in cui non puoi servire a ${months(from, to, (m) => IT_MONTH_NAMES[m - 1], '–')}`,
  coverAsked: (name, day, line) => `${name} ti chiede una sostituzione: ${line}, ${day}`,
  swapAsked: (name, theirDay, yourDay, line) => `${name} chiede di scambiare ${line}: il suo ${theirDay} con il tuo ${yourDay}`,
  swapDeclined: (name, day, line) => `${name} non può scambiare ${line} del ${day}`,
  coverTaken: (name, day, line) => `${name} ti sostituisce per ${line}, ${day}`,
  swapTaken: (name, yourDay, line) => `Scambio fatto con ${name}: ora hai ${line}, ${yourDay}`,
  takenBack: (name, day, line) => `${name} non può più sostituire per ${line}, ${day}: si cerca ancora`,
  swapUndone: (name, day, line) => `${name} ha annullato lo scambio: ${line}, ${day} torna a te`,
  coverDeclined: (name, day, line) => `${name} non può sostituire per ${line}, ${day}`,
  coverUndone: (name, day, line) => `${name} non può più sostituire per ${line}, ${day}: torna a te`,
  backTo: (name, day, line, from) => `${name} ha annullato: ${line}, ${day} torna a ${from}`,
  swapBackTo: (name, from) => `${name} ha annullato lo scambio con ${from}: i due giorni tornano com’erano`,
  covered: (day, line, from, taker) => `${line}, ${day}: ${from} → ${taker}`,
  swapped: (line, from, fromDay, to, toDay) => `${line}: ${from} (${fromDay}) e ${to} (${toDay}) si sono scambiati`,
  uncovered: (day, line) => `Nessuno ha ancora sostituito per ${line}, ${day}`,
  cannotServe: (day, line, name) => `${line}, ${day}: ${name} non può esserci`,
  cannotServeSoon: (day, line, name, days, asked) =>
    `${line}, ${day}: ${name} non può esserci, ${days === 0 ? 'ed è oggi' : days === 1 ? 'manca solo 1 giorno' : `mancano solo ${days} giorni`}${asked === 0 ? '' : `; sostituzione chiesta a ${asked} ${asked === 1 ? 'membro' : 'membri'} del team`}`,
  appName: 'Martha, sit',
  supportItem: 'Sostegno alle spese del server di Martha, sit',
  description:
    'Ma il Signore, rispondendo, le disse: «Marta, Marta, tu ti affanni e t’inquieti di molte cose, ma di una cosa sola fa bisogno. E Maria ha scelto la buona parte che non le sarà tolta.» (Luca 10:41–42)',
  loading: 'Caricamento…',
  // app/lib/l10n/app_it.arb's.
  inviteInvalid: 'Invito non trovato. Chiedi un nuovo invito a un admin.',
  inviteExpired: 'Questo invito è scaduto. Chiedi un nuovo invito a un admin.',
  invited: (church) => `Ti hanno invitato a unirti a ${church}`,
  placeholder: 'Da definire',
  newChurchServices: [
    sunday('Culto domenicale', ['Conduzione', 'Guida della lode', 'Pianoforte', 'Audio', 'Slide', 'Accoglienza'], ['Cena del Signore', 'Battesimo']),
  ],
};

const de: Words = {
  shortDate: (k) => `${ymd(k)[2]}. ${DE_MONTHS[ymd(k)[1] - 1]}`,
  dateWithWeekday: (k) => `${DE_WEEKDAYS[weekday(k)]}, ${de.shortDate(k)}`,
  weekReminder: (name) => (name ? `Hallo ${name}, dein Dienst diese Woche` : 'Dein Dienst diese Woche'),
  tomorrowReminder: (name) => (name ? `Hallo ${name}, dein Dienst morgen` : 'Dein Dienst morgen'),
  daysAheadReminder: (name, days) => (name ? `Hallo ${name}, dein Dienst in ${days} Tagen` : `Dein Dienst in ${days} Tagen`),
  dutyLine: en.dutyLine,
  calendarEntry: en.calendarEntry,
  groupDuty: en.groupDuty,
  datedDutyLine: (day, line) => `${day} ${line}`,
  lineSeparator: '\n',
  eventMoved: (title, day) => `${title} verschoben auf ${day}`,
  eventAdded: (title, day) => `Neuer Anlass: ${title}, ${day}`,
  eventCancelled: (title, day) => `${title} am ${day} fällt aus`,
  putOn: (day, duties) => `Du bist eingeteilt am ${day}: ${duties.join(', ')}`,
  takenOff: (day, duties) => `Du bist nicht mehr eingeteilt am ${day}: ${duties.join(', ')}`,
  noService: (day) => `Kein Treffen am ${day}`,
  meetingMoved: (day, to) => `${day} verschoben auf ${to}`,
  planned: (service, on, off) => [`${service}: Dein Dienst ist eingeteilt`, ...on.map((l) => `Eingeteilt ${l}`), ...off.map((l) => `Entfernt ${l}`)].join('\n'),
  familyAsked: (name) => `${name} möchte dich als Familie hinzufügen`,
  familyPutOn: (who, day, duties) => `${who} ist eingeteilt am ${day}: ${duties.join(', ')}`,
  familyTakenOff: (who, day, duties) => `${who} ist nicht mehr eingeteilt am ${day}: ${duties.join(', ')}`,
  familyPlanned: (who, service, on, off) => [`${service}: Der Dienst von ${who} ist eingeteilt`, ...on.map((l) => `Eingeteilt ${l}`), ...off.map((l) => `Entfernt ${l}`)].join('\n'),
  rosterChanged: (lines) => [`Dein Dienst hat sich geändert`, ...lines].join('\n'),
  familyRosterChanged: (who, lines) => [`Der Dienst von ${who} hat sich geändert`, ...lines].join('\n'),
  changeLine: (day, on, off) =>
    `${day}: ${[...(on.length ? [`Eingeteilt ${on.join(', ')}`] : []), ...(off.length ? [`Entfernt ${off.join(', ')}`] : [])].join('; ')}`,
  familyLine: (who, line) => `${who}: ${line}`,
  rosterEdited: (editors, day, lines) => {
    const head = editors.length ? `${editors.join(', ')} hat ${day} geändert` : `${day} wurde geändert`;
    return lines.length === 1 ? `${head}: ${lines[0]}` : [head, ...lines].join('\n');
  },
  dutyChange: (duty, added, removed) => {
    if (added.length && removed.length) return `${duty}: ${removed.join(', ')} → ${added.join(', ')}`;
    return added.length ? `${duty}: ${added.join(', ')} hinzugefügt` : `${duty}: ${removed.join(', ')} entfernt`;
  },
  memberLeftServing: (name, days) =>
    `${name ?? 'Jemand'} hat die Gemeinde verlassen, ist aber noch eingeteilt: ${days.map(([s, ks]) => `${ks.map((k) => de.shortDate(k)).join(', ')} ${s}`).join('; ')}`,
  memberJoined: (names, n) => {
    const more = n - names.length;
    if (!names.length) return n > 1 ? `${n} Personen sind der Gemeinde beigetreten` : 'Jemand ist der Gemeinde beigetreten';
    if (more > 0) return `${names.join(', ')} und ${more} ${more === 1 ? 'weitere Person sind' : 'weitere Personen sind'} der Gemeinde beigetreten`;
    const listed = names.length === 1 ? names[0] : `${names.slice(0, -1).join(', ')} und ${names[names.length - 1]}`;
    return `${listed} ${names.length === 1 ? 'ist' : 'sind'} der Gemeinde beigetreten`;
  },
  memberLeft: (name) => `${name ?? 'Jemand'} hat die Gemeinde verlassen`,
  claimAsked: (name, pending) => `${name} sagt, im Dienstplan „${pending}“ zu sein`,
  identityGiven: (given) =>
    `${given.length > 1 ? 'Neue Rollen' : 'Neue Rolle'}: ${given
      .map(
        naming({
          admin: () => 'Admin',
          office: () => 'Gemeindebüro',
          pastor: ({ of }) => (of ? `Pastor · ${of.join(', ')}` : 'Pastor'),
          lead: ({ of }) => `Leitung ${of}`,
          smallGroupLead: ({ of }) => `Leitung der Kleingruppe ${of}`,
        }),
      )
      .join('; ')}`,
  joinRequested: (name, note) => `${name ?? 'Jemand'} möchte der Gemeinde beitreten${note ? `: ${note}` : ''}`,
  joinAllowed: 'Ein Admin hat dich aufgenommen. Willkommen!',
  calendarLinkBroken: { title: 'Google-Kalender-Verbindung unterbrochen', body: 'Zum Neuverbinden tippen' },
  calendarReleased: { title: 'Google Kalender getrennt', body: 'Die Person, die ihn verbunden hat, hat die Gemeinde verlassen. Zum Neuverbinden tippen' },
  calendarWithdrawn: { title: 'Google Kalender getrennt', body: 'Die Person, die ihn verbunden hat, hat die Verbindung getrennt. Zum Neuverbinden tippen' },
  attendanceTitle: 'Teilnehmerzahl',
  attendanceBody: (group, day) => `Wie viele waren bei ${group} am ${day}?`,
  attendanceAgainBody: (group, day) => `Für ${group} am ${day} fehlt noch die Teilnehmerzahl`,
  offeringTitle: 'Kollekte',
  offeringBody: (group, day) => `Wie viel Kollekte gab es bei ${group} am ${day}?`,
  offeringAgainBody: (group, day) => `Für ${group} am ${day} fehlt noch die Kollekte`,
  askUnavailable: (from, to) => `Bitte trage ein, an welchen Tagen du im ${months(from, to, (m) => DE_MONTH_NAMES[m - 1], '–')} nicht dienen kannst`,
  coverAsked: (name, day, line) => `${name} bittet dich um Vertretung: ${line}, ${day}`,
  swapAsked: (name, theirDay, yourDay, line) => `${name} möchte tauschen (${line}): ${theirDay} gegen dein ${yourDay}`,
  swapDeclined: (name, day, line) => `${name} kann ${line} am ${day} nicht tauschen`,
  coverTaken: (name, day, line) => `${name} übernimmt für dich: ${line}, ${day}`,
  swapTaken: (name, yourDay, line) => `Getauscht mit ${name}: Du hast jetzt ${line}, ${yourDay}`,
  takenBack: (name, day, line) => `${name} kann ${line} am ${day} doch nicht übernehmen; die Suche läuft weiter`,
  swapUndone: (name, day, line) => `${name} hat den Tausch rückgängig gemacht: ${line}, ${day} ist wieder deins`,
  coverDeclined: (name, day, line) => `${name} kann ${line} am ${day} nicht übernehmen`,
  coverUndone: (name, day, line) => `${name} kann ${line} am ${day} doch nicht übernehmen: wieder deins`,
  backTo: (name, day, line, from) => `${name} hat abgebrochen: ${line}, ${day} liegt wieder bei ${from}`,
  swapBackTo: (name, from) => `${name} hat den Tausch mit ${from} rückgängig gemacht; beide Tage sind wieder wie vorher`,
  covered: (day, line, from, taker) => `${line}, ${day}: ${from} → ${taker}`,
  swapped: (line, from, fromDay, to, toDay) => `${line}: ${from} (${fromDay}) und ${to} (${toDay}) haben getauscht`,
  uncovered: (day, line) => `Für ${line} am ${day} hat noch niemand übernommen`,
  cannotServe: (day, line, name) => `${line}, ${day}: ${name} kann nicht`,
  cannotServeSoon: (day, line, name, days, asked) =>
    `${line}, ${day}: ${name} kann nicht, ${days === 0 ? 'und es ist heute' : `nur noch ${days} ${days === 1 ? 'Tag' : 'Tage'}`}${asked === 0 ? '' : `; ${asked} ${asked === 1 ? 'Person' : 'Personen'} aus dem Team um Vertretung gebeten`}`,
  appName: 'Martha, sit',
  supportItem: 'Unterstützung für die Serverkosten von Martha, sit',
  description:
    'Jesus aber antwortete und sprach zu ihr: „Martha, Martha, du hast viel Sorge und Mühe; eins aber ist not. Maria hat das gute Teil erwählt; das soll nicht von ihr genommen werden.“ (Lukas 10,41–42)',
  loading: 'Wird geladen…',
  // app/lib/l10n/app_de.arb's.
  inviteInvalid: 'Diese Einladung wurde nicht gefunden. Bitte einen Admin um eine neue.',
  inviteExpired: 'Diese Einladung ist abgelaufen. Bitte einen Admin um eine neue.',
  invited: (church) => `Du bist eingeladen, ${church} beizutreten`,
  placeholder: 'Offen',
  newChurchServices: [
    sunday('Sonntagsgottesdienst', ['Moderation', 'Lobpreisleitung', 'Klavier', 'Ton', 'Folien', 'Begrüßung'], ['Abendmahl', 'Taufe']),
  ],
};

const es: Words = {
  shortDate: (k) => `${ymd(k)[2]} ${ES_MONTHS[ymd(k)[1] - 1]}`,
  dateWithWeekday: (k) => `${ES_WEEKDAYS[weekday(k)]}, ${es.shortDate(k)}`,
  weekReminder: (name) => (name ? `Hola ${name}, tus funciones de esta semana` : 'Tus funciones de esta semana'),
  tomorrowReminder: (name) => (name ? `Hola ${name}, tus funciones de mañana` : 'Tus funciones de mañana'),
  daysAheadReminder: (name, days) => (name ? `Hola ${name}, tus funciones dentro de ${days} días` : `Tus funciones dentro de ${days} días`),
  dutyLine: en.dutyLine,
  calendarEntry: en.calendarEntry,
  groupDuty: en.groupDuty,
  datedDutyLine: (day, line) => `${day} ${line}`,
  lineSeparator: '\n',
  eventMoved: (title, day) => `${title} se movió a ${day}`,
  eventAdded: (title, day) => `Nuevo evento: ${title}, ${day}`,
  eventCancelled: (title, day) => `${title} del ${day} se canceló`,
  putOn: (day, duties) => `Te asignaron el ${day}: ${duties.join(', ')}`,
  takenOff: (day, duties) => `Ya no tienes asignado el ${day}: ${duties.join(', ')}`,
  noService: (day) => `No hay reunión el ${day}`,
  meetingMoved: (day, to) => `${day} se movió a ${to}`,
  planned: (service, on, off) => [`${service}: ya está tu programación`, ...on.map((l) => `Asignado ${l}`), ...off.map((l) => `Quitado ${l}`)].join('\n'),
  familyAsked: (name) => `${name} quiere añadirte como familiar`,
  familyPutOn: (who, day, duties) => `${who} tiene asignado el ${day}: ${duties.join(', ')}`,
  familyTakenOff: (who, day, duties) => `${who} ya no tiene asignado el ${day}: ${duties.join(', ')}`,
  familyPlanned: (who, service, on, off) => [`${service}: ya está la programación de ${who}`, ...on.map((l) => `Asignado ${l}`), ...off.map((l) => `Quitado ${l}`)].join('\n'),
  rosterChanged: (lines) => [`Tu programación cambió`, ...lines].join('\n'),
  familyRosterChanged: (who, lines) => [`La programación de ${who} cambió`, ...lines].join('\n'),
  changeLine: (day, on, off) =>
    `${day}: ${[...(on.length ? [`Asignado ${on.join(', ')}`] : []), ...(off.length ? [`Quitado ${off.join(', ')}`] : [])].join('; ')}`,
  familyLine: (who, line) => `${who}: ${line}`,
  rosterEdited: (editors, day, lines) => {
    const head = editors.length ? `${editors.join(', ')} cambió ${day}` : `Se cambió ${day}`;
    return lines.length === 1 ? `${head}: ${lines[0]}` : [head, ...lines].join('\n');
  },
  dutyChange: (duty, added, removed) => {
    if (added.length && removed.length) return `${duty}: ${removed.join(', ')} → ${added.join(', ')}`;
    return added.length ? `${duty}: se añadió ${added.join(', ')}` : `${duty}: se quitó ${removed.join(', ')}`;
  },
  memberLeftServing: (name, days) =>
    `${name ?? 'Alguien'} salió de la iglesia, pero todavía tiene asignado: ${days.map(([s, ks]) => `${ks.map((k) => es.shortDate(k)).join(', ')} ${s}`).join('; ')}`,
  memberJoined: (names, n) => {
    const more = n - names.length;
    if (!names.length) return n > 1 ? `${n} personas se unieron a la iglesia` : 'Alguien se unió a la iglesia';
    if (more > 0) return `${names.join(', ')} y ${more} ${more === 1 ? 'persona más se unieron' : 'personas más se unieron'} a la iglesia`;
    const listed = names.length === 1 ? names[0] : `${names.slice(0, -1).join(', ')} y ${names[names.length - 1]}`;
    return `${listed} se ${names.length === 1 ? 'unió' : 'unieron'} a la iglesia`;
  },
  memberLeft: (name) => `${name ?? 'Alguien'} salió de la iglesia`,
  claimAsked: (name, pending) => `${name} dice que es “${pending}” en la programación`,
  identityGiven: (given) =>
    `${given.length > 1 ? 'Nuevos roles' : 'Nuevo rol'}: ${given
      .map(
        naming({
          admin: () => 'Administrador',
          office: () => 'Secretaría',
          pastor: ({ of }) => (of ? `Pastor · ${of.join(', ')}` : 'Pastor'),
          lead: ({ of }) => `Responsable de ${of}`,
          smallGroupLead: ({ of }) => `Líder del pequeño grupo ${of}`,
        }),
      )
      .join('; ')}`,
  joinRequested: (name, note) => `${name ?? 'Alguien'} pidió unirse a la iglesia${note ? `: ${note}` : ''}`,
  joinAllowed: 'Un administrador te dejó entrar. ¡Te damos la bienvenida!',
  calendarLinkBroken: { title: 'Se perdió el vínculo con Google Calendar', body: 'Toca para volver a vincular' },
  calendarReleased: { title: 'Google Calendar desconectado', body: 'Quien lo conectó salió de la iglesia. Toca para volver a conectar' },
  calendarWithdrawn: { title: 'Google Calendar desconectado', body: 'Quien lo conectó lo ha desconectado. Toca para volver a conectar' },
  attendanceTitle: 'Asistencia',
  attendanceBody: (group, day) => `¿Cuántas personas vinieron a ${group} el ${day}?`,
  attendanceAgainBody: (group, day) => `Falta la asistencia de ${group} del ${day}`,
  offeringTitle: 'Ofrenda',
  offeringBody: (group, day) => `¿Cuánto fue la ofrenda de ${group} del ${day}?`,
  offeringAgainBody: (group, day) => `Falta la ofrenda de ${group} del ${day}`,
  askUnavailable: (from, to) => `Marca los días en que no puedes servir en ${months(from, to, (m) => ES_MONTH_NAMES[m - 1], ' a ')}`,
  coverAsked: (name, day, line) => `${name} te pide un reemplazo: ${line}, ${day}`,
  swapAsked: (name, theirDay, yourDay, line) => `${name} quiere cambiar ${line}: su ${theirDay} por tu ${yourDay}`,
  swapDeclined: (name, day, line) => `${name} no puede cambiar ${line} del ${day}`,
  coverTaken: (name, day, line) => `${name} te reemplaza en ${line}, ${day}`,
  swapTaken: (name, yourDay, line) => `Cambio hecho con ${name}: ahora tienes ${line}, ${yourDay}`,
  takenBack: (name, day, line) => `${name} ya no puede reemplazar en ${line}, ${day}; se sigue buscando`,
  swapUndone: (name, day, line) => `${name} deshizo el cambio: ${line}, ${day} vuelve a ser tuyo`,
  coverDeclined: (name, day, line) => `${name} no puede reemplazar en ${line}, ${day}`,
  coverUndone: (name, day, line) => `${name} ya no puede reemplazar en ${line}, ${day}: vuelve a ser tuyo`,
  backTo: (name, day, line, from) => `${name} lo canceló: ${line}, ${day} vuelve a ser de ${from}`,
  swapBackTo: (name, from) => `${name} deshizo el cambio con ${from}; los dos días quedan como estaban`,
  covered: (day, line, from, taker) => `${line}, ${day}: ${from} → ${taker}`,
  swapped: (line, from, fromDay, to, toDay) => `${line}: ${from} (${fromDay}) y ${to} (${toDay}) cambiaron`,
  uncovered: (day, line) => `Nadie ha reemplazado aún en ${line}, ${day}`,
  cannotServe: (day, line, name) => `${line}, ${day}: ${name} no puede`,
  cannotServeSoon: (day, line, name, days, asked) =>
    `${line}, ${day}: ${name} no puede, ${days === 0 ? 'y es hoy' : days === 1 ? 'solo queda 1 día' : `solo quedan ${days} días`}${asked === 0 ? '' : `; reemplazo pedido a ${asked} ${asked === 1 ? 'persona' : 'personas'} del equipo`}`,
  appName: 'Martha, sit',
  supportItem: 'Apoyo a los gastos del servidor de Martha, sit',
  description:
    'Pero respondiendo Jesús, le dijo: «Marta, Marta, cuidadosa estás, y con las muchas cosas estás turbada; empero una cosa es necesaria; y María escogió la buena parte, la cual no le será quitada.» (Lucas 10:41–42)',
  loading: 'Cargando…',
  // app/lib/l10n/app_es.arb's.
  inviteInvalid: 'No se encontró esta invitación. Pide una nueva a un administrador.',
  inviteExpired: 'Esta invitación caducó. Pide una nueva a un administrador.',
  invited: (church) => `Te invitaron a unirte a ${church}`,
  placeholder: 'Por definir',
  newChurchServices: [
    sunday('Culto del domingo', ['Dirección', 'Alabanza', 'Piano', 'Sonido', 'Diapositivas', 'Ujier'], ['Santa Cena', 'Bautismo']),
  ],
};

const ptPT: Words = {
  shortDate: (k) => `${ymd(k)[2]}/${String(ymd(k)[1]).padStart(2, '0')}`,
  dateWithWeekday: (k) => `${PT_WEEKDAYS[weekday(k)]}, ${ptPT.shortDate(k)}`,
  weekReminder: (name) => (name ? `Olá, ${name}: a escala desta semana` : 'A escala desta semana'),
  tomorrowReminder: (name) => (name ? `Olá, ${name}: a escala de amanhã` : 'A escala de amanhã'),
  daysAheadReminder: (name, days) => (name ? `Olá, ${name}: a escala dentro de ${days} dias` : `A escala dentro de ${days} dias`),
  dutyLine: en.dutyLine,
  calendarEntry: en.calendarEntry,
  groupDuty: en.groupDuty,
  datedDutyLine: (day, line) => `${day} ${line}`,
  lineSeparator: '\n',
  eventMoved: (title, day) => `${title} mudou para ${day}`,
  eventAdded: (title, day) => `Novo evento: ${title}, ${day}`,
  eventCancelled: (title, day) => `${title} de ${day} foi cancelado`,
  putOn: (day, duties) => `Tem escala em ${day}: ${duties.join(', ')}`,
  takenOff: (day, duties) => `Já não tem escala em ${day}: ${duties.join(', ')}`,
  noService: (day) => `Sem reunião em ${day}`,
  meetingMoved: (day, to) => `${day} mudou para ${to}`,
  planned: (service, on, off) => [`${service}: a escala está feita`, ...on.map((l) => `Escalado ${l}`), ...off.map((l) => `Removido ${l}`)].join('\n'),
  familyAsked: (name) => `Pedido de família: ${name}`,
  familyPutOn: (who, day, duties) => `${who} tem escala em ${day}: ${duties.join(', ')}`,
  familyTakenOff: (who, day, duties) => `${who} já não tem escala em ${day}: ${duties.join(', ')}`,
  familyPlanned: (who, service, on, off) => [`${service}: a escala de ${who} está feita`, ...on.map((l) => `Escalado ${l}`), ...off.map((l) => `Removido ${l}`)].join('\n'),
  rosterChanged: (lines) => [`A tua escala mudou`, ...lines].join('\n'),
  familyRosterChanged: (who, lines) => [`A escala de ${who} mudou`, ...lines].join('\n'),
  changeLine: (day, on, off) =>
    `${day}: ${[...(on.length ? [`Escalado ${on.join(', ')}`] : []), ...(off.length ? [`Removido ${off.join(', ')}`] : [])].join('; ')}`,
  familyLine: (who, line) => `${who}: ${line}`,
  rosterEdited: (editors, day, lines) => {
    const head = editors.length ? `${editors.join(', ')} alterou ${day}` : `${day} foi alterado`;
    return lines.length === 1 ? `${head}: ${lines[0]}` : [head, ...lines].join('\n');
  },
  dutyChange: (duty, added, removed) => {
    if (added.length && removed.length) return `${duty}: ${removed.join(', ')} → ${added.join(', ')}`;
    return added.length ? `${duty}: adicionado ${added.join(', ')}` : `${duty}: removido ${removed.join(', ')}`;
  },
  memberLeftServing: (name, days) =>
    `${name ?? 'Alguém'} saiu da igreja, mas continua com escala: ${days.map(([s, ks]) => `${ks.map((k) => ptPT.shortDate(k)).join(', ')} ${s}`).join('; ')}`,
  memberJoined: (names, n) => {
    const more = n - names.length;
    if (!names.length) return n > 1 ? `${n} pessoas entraram na igreja` : 'Alguém entrou na igreja';
    if (more > 0) return `${names.join(', ')} e mais ${more} ${more === 1 ? 'pessoa entraram' : 'pessoas entraram'} na igreja`;
    const listed = names.length === 1 ? names[0] : `${names.slice(0, -1).join(', ')} e ${names[names.length - 1]}`;
    return `${listed} ${names.length === 1 ? 'entrou' : 'entraram'} na igreja`;
  },
  memberLeft: (name) => `${name ?? 'Alguém'} saiu da igreja`,
  claimAsked: (name, pending) => `${name} diz ser «${pending}» na escala`,
  identityGiven: (given) =>
    `${given.length > 1 ? 'Novas funções' : 'Nova função'}: ${given
      .map(
        naming({
          admin: () => 'Administrador',
          office: () => 'Secretaria',
          pastor: ({ of }) => (of ? `Pastor · ${of.join(', ')}` : 'Pastor'),
          lead: ({ of }) => `Responsável de ${of}`,
          smallGroupLead: ({ of }) => `Responsável do pequeno grupo ${of}`,
        }),
      )
      .join('; ')}`,
  joinRequested: (name, note) => `${name ?? 'Alguém'} pediu para entrar na igreja${note ? `: ${note}` : ''}`,
  joinAllowed: 'Um administrador aceitou a sua entrada. Boas-vindas!',
  calendarLinkBroken: { title: 'A ligação ao Google Agenda foi interrompida', body: 'Toque para ligar novamente' },
  calendarReleased: { title: 'Google Agenda desligado', body: 'Quem o ligou saiu da igreja. Toque para ligar novamente' },
  calendarWithdrawn: { title: 'Google Agenda desligado', body: 'Quem o ligou desligou-o. Toque para ligar novamente' },
  attendanceTitle: 'Presenças',
  attendanceBody: (group, day) => `Quantas pessoas vieram a ${group} em ${day}?`,
  attendanceAgainBody: (group, day) => `Ainda não há presenças de ${group} em ${day}`,
  offeringTitle: 'Ofertas',
  offeringBody: (group, day) => `Quanto foi a oferta de ${group} em ${day}?`,
  offeringAgainBody: (group, day) => `Ainda não há oferta de ${group} em ${day}`,
  askUnavailable: (from, to) => `Indique os dias em que não pode servir em ${months(from, to, (m) => PT_MONTH_NAMES[m - 1], ' a ')}`,
  coverAsked: (name, day, line) => `${name} pede-lhe uma substituição: ${line}, ${day}`,
  swapAsked: (name, theirDay, yourDay, line) => `${name} quer trocar ${line}: ${theirDay} por ${yourDay}`,
  swapDeclined: (name, day, line) => `${name} não pode trocar ${line} de ${day}`,
  coverTaken: (name, day, line) => `${name} faz a substituição: ${line}, ${day}`,
  swapTaken: (name, yourDay, line) => `Troca feita com ${name}: agora tem ${line}, ${yourDay}`,
  takenBack: (name, day, line) => `${name} já não pode substituir em ${line}, ${day}; continua a procura`,
  swapUndone: (name, day, line) => `${name} desfez a troca: ${line}, ${day} volta a ser seu`,
  coverDeclined: (name, day, line) => `${name} não pode substituir em ${line}, ${day}`,
  coverUndone: (name, day, line) => `${name} já não pode substituir em ${line}, ${day}: volta a ser seu`,
  backTo: (name, day, line, from) => `${name} cancelou: ${line}, ${day} volta a ser de ${from}`,
  swapBackTo: (name, from) => `${name} desfez a troca com ${from}; os dois dias ficam como estavam`,
  covered: (day, line, from, taker) => `${line}, ${day}: ${from} → ${taker}`,
  swapped: (line, from, fromDay, to, toDay) => `${line}: ${from} (${fromDay}) e ${to} (${toDay}) trocaram`,
  uncovered: (day, line) => `Ninguém substituiu ainda em ${line}, ${day}`,
  cannotServe: (day, line, name) => `${line}, ${day}: ${name} não pode`,
  cannotServeSoon: (day, line, name, days, asked) =>
    `${line}, ${day}: ${name} não pode, ${days === 0 ? 'e é hoje' : days === 1 ? 'falta só 1 dia' : `faltam só ${days} dias`}${asked === 0 ? '' : `; substituição pedida a ${asked} ${asked === 1 ? 'colaborador' : 'colaboradores'}`}`,
  appName: 'Martha, sit',
  supportItem: 'Apoio aos custos do servidor de Martha, sit',
  description:
    'E, respondendo Jesus, disse-lhe: «Martha, Martha, andas cuidadosa e afadigada com muitas coisas, mas uma só é necessaria; e Maria escolheu a boa parte, a qual não lhe será tirada.» (Lucas 10:41–42)',
  loading: 'A carregar…',
  // app/lib/l10n/app_pt.arb's.
  inviteInvalid: 'Não foi possível encontrar este convite. Peça um novo a um administrador.',
  inviteExpired: 'Este convite expirou. Peça um novo a um administrador.',
  invited: (church) => `Recebeu um convite para se juntar a ${church}`,
  placeholder: 'Por definir',
  newChurchServices: [
    sunday('Culto dominical', ['Direção', 'Louvor', 'Piano', 'Som', 'Diapositivos', 'Receção'], ['Ceia do Senhor', 'Batismo']),
  ],
};

const WORDS: Record<Language, Words> = { 'zh-Hant': zhHant, 'zh-Hans': zhHans, en, ja, ko, it, de, es, 'pt-PT': ptPT };

export const words = (language: Language): Words => WORDS[language];

/** A website page in [language]: Traditional Chinese at the root, the others under /en/ and so on (scripts/build-site.mjs). */
export const sitePath = (language: Language, path: string) => (language === 'zh-Hant' ? path : `/${language}${path}`);
