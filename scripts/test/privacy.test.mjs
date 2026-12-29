// The privacy policy's announced change (build-site.mjs's PRIVACY_NEXT): the
// notice, then the new text, in every language; neither before it has dates.
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { describe, mock, test } from 'node:test';

import { LANGUAGES, buildSite, privacyParts, sitePath } from '../build-site.mjs';

const TAGS = Object.keys(LANGUAGES);
const DATES = { announced: '2027-01-04', effective: '2027-01-12' };
const UNSET = { announced: null, effective: null };

/** A page ([path]; the policy) as built on [today] (by default the clock's), by language. */
function policies(privacyNext, today, path = '/privacy', payments = 'off') {
  const out = mkdtempSync(join(tmpdir(), 'martha-privacy-'));
  try {
    buildSite({ out, origin: 'https://marthasit.com', project: 'marthasit', heroLoop: false, payments, privacyNext, today });
    return Object.fromEntries(TAGS.map((tag) => [tag, readFileSync(join(out, `${sitePath(tag, path)}.html`), 'utf8')]));
  } finally {
    rmSync(out, { recursive: true, force: true });
  }
}

const NOTICE = /\n[^\n]*<h3 id="upcoming">[\s\S]*?<\/ul>\s*<p>[^\n]*<\/p>/;
const body = (html) => /<(main|article) class="legal">[\s\S]*<\/\1>/.exec(html)[0].replace(/\s+/g, ' ');
const fingerprint = (html) => createHash('sha256').update(body(html)).digest('hex').slice(0, 16);
const updated = (html) => /<p class="updated">[^\n]*datetime="([^"]*)"/.exec(html)[1];

const now = policies(UNSET, '2030-01-01');
const announced = policies(DATES, '2027-01-04');
const effective = policies(DATES, '2027-01-12');
// With 線上支持 on: section 3.14 and what section 5 says of ECPay.
const paying = { now: policies(UNSET, '2030-01-01', '/privacy', 'on'), effective: policies(DATES, '2027-01-12', '/privacy', 'on') };
// How to delete an account, which says what the policy's section 6 does.
const deletion = {
  now: policies(UNSET, '2030-01-01', '/delete-account'),
  announced: policies(DATES, '2027-01-04', '/delete-account'),
  effective: policies(DATES, '2027-01-12', '/delete-account'),
};

// The text in force since 2026-12-25 (how to delete an account: 2026-10-13), as
// fingerprint() gives it: the policy without and with 線上支持, and how to delete
// an account. The announced change must leave it alone, so new text outside its
// markers shows here. Change one only when the text in force itself changes
// (2026-12-29: only the GitHub issues link, the repo being renamed).
const IN_FORCE = {
  'zh-Hant': { off: '7521f65669407a5e', on: '01724105dd6a8381', deletion: '791190eda0b9f119' },
  'zh-Hans': { off: 'd92643c1bb82dee7', on: 'a98363eb69ccea0d', deletion: '62f58d734b8a789e' },
  en: { off: '480259cb7b5fc78f', on: 'f39d6a8a1732b83f', deletion: 'fc7d1207a2eed39e' },
  ja: { off: '27c06f08b121238b', on: '891ce115e533a921', deletion: '8a26dbbd3c0253c5' },
  ko: { off: '8c685c4a28e3d391', on: 'a513c983648730c6', deletion: '654e8a8f899298f1' },
  it: { off: '686c2a87ec4c6a18', on: '076fe5665df389e1', deletion: '2ebf604a3f49ff8a' },
  de: { off: 'e93e4273246f5054', on: '9115234bfa07fdf5', deletion: 'e711101156daa594' },
  es: { off: 'd354f0e3ae9f8b1e', on: '1a7167d2b184bd05', deletion: '75738ce49d0fe319' },
  'pt-PT': { off: '67ed18e4ac37d9ca', on: '78e0e8ca086ff03f', deletion: '684dab2069c7fb78' },
};

// 2027-01-12 as each language writes it.
const DAY = {
  'zh-Hant': '2027 年 1 月 12 日', 'zh-Hans': '2027 年 1 月 12 日', en: 'Jan 12, 2027', ja: '2027年1月12日', ko: '2027년 1월 12일',
  it: '12 gennaio 2027', de: '12. Januar 2027', es: '12 de enero de 2027', 'pt-PT': '12 de janeiro de 2027',
};
// The languages of policies.google.com.
const GOOGLE = { 'zh-Hant': 'zh-TW', 'zh-Hans': 'zh-CN', en: 'en', ja: 'ja', ko: 'ko', it: 'it', de: 'de', es: 'es', 'pt-PT': 'pt-PT' };

// How each language writes: a number of months, "language", "browser".
const MONTHS = /(\d+)\s?(?:個月|个月|か月|개월|months|mesi|Monate|meses)/g;
const LANGUAGE = { 'zh-Hant': '語言', 'zh-Hans': '语言', en: 'language', ja: '言語', ko: '언어', it: 'lingua', de: 'Sprache', es: 'idioma', 'pt-PT': 'idioma' };
const BROWSER = { 'zh-Hant': '瀏覽器', 'zh-Hans': '浏览器', en: 'browser', ja: 'ブラウザ', ko: '브라우저', it: 'browser', de: 'Browser', es: 'navegador', 'pt-PT': 'navegador' };

/** The text of each numbered section (2, 3.4, …), and of the introduction, by number. */
function sections(html) {
  const parts = body(html.replace(NOTICE, '')).replace(/ id="[^"]*"/g, '').split(/(?=<h2>\d+\. |<h3>\d+\.\d+ )/);
  return new Map(parts.map((part) => [/^<h\d>(\d+(?:\.\d+)?)/.exec(part)?.[1] ?? 'intro', part.replace(/<time[^>]*>[^<]*<\/time>/g, '')]));
}

// How each language refers to a section by its number.
const SECTION = /第 (\d+(?:\.\d+)?) [節节]|(\d+(?:\.\d+)?)절|(?:Section|Abschnitt|Sección|Sezione|Secção) (\d+(?:\.\d+)?)/g;
const references = (text) => [...text.matchAll(SECTION)].map((match) => match[1] ?? match[2] ?? match[3]);
// Not "1", which Japanese writes for "a" or "one", nor the 3 in Korean's "third party".
const numbers = (text) => (text.replace(/<[^>]*>|제3자/g, ' ').match(/\d+(?:\.\d+)?/g) ?? []).filter((number) => number !== '1').sort();
// "Plain text", which is how the policy in force says names stay on schedules.
const PLAIN = { 'zh-Hant': '純文字', 'zh-Hans': '纯文本', en: 'plain text', ja: 'テキストとして', ko: '일반 텍스트', it: 'semplice testo', de: 'einfacher Text', es: 'texto simple', 'pt-PT': 'texto simples' };
// Whom swaps.ts's leadsFor tells (a service's or role's leads, the pastors, the office, the admins), and "outcome".
const OVERSEERS = {
  'zh-Hant': ['負責人', '牧者', '行政', '管理員', '結果'], 'zh-Hans': ['负责人', '牧者', '行政', '管理员', '结果'], en: ['leads', 'pastors', 'office', 'admins', 'outcome'],
  ja: ['リーダー', '牧師', '事務', '管理者', '結果'], ko: ['리더', '목회자', '행정', '관리자', '결과'], it: ['responsabili', 'pastori', 'segreteria', 'amministratori', 'esito'],
  de: ['Leitungen', 'Pastoren', 'Gemeindebüro', 'Admins', 'Ergebnis'], es: ['responsables', 'pastores', 'secretaría', 'administradores', 'resultado'], 'pt-PT': ['responsáveis', 'pastores', 'secretaria', 'administradores', 'resultado'],
};
// Whom swaps.ts's sendRequest tells of a cover that asks nobody: the others serving that day.
const NOBODY_ASKED = {
  'zh-Hant': /沒有指定要問誰時，當天的其他服事同工/, 'zh-Hans': /没有指定要问谁时，当天的其他服事同工/, en: /doesn’t name anyone to ask, the others serving that day/,
  ja: /相手を指定しない場合は、当日のほかの奉仕者/, ko: /지정하지 않고 요청하면 그날 함께 봉사하는 다른 멤버/, it: /non indica a chi chiedere, anche gli altri di turno quel giorno/,
  de: /niemanden, der gefragt werden soll, werden auch die anderen, die an dem Tag dienen/, es: /no indica a quién preguntar, los demás que sirven ese día/, 'pt-PT': /não indicar a quem perguntar, os outros escalados desse dia/,
};
// The iOS and Android apps, as opposed to the web app.
const MOBILE = { 'zh-Hant': '手機 App', 'zh-Hans': '手机 App', en: 'mobile apps', ja: 'モバイルアプリ', ko: '모바일 앱', it: 'app mobili', de: 'mobilen Apps', es: 'apps móviles', 'pt-PT': 'apps móveis' };
// What the apps call the switch and the page it is on (app/lib/l10n).
const ARB = Object.fromEntries(
  TAGS.map((tag) => [tag, JSON.parse(readFileSync(new URL(`../../app/lib/l10n/app_${{ 'zh-Hant': 'zh', 'zh-Hans': 'zh_Hans', 'pt-PT': 'pt' }[tag] ?? tag}.arb`, import.meta.url), 'utf8'))]),
);
// The headings of section 3.6's rows on the app, on Europe (the web's) and on the mobile apps.
const ROWS = {
  'zh-Hant': { app: 'App 和網頁版', europe: '歐洲地區', mobile: '手機 App' },
  'zh-Hans': { app: 'App 和网页版', europe: '欧洲地区', mobile: '手机 App' },
  en: { app: 'Apps and web app', europe: 'European regions', mobile: 'Mobile apps' },
  ja: { app: 'アプリと Web版', europe: 'ヨーロッパの地域', mobile: 'モバイルアプリ' },
  ko: { app: '앱과 웹 버전', europe: '유럽 지역', mobile: '모바일 앱' },
  it: { app: 'App e app web', europe: 'Aree europee', mobile: 'App mobili' },
  de: { app: 'Apps und Web-App', europe: 'Regionen in Europa', mobile: 'Mobile Apps' },
  es: { app: 'Apps y app web', europe: 'Regiones europeas', mobile: 'Apps móviles' },
  'pt-PT': { app: 'Apps e app web', europe: 'Regiões europeias', mobile: 'Apps móveis' },
};
/** The text under the heading [name] (of ROWS) in section 3.6 of [tag]'s new policy. */
function row(tag, name) {
  const found = [...sections(effective[tag]).get('3.6').matchAll(/<dt>(.*?)<\/dt><dd>(.*?)<\/dd>/g)].find(([, dt]) => dt === ROWS[tag][name]);
  assert.ok(found, ROWS[tag][name]);
  return found[2];
}
// What each language says, word for word, where a slip would promise more than
// the apps do (app_consent.dart, consent.js). In the rows on the mobile apps and,
// as shorter, in the notice: when it is not known where the phone is; a phone
// last found outside Europe; how long a choice holds; versions from before the
// question; the first launch, on the store's version, as an update by
// Shorebird waits for the next one; who sees the switch. In the web's: offline,
// and the church's name in a page's title.
const SAYS = {
  'zh-Hant': {
    mobile: [
      '從沒判斷出來、你也沒選過時，會先問你；離線的話先不統計也不問，連上網路後再判斷。',
      '如果之前判斷你不在歐洲，在重新判斷出你在歐洲之前（包括離線或判斷不出來時），會照原本的方式統計，也會附上教會 ID。',
      '選擇存在這支手機上，6 個月後失效。在歐洲或從沒判斷出你在哪裡時，會再問一次；已判斷你不在歐洲時，關掉不會失效。',
      '還沒更新的舊版不會問，會照舊統計，也會附上教會 ID。',
      '剛安裝的 App，第一次打開時可能還是舊版，這次會照舊統計；更新要下次打開才生效。',
      '更新後或選擇失效後第一次打開、還沒問到你之前，也可能送出安裝或開啟這類基本事件。',
      '「分享使用狀況」只有在歐洲、從沒判斷出你在哪裡，或你的選擇還有效時才看得到；看不到又想關閉，請來信告訴我們。',
    ],
    notice: [
      '你的選擇 6 個月後失效。在歐洲或從沒判斷出你在哪裡時，會再問一次；已判斷你不在歐洲時，關掉不會失效。',
      '還沒更新的舊版會照舊統計；剛安裝的 App，第一次打開時可能還是舊版。',
      '之前判斷不在歐洲的人，在重新判斷出在歐洲之前，也會照舊統計。',
      '從沒判斷出你在哪裡，或你的選擇還有效時，才看得到「分享使用狀況」；看不到又想關閉，請來信。',
    ],
    europe: '如果是因為離線，就先不統計也不問。',
    app: '從教會的連結打開時，標題可能是教會名稱；在歐洲地區或判斷不出你在哪裡時，不會送出教會名稱。',
  },
  'zh-Hans': {
    mobile: [
      '从没判断出来、你也没选过时，会先问你；离线的话先不统计也不问，连上网络后再判断。',
      '如果之前判断你不在欧洲，在重新判断出你在欧洲之前（包括离线或判断不出来时），会照原来的方式统计，也会附上教会 ID。',
      '选择存在这部手机上，6 个月后失效。在欧洲或从没判断出你在哪里时，会再问一次；已判断你不在欧洲时，关闭后不会失效。',
      '还没更新的旧版不会问，会照旧统计，也会附上教会 ID。',
      '刚安装的 App，第一次打开时可能还是旧版，这次会照旧统计；更新要下次打开才生效。',
      '更新后或选择失效后第一次打开、还没问到你之前，也可能发送安装或打开这类基本事件。',
      '“分享使用情况”只有在欧洲、从没判断出你在哪里，或你的选择还有效时才看得到；看不到又想关闭，请来信告诉我们。',
    ],
    notice: [
      '你的选择 6 个月后失效。在欧洲或从没判断出你在哪里时，会再问一次；已判断你不在欧洲时，关闭后不会失效。',
      '还没更新的旧版会照旧统计；刚安装的 App，第一次打开时可能还是旧版。',
      '之前判断不在欧洲的人，在重新判断出在欧洲之前，也会照旧统计。',
      '从没判断出你在哪里，或你的选择还有效时，才看得到“分享使用情况”；看不到又想关闭，请来信。',
    ],
    europe: '如果是因为离线，就先不统计也不问。',
    app: '从教会的链接打开时，标题可能是教会名称；在欧洲地区或判断不出你在哪里时，不会发送教会名称。',
  },
  en: {
    mobile: [
      'If it has never been able to tell and you haven’t made a choice, it asks you first; while you’re offline, it neither measures usage nor asks for the time being, and checks again once you’re back online.',
      'If it previously found you outside Europe, it keeps measuring as before, with the church ID attached, until it finds that you’re in Europe, including while you’re offline or it can’t tell.',
      'Your choice is kept on this phone and expires after 6 months. In Europe, or if the app has never been able to tell where you are, it then asks again; if it has found you outside Europe, turning it off doesn’t expire.',
      'Older versions that haven’t been updated don’t ask and still measure as before, with the church ID attached.',
      'A newly installed app may still be an older version the first time you open it, and that time it measures as before; the update takes effect the next time you open the app.',
      'The first time you open the app after an update, or after your choice expires, basic events such as install or open may also be sent before it has asked you.',
      'You’ll see “Share usage data” only in Europe, if the app has never been able to tell where you are, or while your choice is still valid; if you don’t see it and want this off, email us.',
    ],
    notice: [
      'Your choice expires after 6 months. In Europe, or if the app has never been able to tell where you are, it then asks again; if it has found you outside Europe, turning it off doesn’t expire.',
      'Older versions that haven’t been updated will keep measuring as before; a newly installed app may still be an older version the first time you open it.',
      'If the app previously found you outside Europe, it also keeps measuring as before until it finds that you’re in Europe.',
      'There, you’ll see “Share usage data” only if the app has never been able to tell where you are, or while your choice is still valid; if you don’t see it and want this off, email us.',
    ],
    europe: 'If that’s because you’re offline, we neither measure usage nor ask for the time being.',
    app: 'When you open it from a church’s link, the title may be the church’s name; in the European regions, or when we can’t tell where you are, the church’s name isn’t sent.',
  },
  ja: {
    mobile: [
      '一度も判断できておらず、選択もしていない場合は、先に確認します。オフラインの間は、ひとまず測定も確認も行わず、オンラインになってから判断し直します。',
      '以前にヨーロッパ以外と判断されていた場合は、ヨーロッパにいると改めて判断されるまで（オフラインのときや判断できないときを含む）、それまでどおり測定し、教会 ID も付けます。',
      '選択はこのスマートフォンに保存され、6 か月で失効します。ヨーロッパにいる場合や、地域を一度も判断できていない場合は、もう一度確認します。ヨーロッパ以外と判断されている場合、オフにした選択は失効しません。',
      '更新していない古いバージョンは確認を行わず、これまでどおり測定し、教会 ID も付けます。',
      'インストールしたばかりのアプリは、初めて開くときはまだ古いバージョンの場合があり、その初回はこれまでどおり測定します。更新は次に開いたときに有効になります。',
      '更新後または選択の失効後に初めて開いてから確認するまでの間にも、インストールや起動などの基本的なイベントが送信されることがあります。',
      '「使用状況を共有」が表示されるのは、ヨーロッパにいる場合、地域を一度も判断できていない場合、または選択が有効な間だけです。表示されず、オフにしたい場合は、メールでお知らせください。',
    ],
    notice: [
      '選択は 6 か月で失効します。ヨーロッパにいる場合や、地域を一度も判断できていない場合は、もう一度確認します。ヨーロッパ以外と判断されている場合、オフにした選択は失効しません。',
      '更新していない古いバージョンは、これまでどおり測定します。インストールしたばかりのアプリも、初めて開くときはまだ古いバージョンの場合があります。',
      '以前にヨーロッパ以外と判断されていた場合も、ヨーロッパにいると改めて判断されるまでは、これまでどおり測定します。',
      '「使用状況を共有」が表示されるのは、地域を一度も判断できていない場合か、選択が有効な間だけです。表示されず、オフにしたい場合はメールでお知らせください。',
    ],
    europe: 'オフラインのために判断できない場合は、ひとまず測定も確認も行いません。',
    app: '教会のリンクから開いた場合、タイトルが教会名になることがあります。ヨーロッパの地域にいる場合や地域を判断できない場合、教会名は送信しません。',
  },
  ko: {
    mobile: [
      '위치를 한 번도 판단하지 못했고 선택한 적도 없으면 먼저 묻습니다. 오프라인일 때는 우선 측정하지도 묻지도 않고, 다시 연결되면 판단합니다.',
      '전에 유럽 밖으로 판단된 경우에는 유럽에 있다고 다시 판단될 때까지(오프라인이거나 판단할 수 없을 때 포함) 전과 같이 측정하고 교회 ID도 덧붙입니다.',
      '선택은 이 휴대폰에 저장되고 6개월 뒤 만료됩니다. 유럽에 있거나 위치를 한 번도 판단하지 못했으면 다시 묻습니다. 유럽 밖으로 판단된 경우에는 꺼 둔 선택이 만료되지 않습니다.',
      '업데이트하지 않은 이전 버전은 묻지 않고 전과 같이 측정하며 교회 ID도 덧붙입니다.',
      '새로 설치한 앱도 처음 열 때는 이전 버전일 수 있으며, 처음 열 때는 전과 같이 측정합니다. 업데이트는 다음에 열 때 적용됩니다.',
      '업데이트한 뒤나 선택이 만료된 뒤 앱을 처음 열고 아직 묻기 전에도 설치나 실행 같은 기본 이벤트가 전송될 수 있습니다.',
      '‘사용 현황 공유’는 유럽에 있거나, 위치를 한 번도 판단하지 못했거나, 선택이 아직 유효할 때만 보입니다. 보이지 않는데 끄고 싶으시면 메일로 알려 주세요.',
    ],
    notice: [
      '선택은 6개월 뒤 만료됩니다. 유럽에 있거나 위치를 한 번도 판단하지 못했으면 다시 묻습니다. 유럽 밖으로 판단된 경우에는 꺼 둔 선택이 만료되지 않습니다.',
      '업데이트하지 않은 이전 버전은 전과 같이 측정합니다. 새로 설치한 앱도 처음 열 때는 이전 버전일 수 있습니다.',
      '전에 유럽 밖으로 판단된 경우에도 유럽에 있다고 다시 판단될 때까지는 전과 같이 측정합니다.',
      '이때 ‘사용 현황 공유’는 위치를 한 번도 판단하지 못했거나 선택이 아직 유효할 때만 보입니다. 보이지 않는데 끄고 싶으시면 메일로 알려 주세요.',
    ],
    europe: '오프라인이라서 판단할 수 없으면 우선 측정하지도 묻지도 않습니다.',
    app: '교회 링크로 열면 제목이 교회 이름일 수 있습니다. 유럽 지역에 있거나 위치를 판단할 수 없을 때는 교회 이름을 전송하지 않습니다.',
  },
  it: {
    mobile: [
      'Se non ci è mai riuscita e non hai fatto una scelta, te lo chiede prima; mentre sei offline, per il momento non misura l’utilizzo e non te lo chiede, e verifica di nuovo quando torni online.',
      'Se in precedenza risultavi fuori dall’Europa, l’app continua a misurare come prima, associando anche l’ID della chiesa, finché non rileva che sei in Europa, anche mentre sei offline o non riesce a capirlo.',
      'La scelta è salvata su questo telefono e scade dopo 6 mesi. In Europa, o se l’app non è mai riuscita a capire dove ti trovi, te lo chiede di nuovo; se risulti fuori dall’Europa, la disattivazione non scade.',
      'Le versioni precedenti non aggiornate non lo chiedono e continuano a misurare come prima, associando anche l’ID della chiesa.',
      'Un’app appena installata può essere ancora una versione precedente la prima volta che la apri, e quella volta misura come prima; l’aggiornamento ha effetto dall’apertura successiva.',
      'Inoltre, la prima volta che apri l’app dopo un aggiornamento o dopo la scadenza della scelta, eventi di base come l’installazione o l’apertura possono essere inviati prima che te lo chieda.',
      '«Condividi dati di utilizzo» compare solo in Europa, se l’app non è mai riuscita a capire dove ti trovi o finché la tua scelta è valida; se non lo vedi e vuoi disattivare la misurazione, scrivici.',
    ],
    notice: [
      'La scelta scade dopo 6 mesi. In Europa, o se l’app non è mai riuscita a capire dove ti trovi, te lo chiede di nuovo; se risulti fuori dall’Europa, la disattivazione non scade.',
      'Le versioni precedenti non aggiornate continueranno a misurare come prima; anche un’app appena installata può essere ancora una versione precedente la prima volta che la apri.',
      'Anche se in precedenza risultavi fuori dall’Europa, l’app continua a misurare come prima finché non rileva che sei in Europa.',
      'Lì «Condividi dati di utilizzo» compare solo se l’app non è mai riuscita a capire dove ti trovi o finché la tua scelta è valida; se non lo vedi e vuoi disattivare la misurazione, scrivici.',
    ],
    europe: 'Se il motivo è che sei offline, per il momento non misuriamo l’utilizzo e non te lo chiediamo.',
    app: 'Se la apri dal link di una chiesa, il titolo può essere il nome della chiesa; nelle aree europee, o quando non riusciamo a capire dove ti trovi, il nome della chiesa non viene inviato.',
  },
  de: {
    mobile: [
      'Konnte sie das noch nie ermitteln und hast du noch nicht gewählt, fragt sie dich zuerst; solange du offline bist, misst und fragt sie vorerst nicht und prüft es erneut, sobald du wieder online bist.',
      'Hat sie dich zuvor außerhalb Europas verortet, misst sie weiter wie zuvor, auch mit der Gemeinde-ID, bis sie feststellt, dass du in Europa bist; das gilt auch, wenn du offline bist oder sie es nicht ermitteln kann.',
      'Deine Auswahl wird auf diesem Handy gespeichert und läuft nach 6 Monaten ab. In Europa, oder wenn die App noch nie ermitteln konnte, wo du bist, fragt sie dann erneut; hat sie dich außerhalb Europas verortet, läuft das Ausschalten nicht ab.',
      'Ältere Versionen, die nicht aktualisiert wurden, fragen nicht und messen weiter wie bisher, auch mit der Gemeinde-ID.',
      'Eine neu installierte App kann beim ersten Öffnen noch eine ältere Version sein und misst dieses Mal wie bisher; die Aktualisierung wirkt erst beim nächsten Öffnen.',
      'Außerdem können beim ersten Öffnen nach einer Aktualisierung oder nach Ablauf deiner Auswahl einfache Ereignisse wie Installation oder Öffnen gesendet werden, bevor die App dich gefragt hat.',
      '„Nutzungsdaten teilen“ siehst du nur in Europa, wenn die App noch nie ermitteln konnte, wo du bist, oder solange deine Auswahl gültig ist. Siehst du es nicht und möchtest die Messung ausschalten, schreib uns.',
    ],
    notice: [
      'Deine Auswahl läuft nach 6 Monaten ab. In Europa, oder wenn die App noch nie ermitteln konnte, wo du bist, fragt sie dann erneut; hat sie dich außerhalb Europas verortet, läuft das Ausschalten nicht ab.',
      'Ältere Versionen, die nicht aktualisiert wurden, messen weiter wie bisher; auch eine neu installierte App kann beim ersten Öffnen noch eine ältere Version sein.',
      'Hat die App dich zuvor außerhalb Europas verortet, misst sie ebenfalls weiter wie bisher, bis sie feststellt, dass du in Europa bist.',
      'Dort siehst du „Nutzungsdaten teilen“ nur, wenn die App noch nie ermitteln konnte, wo du bist, oder solange deine Auswahl gültig ist. Siehst du es nicht und möchtest die Messung ausschalten, schreib uns.',
    ],
    europe: 'Liegt es daran, dass du offline bist, messen wir vorerst nicht und fragen auch nicht.',
    app: 'Öffnest du sie über den Link einer Gemeinde, kann der Titel der Name der Gemeinde sein; in den europäischen Regionen, oder wenn wir nicht ermitteln können, wo du bist, wird der Name der Gemeinde nicht gesendet.',
  },
  es: {
    mobile: [
      'Si nunca ha podido determinarlo y no has elegido, te pregunta primero; mientras estás sin conexión, por el momento no mide el uso ni pregunta, y vuelve a comprobarlo cuando recuperas la conexión.',
      'Si antes determinó que estabas fuera de Europa, sigue midiendo como antes, también con el ID de la iglesia, hasta que determine que estás en Europa, incluso mientras estás sin conexión o no puede saberlo.',
      'Tu elección se guarda en este teléfono y caduca a los 6 meses. En Europa, o si la app nunca ha podido determinar dónde estás, vuelve a preguntar; si determinó que estás fuera de Europa, la desactivación no caduca.',
      'Las versiones anteriores que no se hayan actualizado no preguntan y siguen midiendo como antes, también con el ID de la iglesia.',
      'Una app recién instalada puede ser todavía una versión anterior la primera vez que la abres, y esa vez mide como antes; la actualización se aplica la siguiente vez que la abres.',
      'Además, la primera vez que abres la app después de una actualización o de que caduque tu elección, pueden enviarse eventos básicos, como la instalación o la apertura, antes de que te pregunte.',
      'Solo verás «Compartir datos de uso» en Europa, si la app nunca ha podido determinar dónde estás o mientras tu elección siga vigente; si no lo ves y quieres desactivar la medición, escríbenos.',
    ],
    notice: [
      'Tu elección caduca a los 6 meses. En Europa, o si la app nunca ha podido determinar dónde estás, vuelve a preguntar; si determinó que estás fuera de Europa, la desactivación no caduca.',
      'Las versiones anteriores que no se hayan actualizado seguirán midiendo como hasta ahora; una app recién instalada puede ser todavía una versión anterior la primera vez que la abres.',
      'Si antes la app determinó que estabas fuera de Europa, también sigue midiendo como hasta ahora hasta que determine que estás en Europa.',
      'Allí solo verás «Compartir datos de uso» si la app nunca ha podido determinar dónde estás o mientras tu elección siga vigente; si no lo ves y quieres desactivar la medición, escríbenos.',
    ],
    europe: 'Si es porque estás sin conexión, por el momento no medimos el uso ni preguntamos.',
    app: 'Si la abres desde el enlace de una iglesia, el título puede ser el nombre de la iglesia; en las regiones europeas, o cuando no podemos determinar dónde estás, el nombre de la iglesia no se envía.',
  },
  'pt-PT': {
    mobile: [
      'Se nunca o conseguiu determinar e ainda não fez uma escolha, pergunta primeiro; enquanto estiver offline, para já não mede a utilização nem pergunta, e volta a verificar quando tiver ligação.',
      'Se antes determinou que estava fora da Europa, continua a medir como antes, também com o ID da igreja, até determinar que está na Europa, mesmo enquanto estiver offline ou não o conseguir saber.',
      'A sua escolha fica guardada neste telemóvel e expira ao fim de 6 meses. Na Europa, ou se a app nunca conseguiu determinar onde está, volta a perguntar; se determinou que está fora da Europa, a desativação não expira.',
      'As versões anteriores que não tenham sido atualizadas não perguntam e continuam a medir como antes, também com o ID da igreja.',
      'Uma app acabada de instalar pode ainda ser uma versão anterior na primeira vez que a abre e, dessa vez, mede como antes; a atualização só tem efeito na abertura seguinte.',
      'Além disso, na primeira vez que abre a app depois de uma atualização ou de a sua escolha expirar, podem ser enviados eventos básicos, como a instalação ou a abertura, antes de a app lhe perguntar.',
      'Só verá «Partilhar dados de utilização» na Europa, se a app nunca conseguiu determinar onde está ou enquanto a sua escolha for válida; se não o vir e quiser desativar a medição, escreva-nos.',
    ],
    notice: [
      'A sua escolha expira ao fim de 6 meses. Na Europa, ou se a app nunca conseguiu determinar onde está, volta a perguntar; se determinou que está fora da Europa, a desativação não expira.',
      'As versões anteriores que não tenham sido atualizadas continuam a medir como até aqui; uma app acabada de instalar pode ainda ser uma versão anterior na primeira vez que a abre.',
      'Se antes a app determinou que estava fora da Europa, também continua a medir como até aqui até determinar que está na Europa.',
      'Aí, só verá «Partilhar dados de utilização» se a app nunca conseguiu determinar onde está ou enquanto a sua escolha for válida; se não o vir e quiser desativar a medição, escreva-nos.',
    ],
    europe: 'Se for por estar offline, para já não medimos a utilização nem perguntamos.',
    app: 'Se a abrir a partir da ligação de uma igreja, o título pode ser o nome da igreja; nas regiões europeias, ou quando não conseguimos determinar onde está, o nome da igreja não é enviado.',
  },
};

for (const tag of TAGS) {
  describe(tag, () => {
    test('without dates: the policy in force, whatever the day, and no word of the change', () => {
      assert.doesNotMatch(now[tag], /id="upcoming"|partner-sites|<code>_ga|id="other-data"|id="usage-records"|privacy:|__PRIVACY/);
      assert.equal(updated(now[tag]), '2026-12-25');
      const built = { off: fingerprint(now[tag]), on: fingerprint(paying.now[tag]), deletion: fingerprint(deletion.now[tag]) };
      assert.deepEqual(built, IN_FORCE[tag], 'word for word the text in force');
    });

    test('announced: the notice with the day it takes effect, above the policy still in force', () => {
      const notice = NOTICE.exec(announced[tag])?.[0];
      assert.ok(notice, 'has the notice');
      assert.ok(notice.includes(`<time datetime="2027-01-12">${DAY[tag]}</time>`), notice.slice(0, 200));
      assert.equal(body(announced[tag].replace(NOTICE, '')), body(now[tag]), 'the rest is as before');
      assert.equal(updated(announced[tag]), '2026-12-25');
    });

    test('announced: up to the day before', () => {
      assert.match(policies(DATES, '2027-01-11')[tag], /id="upcoming"/);
    });

    test('before the day it is announced: not yet', () => {
      assert.equal(policies(DATES, '2027-01-03')[tag], now[tag]);
    });

    test('in effect: the new text, its date, and no notice', () => {
      const html = effective[tag];
      assert.doesNotMatch(html, /id="upcoming"|privacy:|__PRIVACY|[〔〕]/);
      assert.ok(html.includes(`<time datetime="2027-01-12">${DAY[tag]}</time>`));
      assert.match(html, /<h3 id="analytics">3\.6 /, "where the foot's Cookie settings leads");
      assert.match(html, /<code>_ga<\/code>/);
      assert.ok(html.includes(`href="https://policies.google.com/technologies/partner-sites?hl=${GOOGLE[tag]}"`), "Google's page on what it does with the data");
      assert.match(html, /<h3 id="europe">/);
      // Every place a link leads to on the page is there.
      for (const [, id] of html.matchAll(/href="#([^"]+)"/g)) assert.ok(html.includes(`id="${id}"`), id);
    });

    test('in effect: as many paragraphs and rows as in Traditional Chinese', () => {
      const shape = (html) => ['h2', 'h3', 'dt', 'li', 'code'].map((el) => body(html).split(`<${el}`).length);
      assert.deepEqual(shape(effective[tag]), shape(effective['zh-Hant']));
      const items = (html) => NOTICE.exec(html)[0].split('<li>').length;
      assert.equal(items(announced[tag]), items(announced['zh-Hant']));
    });

    test('the notice names the sections that change, and no others', () => {
      const [before, after] = [sections(now[tag]), sections(effective[tag])];
      const changed = [...after.keys()].filter((number) => number !== 'intro' && after.get(number) !== before.get(number));
      const [said] = /<\/ul>\s*<p>([^\n]*)<\/p>/.exec(NOTICE.exec(announced[tag])[0]).slice(1);
      // It names whole sections, some as a range ("1 to 8, and 10").
      const named = [...said.matchAll(/(\d+)(?:\D{1,5}(\d+))?/g)];
      const [[, from, to], [, last]] = named;
      assert.equal(named.length, 2, said);
      const all = Array.from({ length: to - from + 1 }, (_, i) => String(Number(from) + i));
      assert.deepEqual([...all, last], [...new Set(changed.map((number) => number.split('.')[0]))]);
    });

    test('in effect: what else is stored, and the records of use, each a section of its own', () => {
      assert.match(effective[tag], /<h3 id="other-data">3\.15 [\s\S]*<h3 id="usage-records">3\.16 [\s\S]*<h2 id="visibility">4\. /);
    });

    test('in effect: every section referred to is there, under the number the link says', () => {
      const html = body(effective[tag]);
      const there = new Set(sections(effective[tag]).keys());
      const referred = references(html);
      assert.ok(referred.length >= 15, `${referred.length} references`);
      // 3.14 is there only while the site takes payments.
      for (const number of referred) assert.ok(there.has(number) || number === '3.14', number);
      const paid = new Set(sections(paying.effective[tag]).keys());
      for (const number of references(body(paying.effective[tag]))) assert.ok(paid.has(number), `${number}, with payments on`);
      for (const [, id, text] of html.matchAll(/<a href="#([^"]+)">([^<]*)<\/a>/g)) {
        const [number] = references(text);
        assert.match(html, new RegExp(`<h\\d id="${id}">${number}\\.? `), text);
      }
    });

    test('in effect: each section gives the same numbers, and refers to the same sections, as in Traditional Chinese', () => {
      const [mine, zh] = [sections(effective[tag]), sections(effective['zh-Hant'])];
      for (const number of ['2', '3.3', '3.7', '3.10', '3.12', '3.13', '3.15', '3.16', '4', '5', '6']) {
        assert.deepEqual(numbers(mine.get(number)), numbers(zh.get(number)), number);
        assert.deepEqual(references(mine.get(number)).sort(), references(zh.get(number)).sort(), number);
      }
    });

    test('in effect, with payments on: 3.14 and ECPay, and the rest as without', () => {
      const [on, off] = [sections(paying.effective[tag]), sections(effective[tag])];
      const differ = [...on.keys()].filter((number) => on.get(number) !== off.get(number));
      assert.deepEqual(differ, ['3.14', '5']);
      const zh = sections(paying.effective['zh-Hant']);
      for (const number of differ) assert.deepEqual(numbers(on.get(number)), numbers(zh.get(number)), number);
    });

    test('in effect: how long a church’s records are kept is a list', () => {
      assert.equal(sections(effective[tag]).get('3.3').split('<li>').length - 1, 6);
    });

    test('in effect: leads, pastors, the office and admins may all hear how a cover or swap request ends', () => {
      const covers = sections(effective[tag]).get('3.15').split('<li>')[5];
      const said = covers.split(/(?<=[。；])|(?<=[.;]) /).find((sentence) => OVERSEERS[tag].every((who) => sentence.toLowerCase().includes(who.toLowerCase())));
      assert.ok(said, covers);
    });

    test('in effect: with nobody named to ask, the others serving that day hear who can’t', () => {
      assert.match(sections(effective[tag]).get('3.15').split('<li>')[5], NOBODY_ASKED[tag]);
    });

    test('in effect: the calendar’s requests are no longer logged', () => {
      assert.match(sections(now[tag]).get('3.13'), /Google Cloud Logging/);
      assert.doesNotMatch(sections(effective[tag]).get('3.13'), /Google Cloud Logging|30/);
    });

    test('in effect: where Shorebird and Resend process data, and what Resend relies on', () => {
      assert.match(sections(effective[tag]).get('2'), /Shorebird[^.。]*Resend[^.。]*[.。].*href="https:\/\/resend\.com\/legal\/dpa"/);
    });

    test('how to delete an account: says what the policy’s section 6 does', () => {
      const policy = sections(effective[tag]).get('6');
      const page = body(deletion.effective[tag]);
      const text = (html) => html.replace(/<[^>]*>/g, '').trim();
      const lists = (html) => [...html.matchAll(/<ul>(.*?)<\/ul>/g)].map(([, list]) => [...list.matchAll(/<li>(.*?)<\/li>/g)].map(([, item]) => item));
      const [gone, kept] = lists(page);
      // The list of what a church keeps, down to who hasn't been answered yet.
      const [, records] = /^(.*?)[.。]/.exec(text(kept[0].replace(/^<strong>.*?<\/strong>[:：]? ?/, '')));
      assert.ok(records.length > 60, records);
      assert.ok(text(policy).toLowerCase().includes(records.toLowerCase()), records);
      // The last two of what goes: the same, but for what the page adds in brackets.
      const plain = (item) => text(item).replace(/ ?[（(].*?[)）]/g, '');
      assert.deepEqual(gone.slice(-2).map(plain), lists(policy)[0].slice(-2).map(plain));
      // The church that goes with its last account: the last sentence under the steps in the app.
      const alone = /<\/ol>.*?<p>(.*?)<\/p>/.exec(page)[1].split(/(?<=。)|(?<=\.) /).filter(Boolean).at(-1);
      assert.match(alone, /30/);
      assert.ok(policy.includes(alone), alone);
    });

    test('how to delete an account: changes the day the policy does, and not before', () => {
      assert.doesNotMatch(deletion.now[tag], /privacy:|__PRIVACY|usage-records/);
      assert.equal(updated(deletion.now[tag]), '2026-10-13');
      assert.ok(deletion.now[tag].includes(PLAIN[tag]));
      assert.equal(deletion.announced[tag], deletion.now[tag]);
      const html = deletion.effective[tag];
      assert.doesNotMatch(html, /privacy:|__PRIVACY/);
      assert.equal(updated(html), '2027-01-12');
      assert.ok(html.includes(`>${DAY[tag]}</time>`));
      const link = /href="([^"]*)#usage-records"/.exec(html);
      assert.equal(link?.[1], sitePath(tag, '/privacy'));
      const shape = (page) => ['h2', 'li'].map((el) => body(page).split(`<${el}`).length);
      assert.deepEqual(shape(html), shape(deletion.effective['zh-Hant']));
      const said = (page) => numbers(body(page).replace(/<time[^>]*>[^<]*<\/time>/g, ''));
      assert.deepEqual(said(html), said(deletion.effective['zh-Hant']));
    });

    test('in effect: names stay on schedules with the account ID, which no page calls plain text', () => {
      assert.ok(!body(effective[tag]).includes(PLAIN[tag]));
      assert.ok(!body(deletion.effective[tag]).includes(PLAIN[tag]));
    });

    test('in effect: in Europe the mobile apps ask first too, on the strength of consent, without the church ID', () => {
      const html = effective[tag];
      assert.ok(row(tag, 'app').includes(MOBILE[tag]), 'who leaves out the church ID');
      assert.match(row(tag, 'mobile'), /iOS.*Android.*\bIP\b/, 'how the app tells where it is');
      assert.ok(sections(html).get('2').includes(MOBILE[tag]), 'section 2 says so too');
      assert.equal(references(sections(html).get('2')).filter((number) => number === '3.6').length, 2, 'which regions, and the exceptions');
      const europe = /<h3 id="europe">[\s\S]*?(?=<h2)/.exec(html)[0];
      assert.equal(europe.split(MOBILE[tag]).length - 1, 2, 'how to withdraw, and the legal basis');
    });

    test('in effect: the mobile apps’ switch, by the name and on the page the app has it', () => {
      const notice = NOTICE.exec(announced[tag])[0].split('\n').find((line) => /iOS.*Android/.test(line));
      for (const text of [row(tag, 'mobile'), notice]) {
        assert.equal(text.split(ARB[tag].shareUsage).length, 3, 'where to change it, and who sees it');
        assert.ok(text.includes(ARB[tag].about), ARB[tag].about);
      }
    });

    test('in effect: when the apps count without having asked, word for word', () => {
      const notice = NOTICE.exec(announced[tag])[0];
      for (const said of SAYS[tag].mobile) assert.ok(row(tag, 'mobile').includes(said), said);
      for (const said of SAYS[tag].notice) assert.ok(notice.includes(said), said);
      assert.ok(row(tag, 'europe').includes(SAYS[tag].europe), SAYS[tag].europe);
    });

    test('in effect: a page’s title is sent, and when it is not the church’s name', () => {
      assert.ok(row(tag, 'app').includes(SAYS[tag].app), SAYS[tag].app);
    });

    test('in effect: cookies and choices last 6 months, analytics data 14', () => {
      const months = (text) => [...text.matchAll(MONTHS)].map(([, number]) => Number(number));
      assert.deepEqual(months(sections(effective[tag]).get('3.6')), [6, 6, 6, 14]);
      assert.deepEqual(months(NOTICE.exec(announced[tag])[0]), [6, 6, 6]);
    });

    test('in effect: the language and the browser are among what the app sends', () => {
      const app = row(tag, 'app');
      assert.ok(app.includes(LANGUAGE[tag]), app);
      assert.ok(app.includes(BROWSER[tag]), app);
      const noticed = NOTICE.exec(announced[tag])[0].split('\n').find((line) => line.includes(LANGUAGE[tag]));
      assert.ok(noticed?.includes(BROWSER[tag]), 'the notice says so too');
    });

    test('in effect: support in the app says what goes to Google Analytics', () => {
      assert.match(sections(effective[tag]).get('3.11'), /Google Analytics.*href="#analytics"/);
      assert.doesNotMatch(sections(now[tag]).get('3.11'), /Google Analytics/);
    });
  });
}

describe('the dates', () => {
  test('one without the other stops the build', () => {
    assert.throws(() => policies({ announced: null, effective: '2027-01-12' }, '2027-01-12'), /PRIVACY_NEXT/);
    assert.throws(() => policies({ announced: '2027-01-04', effective: null }, '2027-01-04'), /PRIVACY_NEXT/);
  });

  test('a placeholder, or a day there is not, stops the build', () => {
    for (const effective of ['YYYY-MM-DD', '2027-1-12', '2027-02-30']) assert.throws(() => policies({ announced: '2027-01-04', effective }, '2027-01-04'), /PRIVACY_NEXT/, effective);
  });

  test('fewer than 7 whole days of notice, as section 10 promises, stops the build', () => {
    assert.throws(() => policies({ announced: '2027-01-04', effective: '2027-01-11' }, '2027-01-04'), /7/);
    assert.doesNotThrow(() => policies({ announced: '2027-02-25', effective: '2027-03-05' }, '2027-02-25'));
  });
});

describe('the day it is', () => {
  test("Taipei's, not UTC's", () => {
    // Taipei's January 4 starts at 16:00 UTC on the 3rd.
    for (const [clock, shown] of [['2027-01-03T15:59:00Z', false], ['2027-01-03T16:00:00Z', true]]) {
      mock.timers.enable({ apis: ['Date'], now: Date.parse(clock) });
      try {
        assert.equal(policies(DATES)['zh-Hant'].includes('id="upcoming"'), shown, clock);
      } finally {
        mock.timers.reset();
      }
    }
  });
});

describe('the markers', () => {
  const page = `<p>a</p>
    <!-- privacy:now -->
    <p>old</p>
    <!-- /privacy:now -->
    <!-- privacy:next -->
    <p>new</p>
    <!-- /privacy:next -->
    <p>b</p>
    <!-- privacy:now -->
    <p>old 2</p>
    <!-- /privacy:now -->
    <!-- privacy:next -->
    <p>new 2</p>
    <!-- /privacy:next -->
`;
  const PHASES = ['now', 'upcoming', 'next'];

  test('well paired: one text or the other', () => {
    assert.deepEqual(privacyParts(page, 'now').match(/<p>.*<\/p>/g), ['<p>a</p>', '<p>old</p>', '<p>b</p>', '<p>old 2</p>']);
    assert.deepEqual(privacyParts(page, 'next').match(/<p>.*<\/p>/g), ['<p>a</p>', '<p>new</p>', '<p>b</p>', '<p>new 2</p>']);
  });

  test('a word that ends in privacy: is no marker', () => {
    assert.equal(privacyParts('<p>La privacy: note</p>\n', 'now'), '<p>La privacy: note</p>\n');
  });

  // Every marker in turn, so the last of a kind (nothing after it to pair with) is among them.
  const markers = [...page.matchAll(/<!-- (\/?)privacy:(\w+) -->\n/g)];
  const broken = (marker, instead) => page.slice(0, marker.index) + instead + page.slice(marker.index + marker[0].length);

  test('a mistyped one stops the build', () => {
    for (const marker of markers) {
      for (const phase of PHASES) assert.throws(() => privacyParts(broken(marker, `<!-- ${marker[1]}privacy:nxt -->\n`), phase), /privacy:/, `${marker[0]} at ${marker.index}, ${phase}`);
    }
    for (const phase of PHASES) {
      assert.throws(() => privacyParts(page.replaceAll('privacy:next', 'privacy:nxt'), phase), /privacy:/, 'both of a pair');
      assert.throws(() => privacyParts(page.replaceAll('<!-- privacy:next', '<!--privacy:next'), phase), /privacy:/, 'without the space');
    }
  });

  test('a missing start or end stops the build', () => {
    for (const marker of markers) {
      for (const phase of PHASES) assert.throws(() => privacyParts(broken(marker, ''), phase), /privacy:/, `no ${marker[0]} at ${marker.index}, ${phase}`);
    }
  });
});
