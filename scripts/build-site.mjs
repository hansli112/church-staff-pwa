// Builds the website into <out>: the landing page, the support page, the
// blog and the legal pages, with one shared header and footer, in every
// language of LANGUAGES. Prints the path of every page search engines may
// list, for the sitemap.
//
//   node scripts/build-site.mjs <out> --origin https://marthasit.com --project marthasit [--payments on|off] [--consent on|off]
//   [--region-url /region.json] [--analytics on|off --measurement-id G-…]
//
// --consent (default off) asks for cookie consent (landing/consent.js, its
// looks landing/consent.css): on every page but the support page (it takes
// payments) and the 404 page, and in the app's page (app.html); and 「Cookie
// 設定」 at the foot of pages.
//
// --analytics (default off) counts the website's visitors in GA4 under
// --measurement-id (landing/analytics.js), on the pages the consent box is
// on, and only with it (--consent on): it asks that box. On the production
// site only once the privacy policy that says so is in effect
// (--check-counting: whether it is). From then on the production site needs
// the box and the region site, as that policy says too (--check-asking fails
// once it is in effect: for a deploy without them).
//
// --payments (default off) turns on 線上支持 on the support page: the
// amount picker and ECPay. Pages mark what shows only one way with
// <!-- payments:on --> … <!-- /payments:on --> and the same for off; with
// it off the support page only says 線上支持即將開放. Every other comment is
// left out of what is built.
//
// Pages in landing/ mark where the shared parts go with <!-- site-header -->,
// <!-- site-footer --> and (in pages with their own footer) <!-- site-languages -->,
// and use __ORIGIN__ / __FIREBASE_PROJECT__ for what differs between
// projects. Blog posts are landing/blog/<path>.md and start with front matter:
//   ---
//   title: 第一次使用：建立教會、邀請同工
//   date: 2026-10-07
//   description: 一兩句摘要，列表和搜尋結果會顯示
//   updated: 2026-12-29   (only once the post has changed much since)
//   section: scheduling   (about scheduling itself; else listed under using the app)
//   ---
//
// Search engines read each post as an article (its dates and first picture,
// also the picture a link to it shows), and the sitemap says when it last
// changed (updated, else date).
//
// A YouTube video goes in a post as an image whose address is youtube:<id>
// and whose title is the day it was published:
//   ![排了幾次](youtube:<id> "2027-01-13")
//
// A clip of the app (tools/e2e/record.mjs, landing/media/<language>/) goes
// in a page or a post as an image whose address is media:<clip>:
//   ![排好幾週，再按完成](media:plan)
// It plays, muted and over and over, while it is on screen; for a visitor
// who asks for less motion it waits, with the player's buttons, to be played.
// A picture of the app, where one is as clear, is shot:<name>, the
// language's <name>.jpg (a clip's still, or one of record.mjs's stills):
//   ![按建立邀請連結，連結已複製](shot:start-invite)
//
// A template to download (landing/downloads/<language>/, made by
// tools/templates/make.py) is a link whose address is download:<name> and
// whose title is what the file is saved as:
//   [下載服事表範本](download:church-serving-schedule "教會服事表範本")
//
// Languages: Traditional Chinese is landing/ itself, at the site's root;
// each other language is landing/<tag>/, the same files translated, at
// /<tag>/ (functions/src/languages.ts's sitePath). Every page says where its
// other languages are, and sends a visitor to the one their browser asks
// for, as the app picks its language, until they pick one at the foot of
// a page. A page need not be in every language: a post written first for
// Chinese readers is only in landing/blog/ and landing/zh-Hans/blog/. A page
// lists and links only the languages it is in.
//
// Store links say where a download came from: the guide or page they are on,
// or, for a visitor who comes with ?utm_source= of one of the social
// accounts, that platform (STORE_SOURCE).
//
// A page with <meta name="robots" content="noindex"> (how to delete an
// account) is built but left out of the sitemap.
import { copyFileSync, cpSync, existsSync, mkdirSync, readFileSync, readdirSync, realpathSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { basename, dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { scriptPolicy } from './csp.mjs';
import { DEFAULT_REGION_URL, regionOrigin } from './region-url.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
// The day the privacy policy in force took effect; its pages say
// __PRIVACY_EFFECTIVE__.
export const PRIVACY_EFFECTIVE = '2026-12-25';
// The next change to it, as YYYY-MM-DD in Taipei: the day the notice goes up
// (the day it is deployed: put it off if the deploy is) and the day the
// change takes effect, over 7 whole days later. The pages mark what shows
// when with <!-- privacy:now -->, <!-- privacy:upcoming --> (the notice, which
// says __PRIVACY_NEXT__) and <!-- privacy:next -->, each to its
// <!-- /privacy:… -->. While these are null no build has the notice or the
// new text. Once in effect: move effective to PRIVACY_EFFECTIVE, back to
// null here, and leave only the new text in the pages.
// No dates before the patches that ask first in Europe are out (stable) for
// every version of the iOS and Android apps still in use: the new text and the
// notice say they do. No need to wait for the next version in the stores.
// The app's 新功能 lists the notice too: the same days in privacyChange
// (app/lib/domain/whats_new_list.dart).
export const PRIVACY_NEXT = { announced: null, effective: null };
const landing = join(root, 'landing');
const { marked } = createRequire(join(landing, 'package.json'))('marked');
// A guide's link off the site (Cloud Shell, GitHub) or to the web app opens a
// new tab, so the guide stays open to follow beside it.
marked.use({
  hooks: { postprocess: (html) => html.replace(/<a href="(https?:\/\/[^"]*|\/home)"/g, '<a href="$1" target="_blank" rel="noopener"') },
});

/** The picture links to the site show (the app's icon, app/web/icons/Icon-maskable-512.png), at the site's root. */
const OG_IMAGE = 'og-image.png';

/** 「Cookie 設定」 at the foot of pages, as consent.js titles its box. */
const COOKIE_SETTINGS = {
  'zh-Hant': 'Cookie 設定', 'zh-Hans': 'Cookie 设置', en: 'Cookie settings', ja: 'Cookie の設定', ko: '쿠키 설정',
  it: 'Impostazioni cookie', de: 'Cookie-Einstellungen', es: 'Configuración de cookies', 'pt-PT': 'Definições de cookies',
};

/** Where 「Cookie 設定」 leads: without the script (the support page), the privacy policy. */
const cookieLink = (language, attribute = ' data-cookie-settings') =>
  `<a href="${sitePath(language, '/privacy')}#analytics"${attribute}>${COOKIE_SETTINGS[language]}</a>`;

const zhDate = (iso) => {
  const [y, m, d] = iso.split('-').map(Number);
  return `${y} 年 ${m} 月 ${d} 日`;
};
const EN_MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const IT_MONTHS = ['gennaio', 'febbraio', 'marzo', 'aprile', 'maggio', 'giugno', 'luglio', 'agosto', 'settembre', 'ottobre', 'novembre', 'dicembre'];
const DE_MONTHS = ['Januar', 'Februar', 'März', 'April', 'Mai', 'Juni', 'Juli', 'August', 'September', 'Oktober', 'November', 'Dezember'];
const ES_MONTHS = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];
const PT_MONTHS = ['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'];

/** The website's languages, as the app's (functions/src/languages.ts); what the shared parts say in each. */
export const LANGUAGES = {
  'zh-Hant': {
    label: '繁體中文',
    notFound: '找不到頁面',
    goHome: '回首頁',
    ogLocale: 'zh_TW',
    appName: '馬大別忙',
    nav: '網站',
    features: '功能',
    blog: '教學',
    support: '支持',
    openApp: '開啟網頁版',
    foot: '頁尾',
    home: '首頁',
    posts: '教學文章',
    supportUs: '支持馬大別忙',
    privacy: '隱私權政策',
    terms: '服務條款',
    issues: '問題回報',
    contact: '聯絡我們',
    line: 'LINE 社群',
    whatsApp: 'WhatsApp 群組',
    social: '社群',
    follow: '追蹤我們',
    help: '幫助',
    policies: '政策',
    operator: '本服務由個人營運。',
    languages: '語言',
    blogTitle: '教學文章｜馬大別忙',
    blogDescription: '馬大別忙的使用教學：建立教會、邀請同工、安排服事表。',
    blogLead: '馬大別忙怎麼用，一篇講一件事。',
    scheduling: '排服事',
    usingTheApp: '使用教學',
    postTitle: (title) => `${title}｜馬大別忙`,
    date: zhDate,
  },
  'zh-Hans': {
    label: '简体中文',
    notFound: '找不到页面',
    goHome: '返回首页',
    ogLocale: 'zh_CN',
    appName: '马大别忙',
    nav: '网站',
    features: '功能',
    blog: '教学',
    support: '支持',
    openApp: '打开网页版',
    foot: '页脚',
    home: '首页',
    posts: '教学文章',
    supportUs: '支持马大别忙',
    privacy: '隐私政策',
    terms: '服务条款',
    issues: '问题反馈',
    contact: '联系我们',
    line: 'LINE 社群',
    whatsApp: 'WhatsApp 群组',
    social: '社交媒体',
    follow: '关注我们',
    help: '帮助',
    policies: '政策',
    operator: '本服务由个人运营。',
    languages: '语言',
    blogTitle: '教学文章｜马大别忙',
    blogDescription: '马大别忙的使用教学：建立教会、邀请同工、安排服事表。',
    blogLead: '马大别忙怎么用，一篇讲一件事。',
    scheduling: '排服事',
    usingTheApp: '使用教学',
    postTitle: (title) => `${title}｜马大别忙`,
    date: zhDate,
  },
  en: {
    label: 'English',
    notFound: 'Page not found',
    goHome: 'Go to the home page',
    ogLocale: 'en_US',
    appName: 'Martha, sit',
    nav: 'Site',
    features: 'Features',
    blog: 'Guides',
    support: 'Support',
    openApp: 'Open web app',
    foot: 'Footer',
    home: 'Home',
    posts: 'Guides',
    supportUs: 'Support Martha, sit',
    privacy: 'Privacy Policy',
    terms: 'Terms of Service',
    issues: 'Report a problem',
    contact: 'Contact us',
    line: 'LINE community',
    whatsApp: 'WhatsApp group',
    social: 'Social media',
    help: 'Help',
    policies: 'Legal',
    operator: 'Run by one person.',
    languages: 'Language',
    blogTitle: 'Guides | Martha, sit',
    blogDescription: 'How to use Martha, sit: set up your church, invite your team, and plan the schedule.',
    blogLead: 'How Martha, sit works, one thing at a time.',
    scheduling: 'Scheduling',
    usingTheApp: 'Using the app',
    postTitle: (title) => `${title} | Martha, sit`,
    date: (iso) => {
      const [y, m, d] = iso.split('-').map(Number);
      return `${EN_MONTHS[m - 1]} ${d}, ${y}`;
    },
  },
  ja: {
    label: '日本語',
    notFound: 'ページが見つかりません',
    goHome: 'ホームに戻る',
    ogLocale: 'ja_JP',
    appName: 'マルタ、ひと休み',
    nav: 'サイト',
    features: '機能',
    blog: '使い方',
    support: '応援',
    openApp: 'Web版を開く',
    foot: 'フッター',
    home: 'ホーム',
    posts: '使い方ガイド',
    supportUs: '「マルタ、ひと休み」を応援',
    privacy: 'プライバシーポリシー',
    terms: '利用規約',
    issues: '不具合の報告',
    contact: 'お問い合わせ',
    line: 'LINE オープンチャット',
    whatsApp: 'WhatsApp グループ',
    social: 'SNS',
    help: 'ヘルプ',
    policies: '規約',
    operator: '個人で運営しています。',
    languages: '言語',
    blogTitle: '使い方ガイド｜マルタ、ひと休み',
    blogDescription: 'マルタ、ひと休みの使い方：教会の作成、メンバーの招待、奉仕表の作成。',
    blogLead: 'マルタ、ひと休みの使い方を、1回にひとつずつ。',
    scheduling: '奉仕表づくり',
    usingTheApp: 'アプリの使い方',
    postTitle: (title) => `${title}｜マルタ、ひと休み`,
    date: (iso) => {
      const [y, m, d] = iso.split('-').map(Number);
      return `${y}年${m}月${d}日`;
    },
  },
  ko: {
    label: '한국어',
    notFound: '페이지를 찾을 수 없어요',
    goHome: '홈으로 가기',
    ogLocale: 'ko_KR',
    appName: '마르다의 쉼표',
    nav: '사이트',
    features: '기능',
    blog: '사용법',
    support: '후원',
    openApp: '웹 버전 열기',
    foot: '바닥글',
    home: '홈',
    posts: '사용 가이드',
    supportUs: '마르다의 쉼표 후원하기',
    privacy: '개인정보처리방침',
    terms: '서비스 이용약관',
    issues: '문제 신고',
    contact: '문의하기',
    line: 'LINE 오픈채팅',
    whatsApp: 'WhatsApp 그룹',
    social: '소셜 미디어',
    help: '도움말',
    policies: '약관',
    operator: '개인이 운영하는 서비스예요.',
    languages: '언어',
    blogTitle: '사용 가이드 | 마르다의 쉼표',
    blogDescription: '마르다의 쉼표 사용법: 교회 만들기, 멤버 초대, 봉사표 만들기.',
    blogLead: '마르다의 쉼표 사용법을 한 번에 하나씩 알려 드려요.',
    scheduling: '봉사표 짜기',
    usingTheApp: '앱 사용법',
    postTitle: (title) => `${title} | 마르다의 쉼표`,
    date: (iso) => {
      const [y, m, d] = iso.split('-').map(Number);
      return `${y}년 ${m}월 ${d}일`;
    },
  },
  it: {
    label: 'Italiano',
    notFound: 'Pagina non trovata',
    goHome: 'Torna alla home',
    ogLocale: 'it_IT',
    appName: 'Martha, sit',
    nav: 'Sito',
    features: 'Funzioni',
    blog: 'Guide',
    support: 'Sostieni',
    openApp: 'Apri la versione web',
    foot: 'Piè di pagina',
    home: 'Home',
    posts: 'Guide',
    supportUs: 'Sostieni Martha, sit',
    privacy: 'Informativa sulla privacy',
    terms: 'Termini di servizio',
    issues: 'Segnala un problema',
    contact: 'Contattaci',
    line: 'Community LINE',
    whatsApp: 'Gruppo WhatsApp',
    social: 'Social',
    help: 'Aiuto',
    policies: 'Note legali',
    operator: 'Gestito da una sola persona.',
    languages: 'Lingua',
    blogTitle: 'Guide | Martha, sit',
    blogDescription: 'Come usare Martha, sit: creare la chiesa, invitare il team e organizzare i turni.',
    blogLead: 'Come funziona Martha, sit, una cosa alla volta.',
    scheduling: 'Organizzare i turni',
    usingTheApp: 'Usare l’app',
    postTitle: (title) => `${title} | Martha, sit`,
    date: (iso) => {
      const [y, m, d] = iso.split('-').map(Number);
      return `${d} ${IT_MONTHS[m - 1]} ${y}`;
    },
  },
  de: {
    label: 'Deutsch',
    notFound: 'Seite nicht gefunden',
    goHome: 'Zur Startseite',
    ogLocale: 'de_DE',
    appName: 'Martha, sit',
    nav: 'Website',
    features: 'Funktionen',
    blog: 'Anleitungen',
    support: 'Unterstützen',
    openApp: 'Web-App öffnen',
    foot: 'Fußbereich',
    home: 'Start',
    posts: 'Anleitungen',
    supportUs: 'Martha, sit unterstützen',
    privacy: 'Datenschutzerklärung',
    terms: 'Nutzungsbedingungen',
    issues: 'Problem melden',
    contact: 'Kontakt',
    line: 'LINE-Community',
    whatsApp: 'WhatsApp-Gruppe',
    social: 'Soziale Medien',
    help: 'Hilfe',
    policies: 'Rechtliches',
    operator: 'Betrieben von einer Einzelperson.',
    languages: 'Sprache',
    blogTitle: 'Anleitungen | Martha, sit',
    blogDescription: 'So nutzt du Martha, sit: Gemeinde einrichten, Team einladen und Dienstpläne erstellen.',
    blogLead: 'Wie Martha, sit funktioniert, Schritt für Schritt.',
    scheduling: 'Dienstplanung',
    usingTheApp: 'Die App nutzen',
    postTitle: (title) => `${title} | Martha, sit`,
    date: (iso) => {
      const [y, m, d] = iso.split('-').map(Number);
      return `${d}. ${DE_MONTHS[m - 1]} ${y}`;
    },
  },
  es: {
    label: 'Español',
    notFound: 'Página no encontrada',
    goHome: 'Volver al inicio',
    ogLocale: 'es_ES',
    appName: 'Martha, sit',
    nav: 'Sitio',
    features: 'Funciones',
    blog: 'Guías',
    support: 'Apoyar',
    openApp: 'Abrir la versión web',
    foot: 'Pie de página',
    home: 'Inicio',
    posts: 'Guías',
    supportUs: 'Apoya Martha, sit',
    privacy: 'Política de privacidad',
    terms: 'Términos del servicio',
    issues: 'Informar de un problema',
    contact: 'Contacto',
    line: 'Comunidad de LINE',
    whatsApp: 'Grupo de WhatsApp',
    social: 'Redes sociales',
    help: 'Ayuda',
    policies: 'Legal',
    operator: 'Lo gestiona una sola persona.',
    languages: 'Idioma',
    blogTitle: 'Guías | Martha, sit',
    blogDescription: 'Cómo usar Martha, sit: crear la iglesia, invitar al equipo y organizar la programación.',
    blogLead: 'Cómo funciona Martha, sit, una cosa cada vez.',
    scheduling: 'Organizar la programación',
    usingTheApp: 'Usar la app',
    postTitle: (title) => `${title} | Martha, sit`,
    date: (iso) => {
      const [y, m, d] = iso.split('-').map(Number);
      return `${d} de ${ES_MONTHS[m - 1]} de ${y}`;
    },
  },
  'pt-PT': {
    label: 'Português',
    notFound: 'Página não encontrada',
    goHome: 'Voltar ao início',
    ogLocale: 'pt_PT',
    appName: 'Martha, sit',
    nav: 'Site',
    features: 'Funcionalidades',
    blog: 'Guias',
    support: 'Apoiar',
    openApp: 'Abrir a versão web',
    foot: 'Rodapé',
    home: 'Início',
    posts: 'Guias',
    supportUs: 'Apoiar o Martha, sit',
    privacy: 'Política de privacidade',
    terms: 'Termos de utilização',
    issues: 'Comunicar um problema',
    contact: 'Contactos',
    line: 'Comunidade LINE',
    whatsApp: 'Grupo de WhatsApp',
    social: 'Redes sociais',
    help: 'Ajuda',
    policies: 'Legal',
    operator: 'Gerido por uma só pessoa.',
    languages: 'Idioma',
    blogTitle: 'Guias | Martha, sit',
    blogDescription: 'Como usar o Martha, sit: criar a igreja, convidar a equipa e organizar a escala.',
    blogLead: 'Como funciona o Martha, sit, uma coisa de cada vez.',
    scheduling: 'Organizar a escala',
    usingTheApp: 'Usar a app',
    postTitle: (title) => `${title} | Martha, sit`,
    date: (iso) => {
      const [y, m, d] = iso.split('-').map(Number);
      return `${d} de ${PT_MONTHS[m - 1]} de ${y}`;
    },
  },
};
const TAGS = Object.keys(LANGUAGES);


/** [page] (/support, /blog/x/) in [language]. */
export const sitePath = (language, page) => (language === 'zh-Hant' ? page : `/${language}${page}`);
const sourceDir = (language) => (language === 'zh-Hant' ? landing : join(landing, language));

/**
 * The language the app would show a browser asking for [tag], or null when
 * it speaks none of it: app/lib/core/languages.dart's AppLanguage.of, kept
 * to testdata/languages.json (scripts/test/build-site.test.mjs). Runs in the
 * page, so plain old JavaScript.
 */
export function speaks(tag) {
  var parts = String(tag).toLowerCase().split(/[-_]/);
  var rest = parts.slice(1);
  if (['en', 'ja', 'ko', 'it', 'de', 'es'].indexOf(parts[0]) >= 0) return parts[0];
  if (parts[0] === 'pt') return 'pt-PT';
  // Cantonese (yue) is written as Chinese is.
  if (parts[0] !== 'zh' && parts[0] !== 'yue') return null;
  var script = rest.filter(function (p) { return p.length === 4; })[0];
  var region = rest.filter(function (p) { return p.length === 2; })[0];
  return script === 'hans' || (!script && ['cn', 'sg', 'my'].indexOf(region) >= 0) ? 'zh-Hans' : 'zh-Hant';
}

/** The website's language for this browser: the first it asks for that the website has, else English. Runs in the page, with [speaks]. */
function browserLanguage() {
  var langs = navigator.languages && navigator.languages.length ? navigator.languages : [navigator.language || ''];
  for (var i = 0; i < langs.length; i++) if (speaks(langs[i])) return speaks(langs[i]);
  return 'en';
}
/** Both, as a page's script has them. */
const LANGUAGE_SCRIPT = [speaks, browserLanguage].map((f) => f.toString().replace(/\n/g, '\n  ')).join('\n  ');

/**
 * Sends the visitor to [pages][their language]: the one they picked at the
 * foot of a page (or the app asked for with ?lang=), else their browser's,
 * else English. Search engines stay
 * (each page lists the others for them).
 *
 * [counts]: the page is counted in GA4, which would then see this page as
 * where they came from. The site they did come from goes along in the
 * address (its name only), and landing/analytics.js takes it out again:
 * whether anything may be kept on the device is not known yet.
 */
function chooser(language, pages, counts) {
  return `<script>
(function () {
  ${LANGUAGE_SCRIPT}
  var pages = ${JSON.stringify(pages)};
  var picked = null;
  try { picked = localStorage.getItem('siteLanguage'); } catch (e) {}
  // ?lang=: the app opening a page in its language, kept as a pick.
  var asked = (location.search.match(/[?&]lang=([^&#]*)/) || [])[1];
  if (pages[asked]) {
    picked = asked;
    try { localStorage.setItem('siteLanguage', asked); } catch (e) {}
  }
  document.addEventListener('click', function (e) {
    var a = e.target.closest && e.target.closest('a[data-site-language]');
    if (a) try { localStorage.setItem('siteLanguage', a.getAttribute('data-site-language')); } catch (e) {}
    // The language menu folds away when tapped outside, as a menu does.
    var menu = document.querySelector('details.langs[open]');
    if (menu && !menu.contains(e.target)) menu.open = false;
  });
  if (!pages[picked]) {
    if (/bot|crawl|spider|slurp|preview|lighthouse/i.test(navigator.userAgent)) return;
    picked = browserLanguage();
  }
  if (picked !== ${JSON.stringify(language)} && pages[picked]) ${counts ? `{
    var from = (/^(?:https?|android-app):\\/\\/[^\\/?#]+/.exec(document.referrer) || [])[0];
    var carried = from && from !== location.origin ? (location.hash ? '&' : '#') + 'martha-from=' + encodeURIComponent(from + '/') : '';
    location.replace(pages[picked] + location.search + location.hash + carried);
  }` : 'location.replace(pages[picked] + location.search + location.hash);'}
})();
</script>
`;
}

/** Plays a page's clips while they are on screen; with less motion asked for, only when played. */
const CLIPS = `<script>
(function () {
  var clips = document.querySelectorAll('video.clip');
  if (matchMedia('(prefers-reduced-motion: reduce)').matches || !('IntersectionObserver' in window)) {
    for (var i = 0; i < clips.length; i++) clips[i].controls = true;
    return;
  }
  var seen = new IntersectionObserver(function (entries) {
    entries.forEach(function (e) {
      if (e.isIntersecting) e.target.play().catch(function () {});
      else e.target.pause();
    });
  }, { threshold: 0.5 });
  for (var j = 0; j < clips.length; j++) seen.observe(clips[j]);
})();
</script>
`;

/**
 * [html]'s youtube:<id> images as links to the video, which intro.js plays in
 * the home page's lightbox (nothing is loaded from YouTube before one is
 * pressed), and what each is for the post's VideoObject. [words] is the home
 * page's <script id="intro-text">, the lightbox's words in this language.
 */
export function embedVideos(html, words) {
  const videos = [];
  const out = html.replace(
    /(?:<p>)?<img src="youtube:([A-Za-z0-9_-]+)" alt="([^"]*)"(?: title="([^"]*)")?>(?:<\/p>)?/g,
    (_, id, name, uploadDate) => {
      if (!/^\d{4}-\d{2}-\d{2}$/.test(uploadDate ?? '')) throw new Error(`youtube:${id}: its title is the date it was published, YYYY-MM-DD`);
      videos.push({ id, name, uploadDate });
      return `<p class="video"><a class="btn btn-soft video-watch" href="https://www.youtube.com/watch?v=${id}" data-video="${id}" target="_blank" rel="noopener">${name}</a></p>`;
    },
  );
  return { html: videos.length ? `${out}${words}\n<script src="/intro.js" defer></script>\n` : out, videos };
}

/** [data] as structured data for search engines. */
const jsonLd = (data) => `<script type="application/ld+json">${JSON.stringify(data).replace(/</g, '\\u003c')}</script>\n`;

/** [html]'s media:<clip> images as [language]'s clips, and its shot:<name> ones as its pictures, at a phone's size (a post's on a paragraph of their own). */
function clips(html, language) {
  // A language whose clips are not recorded yet shows English's.
  const shown = existsSync(join(landing, 'media', language)) ? language : 'en';
  const video = (clip, alt) =>
    `<figure class="clip"><video class="clip" src="/media/${shown}/${clip}.mp4" poster="/media/${shown}/${clip}.jpg" width="393" height="852" muted loop playsinline preload="none" aria-label="${alt}"></video></figure>`;
  const shots = html.replace(
    /(?:<p>)?<img src="shot:([A-Za-z-]+)" alt="([^"]*)">(?:<\/p>)?/g,
    (_, name, alt) => `<figure class="clip"><img src="/media/${shown}/${name}.jpg" alt="${alt}" width="393" height="852" loading="lazy"></figure>`,
  );
  const out = shots.replace(/(?:<p>)?<img src="media:([A-Za-z]+)" alt="([^"]*)">(?:<\/p>)?/g, (_, clip, alt) => video(clip, alt));
  return out === shots ? shots : out.replace('</body>', `${CLIPS}</body>`);
}

/**
 * The iOS and Android apps open the privacy policy, the terms and the
 * guides with from=app (app/lib/features/common/site_pages.dart). The stores
 * forbid them to lead to paying elsewhere, so for the rest of the tab the
 * page hides the web app, which has the support page (every link to /home),
 * and every way to the support page or what says how to pay on the website
 * (data-from-app="hide"); site.css hides them.
 */
const FROM_APP = `<script id="from-app">
(function () {
  var app = /[?&]from=app(?:[&#]|$)/.test(location.search);
  try {
    if (app) sessionStorage.setItem('fromApp', '1');
    else app = sessionStorage.getItem('fromApp') === '1';
  } catch (e) {}
  if (app) document.documentElement.classList.add('from-app');
})();
</script>
`;

function header(language, page) {
  const w = LANGUAGES[language];
  const at = (p) => sitePath(language, p);
  // The landing page's hero runs up under the header; other pages get a rule.
  return `<header class="top${page === '/' ? '' : ' ruled'}">
  <div class="wrap">
    <a class="brand" href="${at('/')}"><img src="/icons/Icon-192.png" alt="" width="28" height="28"><span>${w.appName}</span></a>
    <nav class="top-nav" aria-label="${w.nav}">
      <a href="${at('/features')}"${page === '/features' ? ' aria-current="page"' : ''}>${w.features}</a>
      <a href="${at('/blog/')}"${page.startsWith('/blog/') ? ' aria-current="page"' : ''}>${w.blog}</a>
      <a href="${at('/support')}"${page === '/support' ? ' aria-current="page"' : ''} data-from-app="hide">${w.support}</a>
      <a class="top-link" href="/home">${w.openApp}</a>
    </nav>
  </div>
</header>`;
}

/**
 * Links to [page] in each language, for the foot of the page: folded under
 * the one being read, as a menu, and links all the same (no script needed,
 * and a pick is kept as any other).
 */
function languageLinks(language, page, available) {
  const links = available(page).map((tag) => {
    const here = tag === language ? ' aria-current="true"' : '';
    return `<a href="${sitePath(tag, page)}" hreflang="${tag}" lang="${tag}" data-site-language="${tag}"${here}>${LANGUAGES[tag].label}</a>`;
  });
  return `<details class="langs">
      <summary><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" aria-hidden="true"><circle cx="12" cy="12" r="9"/><path d="M3 12h18M12 3c2.5 2.7 3.6 5.7 3.6 9s-1.1 6.3-3.6 9c-2.5-2.7-3.6-5.7-3.6-9S9.5 5.7 12 3z"/></svg><span class="vh">${LANGUAGES[language].languages}：</span>${LANGUAGES[language].label}</summary>
      <nav aria-label="${LANGUAGES[language].languages}">
        ${links.join('\n        ')}
      </nav>
    </details>`;
}

/**
 * 馬大別忙's own accounts, linked at the foot of every page by their marks
 * (Simple Icons, CC0), each with its name for screen readers.
 */
export const SOCIAL = [
  ['Instagram', 'https://www.instagram.com/marthasitapp/', 'M7.0301.084c-1.2768.0602-2.1487.264-2.911.5634-.7888.3075-1.4575.72-2.1228 1.3877-.6652.6677-1.075 1.3368-1.3802 2.127-.2954.7638-.4956 1.6365-.552 2.914-.0564 1.2775-.0689 1.6882-.0626 4.947.0062 3.2586.0206 3.6671.0825 4.9473.061 1.2765.264 2.1482.5635 2.9107.308.7889.72 1.4573 1.388 2.1228.6679.6655 1.3365 1.0743 2.1285 1.38.7632.295 1.6361.4961 2.9134.552 1.2773.056 1.6884.069 4.9462.0627 3.2578-.0062 3.668-.0207 4.9478-.0814 1.28-.0607 2.147-.2652 2.9098-.5633.7889-.3086 1.4578-.72 2.1228-1.3881.665-.6682 1.0745-1.3378 1.3795-2.1284.2957-.7632.4966-1.636.552-2.9124.056-1.2809.0692-1.6898.063-4.948-.0063-3.2583-.021-3.6668-.0817-4.9465-.0607-1.2797-.264-2.1487-.5633-2.9117-.3084-.7889-.72-1.4568-1.3876-2.1228C21.2982 1.33 20.628.9208 19.8378.6165 19.074.321 18.2017.1197 16.9244.0645 15.6471.0093 15.236-.005 11.977.0014 8.718.0076 8.31.0215 7.0301.0839m.1402 21.6932c-1.17-.0509-1.8053-.2453-2.2287-.408-.5606-.216-.96-.4771-1.3819-.895-.422-.4178-.6811-.8186-.9-1.378-.1644-.4234-.3624-1.058-.4171-2.228-.0595-1.2645-.072-1.6442-.079-4.848-.007-3.2037.0053-3.583.0607-4.848.05-1.169.2456-1.805.408-2.2282.216-.5613.4762-.96.895-1.3816.4188-.4217.8184-.6814 1.3783-.9003.423-.1651 1.0575-.3614 2.227-.4171 1.2655-.06 1.6447-.072 4.848-.079 3.2033-.007 3.5835.005 4.8495.0608 1.169.0508 1.8053.2445 2.228.408.5608.216.96.4754 1.3816.895.4217.4194.6816.8176.9005 1.3787.1653.4217.3617 1.056.4169 2.2263.0602 1.2655.0739 1.645.0796 4.848.0058 3.203-.0055 3.5834-.061 4.848-.051 1.17-.245 1.8055-.408 2.2294-.216.5604-.4763.96-.8954 1.3814-.419.4215-.8181.6811-1.3783.9-.4224.1649-1.0577.3617-2.2262.4174-1.2656.0595-1.6448.072-4.8493.079-3.2045.007-3.5825-.006-4.848-.0608M16.953 5.5864A1.44 1.44 0 1 0 18.39 4.144a1.44 1.44 0 0 0-1.437 1.4424M5.8385 12.012c.0067 3.4032 2.7706 6.1557 6.173 6.1493 3.4026-.0065 6.157-2.7701 6.1506-6.1733-.0065-3.4032-2.771-6.1565-6.174-6.1498-3.403.0067-6.156 2.771-6.1496 6.1738M8 12.0077a4 4 0 1 1 4.008 3.9921A3.9996 3.9996 0 0 1 8 12.0077'],
  ['Threads', 'https://www.threads.com/@marthasitapp', 'M12.186 24h-.007c-3.581-.024-6.334-1.205-8.184-3.509C2.35 18.44 1.5 15.586 1.472 12.01v-.017c.03-3.579.879-6.43 2.525-8.482C5.845 1.205 8.6.024 12.18 0h.014c2.746.02 5.043.725 6.826 2.098 1.677 1.29 2.858 3.13 3.509 5.467l-2.04.569c-1.104-3.96-3.898-5.984-8.304-6.015-2.91.022-5.11.936-6.54 2.717C4.307 6.504 3.616 8.914 3.589 12c.027 3.086.718 5.496 2.057 7.164 1.43 1.783 3.631 2.698 6.54 2.717 2.623-.02 4.358-.631 5.8-2.045 1.647-1.613 1.618-3.593 1.09-4.798-.31-.71-.873-1.3-1.634-1.75-.192 1.352-.622 2.446-1.284 3.272-.886 1.102-2.14 1.704-3.73 1.79-1.202.065-2.361-.218-3.259-.801-1.063-.689-1.685-1.74-1.752-2.964-.065-1.19.408-2.285 1.33-3.082.88-.76 2.119-1.207 3.583-1.291a13.853 13.853 0 0 1 3.02.142c-.126-.742-.375-1.332-.75-1.757-.513-.586-1.308-.883-2.359-.89h-.029c-.844 0-1.992.232-2.721 1.32L7.734 7.847c.98-1.454 2.568-2.256 4.478-2.256h.044c3.194.02 5.097 1.975 5.287 5.388.108.046.216.094.321.142 1.49.7 2.58 1.761 3.154 3.07.797 1.82.871 4.79-1.548 7.158-1.85 1.81-4.094 2.628-7.277 2.65Zm1.003-11.69c-.242 0-.487.007-.739.021-1.836.103-2.98.946-2.916 2.143.067 1.256 1.452 1.839 2.784 1.767 1.224-.065 2.818-.543 3.086-3.71a10.5 10.5 0 0 0-2.215-.221z'],
  ['Facebook', 'https://www.facebook.com/marthasitapp', 'M9.101 23.691v-7.98H6.627v-3.667h2.474v-1.58c0-4.085 1.848-5.978 5.858-5.978.401 0 .955.042 1.468.103a8.68 8.68 0 0 1 1.141.195v3.325a8.623 8.623 0 0 0-.653-.036 26.805 26.805 0 0 0-.733-.009c-.707 0-1.259.096-1.675.309a1.686 1.686 0 0 0-.679.622c-.258.42-.374.995-.374 1.752v1.297h3.919l-.386 2.103-.287 1.564h-3.246v8.245C19.396 23.238 24 18.179 24 12.044c0-6.627-5.373-12-12-12s-12 5.373-12 12c0 5.628 3.874 10.35 9.101 11.647Z'],
  ['YouTube', 'https://www.youtube.com/@marthasitapp', 'M23.498 6.186a3.016 3.016 0 0 0-2.122-2.136C19.505 3.545 12 3.545 12 3.545s-7.505 0-9.377.505A3.017 3.017 0 0 0 .502 6.186C0 8.07 0 12 0 12s0 3.93.502 5.814a3.016 3.016 0 0 0 2.122 2.136c1.871.505 9.376.505 9.376.505s7.505 0 9.377-.505a3.015 3.015 0 0 0 2.122-2.136C24 15.93 24 12 24 12s0-3.93-.502-5.814zM9.545 15.568V8.432L15.818 12l-6.273 3.568z'],
];

const socialMark = (d) => `<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="${d}"/></svg>`;

/**
 * The same accounts by name at the end of a guide, only in the languages with
 * a `follow`: Chinese, which is what they post in.
 */
function follow(language) {
  const { follow: title } = LANGUAGES[language];
  if (!title) return '';
  return `
    <nav class="follow" aria-labelledby="follow-title">
      <h2 id="follow-title">${title}</h2>
      ${SOCIAL.map(([name, url, d]) => `<a href="${url}" rel="me">${socialMark(d)}<span>${name}</span></a>`).join('\n      ')}
    </nav>`;
}

/**
 * [html] with its Google Play links that say nothing yet saying where on the
 * site they are: a guide (medium blog) or a hand-written page (site). Play
 * hands the referrer to the store's and the app's reports (GA4).
 */
function playLinks(html, language, name, medium) {
  const referrer = encodeURIComponent(new URLSearchParams({
    utm_source: 'marthasit.com', utm_medium: medium, utm_campaign: name, utm_content: language,
  }));
  return html.replace(/href="(https:\/\/play\.google\.com\/store\/apps\/details\?(?![^"]*referrer=)[^"]*)"/g, `href="$1&amp;referrer=${referrer}"`);
}

/** Guides whose "<slug>_<language>" would not fit a campaign name, by a shorter one. */
const CAMPAIGN_SLUGS = { 'church-serving-schedule': 'serving-schedule', 'scheduling-tools-compared': 'tools-compared' };

/** The App Store campaign (ct) of a guide or page: Play's utm_campaign and utm_content in Apple's 30 characters. */
export function appStoreCampaign(slug, language) {
  const name = `${CAMPAIGN_SLUGS[slug] ?? slug}_${language}`;
  if (name.length > 30) throw new Error(`${name} is over 30 characters: give ${slug} a shorter name in CAMPAIGN_SLUGS`);
  return name;
}

/** A campaign link to the app, for App Store Connect's analytics; pt is the developer account's own number. */
const appStoreLink = (ct) => `https://apps.apple.com/app/apple-store/id6823826952?pt=129631762&ct=${ct}&mt=8`;

/** [html] with its plain App Store links as campaign links named after [name]. */
function appStoreLinks(html, language, name) {
  return html.replaceAll('href="https://apps.apple.com/app/id6823826952"', () => `href="${appStoreLink(appStoreCampaign(name, language)).replaceAll('&', '&amp;')}"`);
}

/**
 * [html], a whole page, with the store links no guide has named saying which
 * page they are on (home, features).
 */
function storeLinks(html, language, page) {
  const name = page.replace(/^\/|\/$/g, '') || 'home';
  const out = appStoreLinks(playLinks(html, language, name, 'site'), language, name);
  return /href="https:\/\/(?:apps\.apple|play\.google)\.com\//.test(out) ? out.replace('</body>', () => `${STORE_SOURCE}</body>`) : out;
}

/** The social accounts a visitor may come from (?utm_source=). */
const NETWORKS = ['instagram', 'facebook', 'threads', 'youtube'];

/**
 * A visitor who comes from one of the social accounts (?utm_source=) gets
 * that platform's code on the store links of the page they land on, in place
 * of the page's: by platform only, as Apple shows a campaign only once five
 * have downloaded from it. Nothing is kept, so it does not follow them to
 * the next page. The address is anyone's to write: the source is one of the
 * list, the campaign plain and short, and neither changes where a link goes.
 */
const STORE_SOURCE = `<script id="store-source">
(function () {
  var query = new URLSearchParams(location.search);
  var source = query.get('utm_source');
  // Instagram writes ig on the link in a profile itself.
  if (source === 'ig') source = 'instagram';
  if ([${NETWORKS.map((name) => `'${name}'`).join(', ')}].indexOf(source) < 0) return;
  var referrer = { utm_source: source, utm_medium: 'social' };
  var campaign = query.get('utm_campaign') || '';
  if (/^[A-Za-z0-9-]{1,40}$/.test(campaign)) referrer.utm_campaign = campaign;
  var links = document.querySelectorAll('a[href]');
  for (var i = 0; i < links.length; i++) {
    if (/^https:\\/\\/apps\\.apple\\.com\\/[^?#]*\\/id6823826952(?:[?#]|$)/.test(links[i].href)) {
      links[i].href = '${appStoreLink("' + source + '")}';
    } else if (links[i].href.indexOf('https://play.google.com/store/apps/details?') === 0) {
      var url = new URL(links[i].href);
      url.searchParams.set('referrer', new URLSearchParams(referrer).toString());
      links[i].href = url.href;
    }
  }
})();
</script>
`;

/** [html] with its download:<name> links as buttons to the language's template. */
function downloads(html, language) {
  return html.replace(/<a href="download:([a-z-]+)" title="([^"]+)">/g, (_, name, title) => `<a class="btn btn-soft" href="/downloads/${language}/${name}.xlsx" download="${title}.xlsx">`);
}

/** Where churches ask and meet each other, as on the app's 設定 (app/lib/features/me/me_screen.dart). */
const LINE_COMMUNITY = 'https://line.me/ti/g2/irPvG8tKHa9Iwf2hK7D9lcjdW5O-DUx4Coafcg';
const WHATSAPP_GROUP = 'https://chat.whatsapp.com/G0HElUfVXs52OvW2hkMVN6';

function footer(language, page, available, consent) {
  const w = LANGUAGES[language];
  const at = (p) => sitePath(language, p);
  const current = (p) => (p === page ? ' aria-current="page"' : '');
  // A few short columns, each under its name, as the apps' own sites do; the brand at the top leads home.
  const column = (title, links) => `<div>
        <h2>${title}</h2>
        ${links.join('\n        ')}
      </div>`;
  return `<footer class="foot">
  <div class="wrap">
    <nav class="foot-links" aria-label="${w.foot}">
      ${column(w.appName, [
        `<a href="${at('/features')}"${current('/features')}>${w.features}</a>`,
        `<a href="${at('/blog/')}"${current('/blog/')}>${w.posts}</a>`,
        `<a href="${at('/support')}"${current('/support')} data-from-app="hide">${w.supportUs}</a>`,
      ])}
      ${column(w.help, [
        `<a href="https://github.com/hansli112/marthasit/issues">${w.issues}</a>`,
        `<a href="mailto:support@marthasit.com">${w.contact}</a>`,
        `<a href="${LINE_COMMUNITY}">${w.line}</a>`,
        `<a href="${WHATSAPP_GROUP}">${w.whatsApp}</a>`,
      ])}
      ${column(w.policies, [
        `<a href="${at('/privacy')}">${w.privacy}</a>`,
        `<a href="${at('/terms')}">${w.terms}</a>`,
        ...(consent ? [cookieLink(language, page === '/support' ? '' : undefined)] : []),
      ])}
    </nav>
    <div class="foot-end">
      ${languageLinks(language, page, available)}
      <nav class="social" aria-label="${w.social}">
        ${SOCIAL.map(([name, url, d]) => `<a href="${url}" rel="me">${socialMark(d)}<span class="vh">${name}</span></a>`).join('\n        ')}
      </nav>
      <p>${w.operator}</p>
    </div>
  </div>
</footer>`;
}

/** Today in Taipei, not on the machine (a CI runs in UTC). */
const todayInTaipei = () => new Date().toLocaleDateString('en-CA', { timeZone: 'Asia/Taipei' });

/** Which text of the privacy policy shows on [today]: 'now', 'upcoming' (now's, under the notice) or 'next'. */
function privacyPhase({ announced, effective }, today) {
  if (announced === null && effective === null) return 'now';
  for (const day of [announced, effective]) {
    const date = new Date(`${day}T00:00:00Z`);
    if (Number.isNaN(date.getTime()) || date.toISOString().slice(0, 10) !== day) throw new Error(`PRIVACY_NEXT: ${day} is not a day (YYYY-MM-DD)`);
  }
  if (Date.parse(effective) - Date.parse(announced) < 8 * 86400e3) {
    throw new Error('PRIVACY_NEXT: the policy promises at least 7 days of notice: effective is 8 days after announced, or later');
  }
  if (today < announced) return 'now';
  return today < effective ? 'upcoming' : 'next';
}

/**
 * Whether the privacy policy that says the website counts its visitors, and
 * that Europe is asked first, is in effect: the one after 2026-12-25's, which
 * said nothing of it.
 */
const newPolicyInEffect = (privacyNext, today) => privacyPhase(privacyNext, today) === 'next' || PRIVACY_EFFECTIVE > '2026-12-25';

/** Throws, once that policy is in effect: for a deploy of the production site that would not ask. */
function checkAskingPolicy(privacyNext, today) {
  if (!newPolicyInEffect(privacyNext, today)) return;
  throw new Error('The privacy policy in effect says visitors in Europe are asked before usage is counted. Deploy with REGION_SITE=on ANALYTICS_CONSENT=on scripts/deploy.sh prod');
}

/** Throws until that policy is in effect. For the production site. */
function checkCountingPolicy(privacyNext, today) {
  if (newPolicyInEffect(privacyNext, today)) return;
  throw new Error(`SITE_ANALYTICS=on: the privacy policy that says the website counts its visitors is not in effect yet (PRIVACY_NEXT in scripts/build-site.mjs: ${privacyNext.effective ?? 'no day set'})`);
}

/**
 * Keeps the <!-- privacy:… --> parts of [html] that show in this [phase] and
 * drops the others. A marker left over, on the page or within a part, is
 * mistyped or has no pair, and would show text that isn't to be out yet.
 */
export function privacyParts(html, phase) {
  const shown = { now: ['now'], upcoming: ['now', 'upcoming'], next: ['next'] }[phase];
  const paired = (text) => {
    const left = /<!--[^>]*privacy\s*:[^>]*>?/i.exec(text);
    if (left) throw new Error(`${left[0]}: mistyped, or without its pair (<!-- privacy:now|upcoming|next --> … <!-- /privacy:… -->, each on its own line)`);
    return text;
  };
  return paired(html.replace(/[ \t]*<!-- privacy:(now|upcoming|next) -->\n([\s\S]*?)[ \t]*<!-- \/privacy:\1 -->\n/g, (_, part, text) => (shown.includes(part) ? paired(text) : (paired(text), ''))));
}

/**
 * Builds the site; returns the paths for the sitemap, with lastmod: the day
 * each of the blog's last changed (hand-written pages carry no date).
 */
export function buildSite({ out, origin, project = '', payments = 'off', consent = 'off', regionUrl = DEFAULT_REGION_URL, analytics = 'off', measurementId = '', heroLoop = existsSync(join(landing, 'media', 'hero-loop.mp4')), privacyNext = PRIVACY_NEXT, today = todayInTaipei() }) {
  const phase = privacyPhase(privacyNext, today);
  const privacyEffective = phase === 'next' ? privacyNext.effective : PRIVACY_EFFECTIVE;

  /**
   * The home page's second phone picture as a short muted loop of the app, the
   * clip's first frame as its poster. Only in Traditional Chinese (the clip
   * shows the Chinese app) and only when the clip is in landing/media; without
   * it, or in the other languages, the page is pictures, as before. The script (intro.js) starts it, so
   * without the script it stays a picture.
   */
  function heroClip(html, language) {
    if (!heroLoop || language !== 'zh-Hant') return html;
    return html.replace(
      /<img src="\/media\/[^"]*phone-home\.jpg" alt="([^"]*)" width="\d+" height="\d+">/,
      (_, alt) => `<div class="hero-clip"><video class="hero-loop" muted loop playsinline preload="metadata" poster="/media/hero-loop-poster.jpg" width="720" height="1566" aria-label="${alt}"><source src="/media/hero-loop.webm" type="video/webm"><source src="/media/hero-loop.mp4" type="video/mp4"></video></div>`,
    );
  }

  /** Keeps the <!-- payments:<payments> --> parts of [html] and drops the others. */
  function paymentParts(html) {
    const other = payments === 'on' ? 'off' : 'on';
    return html
      .replace(new RegExp(`[ \\t]*<!-- payments:${other} -->[\\s\\S]*?<!-- /payments:${other} -->\\n?`, 'g'), '')
      .replace(new RegExp(`[ \\t]*<!-- /?payments:${payments} -->\\n?`, 'g'), '');
  }

  // On a custom domain, the project's Firebase hosts send visitors there with
  // the same path, before anything else in the head runs (app/web/index.html
  // does the same for the app).
  const firebaseHosts = project ? [`${project}.web.app`, `${project}.firebaseapp.com`] : [];
  const toOrigin = firebaseHosts.some((host) => origin === `https://${host}`) ? '' : `<script>
if (${JSON.stringify(firebaseHosts)}.indexOf(location.hostname) >= 0) {
  location.replace(${JSON.stringify(origin)} + location.pathname + location.search + location.hash);
}
</script>
`;

  /**
   * Which pages each language has: the hand-written pages and the blog's
   * posts found in its folder. A post may be in only some languages (one
   * written for Chinese readers first).
   */
  const HAND_PAGES = [['index.html', '/'], ['features.html', '/features'], ['support.html', '/support'], ['privacy.html', '/privacy'], ['terms.html', '/terms'], ['delete-account.html', '/delete-account']];
  const postsIn = Object.fromEntries(TAGS.map((tag) => {
    const dir = join(sourceDir(tag), 'blog');
    return [tag, existsSync(dir) ? readdirSync(dir).filter((f) => f.endsWith('.md')).map((f) => join(dir, f)) : []];
  }));
  const pagesOf = (tag) => [
    ...HAND_PAGES.filter(([file]) => existsSync(join(sourceDir(tag), file))).map(([, page]) => page),
    ...(postsIn[tag].length ? ['/blog/', ...postsIn[tag].map((f) => `/blog/${basename(f, '.md')}/`)] : []),
  ];
  const languagesOf = new Map();
  for (const tag of TAGS) for (const page of pagesOf(tag)) languagesOf.set(page, [...(languagesOf.get(page) ?? []), tag]);
  /** The languages [page] is in, in TAGS' order. */
  const available = (page) => languagesOf.get(page) ?? [];

  /**
   * The page in every language it is in, for search engines; x-default is English, as the app falls back
   * to it, or Traditional Chinese for a page not in English.
   * Portuguese is European only, and said twice: pt-PT for Portugal, plain pt for every other
   * Portuguese reader (Google gives a pt-BR searcher the page marked pt, not pt-PT).
   */
  const alternates = (page) =>
    [...available(page).map((tag) => [tag, sitePath(tag, page)]), ...(available(page).includes('pt-PT') ? [['pt', sitePath('pt-PT', page)]] : []), ['x-default', sitePath(available(page).includes('en') ? 'en' : 'zh-Hant', page)]]
      .map(([tag, path]) => `<link rel="alternate" hreflang="${tag}" href="${origin}${path}">\n`)
      .join('');

  /**
   * What every page's head has: its one address (?lang= and ?from=app make
   * copies of it), the picture a link to it shows in chats and social
   * media, and the browser's colors, light and dark.
   */
  const shared = (language, page, image) => `<link rel="canonical" href="${origin}${sitePath(language, page)}">
<meta property="og:image" content="${origin}${image ?? `/${OG_IMAGE}`}">
${image ? '' : `<meta property="og:image:width" content="512">
<meta property="og:image:height" content="512">
`}<meta property="og:image:alt" content="${LANGUAGES[language].appName}">
<meta name="twitter:card" content="summary">
<meta name="theme-color" content="#FFFFFF" media="(prefers-color-scheme: light)">
<meta name="theme-color" content="#000000" media="(prefers-color-scheme: dark)">
`;

  const asks = consent === 'on';
  const consentCss = readFileSync(join(landing, 'consent.css'), 'utf8');
  // Where the script asks whether to ask (scripts/region-url.mjs).
  regionOrigin(regionUrl);
  const consentJs = readFileSync(join(landing, 'consent.js'), 'utf8');
  const marker = `var REGION_URL = '${DEFAULT_REGION_URL}';`;
  if (!consentJs.includes(marker)) throw new Error('consent.js has no REGION_URL to fill in');
  const consentScript = `<script>${consentJs.replace(marker, () => `var REGION_URL = '${regionUrl}';`)}</script>`;

  const counts = analytics === 'on';
  if (counts && !asks) throw new Error('--analytics on needs --consent on: nothing is counted without the consent box');
  if (counts && !/^G-[A-Z0-9]+$/.test(measurementId)) throw new Error(`--analytics on needs --measurement-id (G-…), not "${measurementId}"`);
  if (counts && project === 'marthasit') checkCountingPolicy(privacyNext, today);
  const countingScripts = counts ? analyticsScripts(origin, measurementId) : null;

  /** What a page runs first for the consent box and, with it, GA4: nothing where neither is on. */
  function statistics(language, page) {
    if (!asks || page === '/support') return '';
    if (!counts) return `${consentScript}\n`;
    const { masking, counting } = countingScripts;
    return `${masking}\n${consentScript}\n${counting(language, page)}\n`;
  }

  /** A page from landing/ in [language] with the shared parts and this project's values. */
  function fill(html, language, page, image) {
    const pages = Object.fromEntries(available(page).map((tag) => [tag, sitePath(tag, page)]));
    return scriptPolicy(storeLinks(withoutComments(
      clips(paymentParts(privacyParts(html, phase)), language)
        .replace('<head>\n', () => `<head>\n${toOrigin}${chooser(language, pages, counts && page !== '/support')}${FROM_APP}${statistics(language, page)}`)
        .replace('</head>', `${shared(language, page, image)}${alternates(page)}</head>`)
        .replace('<!-- site-header -->', header(language, page))
        .replace('<!-- site-footer -->', footer(language, page, available, asks))
        // The legal pages have their own foot, with no way to the support page.
        .replace(/(\n\s*)<\/nav>(?=\s*<!-- site-languages -->)/, (end, indent) => (asks ? `${indent}  ${cookieLink(language)}${end}` : end))
        .replace('<!-- site-languages -->', languageLinks(language, page, available)),
    ), language, page)
      .replaceAll('__PRIVACY_EFFECTIVE_ISO__', privacyEffective)
      .replaceAll('__PRIVACY_EFFECTIVE__', LANGUAGES[language].date(privacyEffective))
      .replaceAll('__PRIVACY_NEXT_ISO__', () => privacyNext.effective)
      .replaceAll('__PRIVACY_NEXT__', () => LANGUAGES[language].date(privacyNext.effective))
      .replaceAll('__ORIGIN__', origin)
      .replaceAll('__FIREBASE_PROJECT__', project), counts && page !== '/support' ? { sources: ['https://www.googletagmanager.com'] } : {});
  }

  function blogPage(language, { title, description, page, type, main, image, data = [] }) {
    const w = LANGUAGES[language];
    return fill(`<!doctype html>
<html lang="${language}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>${escapeHtml(title)}</title>
<meta name="description" content="${escapeHtml(description)}">
<meta name="color-scheme" content="light dark">
<meta property="og:type" content="${type}">
<meta property="og:locale" content="${w.ogLocale}">
<meta property="og:site_name" content="${w.appName}">
<meta property="og:title" content="${escapeHtml(title)}">
<meta property="og:description" content="${escapeHtml(description)}">
<meta property="og:url" content="__ORIGIN__${sitePath(language, page)}">
<link rel="stylesheet" href="/site.css">
<link rel="icon" type="image/png" href="/favicon.png">
<link rel="apple-touch-icon" href="/icons/Icon-192.png">
${data.map(jsonLd).join('')}</head>
<body>

<!-- site-header -->

<main class="page">
  <div class="wrap narrow">
${main}
  </div>
</main>

<!-- site-footer -->

</body>
</html>
`, language, page, image);
  }

  const listed = [];
  listed.lastmod = {};
  mkdirSync(out, { recursive: true });
  for (const file of ['site.css', 'intro.js', OG_IMAGE]) copyFileSync(join(landing, file), join(out, file));
  for (const dir of ['media', 'downloads']) if (existsSync(join(landing, dir))) cpSync(join(landing, dir), join(out, dir), { recursive: true });

  writeFileSync(join(out, '404.html'), scriptPolicy(notFoundPage(toOrigin)));

  for (const language of TAGS) {
    const w = LANGUAGES[language];
    const from = sourceDir(language);
    const to = language === 'zh-Hant' ? out : join(out, language);
    mkdirSync(to, { recursive: true });
    // A page that asks search engines not to list it (how to delete an
    // account) is left out of the sitemap.
    const write = (file, page, html) => {
      mkdirSync(dirname(join(to, file)), { recursive: true });
      writeFileSync(join(to, file), html);
      if (!/<meta name="robots" content="noindex/.test(html)) listed.push(sitePath(language, page));
    };

    // Pages written by hand. The legal pages (and how to delete an account)
    // are opened from the app and the stores, so they keep their own header
    // with no way to the support page (app stores forbid steering to
    // outside payment).
    for (const [file, page] of HAND_PAGES) {
      if (!available(page).includes(language)) continue;
      const source = readFileSync(join(from, file), 'utf8');
      write(file, page, fill(page === '/' ? heroClip(source, language) : source, language, page));
    }

    // The blog, in the languages that have one.
    if (!postsIn[language].length) continue;
    const posts = postsIn[language]
      .map((f) => readPost(f))
      .sort((a, b) => b.date.localeCompare(a.date));
    const changed = (post) => post.updated ?? post.date;
    const words = /<script type="application\/json" id="intro-text">[^<]*<\/script>/.exec(readFileSync(join(from, 'index.html'), 'utf8'))[0];
    for (const post of posts) {
      const page = `/blog/${post.slug}/`;
      const { html: body, videos } = embedVideos(downloads(appStoreLinks(playLinks(post.body, language, post.slug, 'blog'), language, post.slug), language), words);
      // Its first picture of the app (a clip's first frame), for a link to it.
      const image = /(?:poster|<img src)="(\/media\/[^"]+\.jpg)"/.exec(clips(body, language))?.[1];
      const maker = { '@type': 'Organization', name: w.appName, url: `__ORIGIN__${sitePath(language, '/')}` };
      write(`blog/${post.slug}/index.html`, page, blogPage(language, {
        title: w.postTitle(post.title),
        description: post.description,
        page,
        type: 'article',
        image,
        data: [
          {
            '@context': 'https://schema.org',
            '@type': 'Article',
            headline: post.title,
            description: post.description,
            datePublished: post.date,
            dateModified: changed(post),
            image: [`__ORIGIN__${image ?? `/${OG_IMAGE}`}`],
            inLanguage: language,
            mainEntityOfPage: `__ORIGIN__${sitePath(language, page)}`,
            author: maker,
            publisher: maker,
          },
          ...videos.map((v) => ({
            '@context': 'https://schema.org',
            '@type': 'VideoObject',
            name: v.name,
            description: post.description,
            thumbnailUrl: [`https://i.ytimg.com/vi/${v.id}/hqdefault.jpg`],
            uploadDate: v.uploadDate,
            embedUrl: `https://www.youtube-nocookie.com/embed/${v.id}`,
          })),
        ],
        main: `    <article class="prose">
      <p class="meta"><a href="${sitePath(language, '/blog/')}">${w.posts}</a> · <time datetime="${post.date}">${w.date(post.date)}</time></p>
      <h1>${escapeHtml(post.title)}</h1>
${body}    </article>${follow(language)}`,
      }));
      listed.lastmod[sitePath(language, page)] = changed(post);
    }
    const list = (title, some) => (some.length ? `
    <h2 class="posts-title">${title}</h2>
    <ul class="posts">
${some.map((post) => `      <li>
        <a href="${sitePath(language, `/blog/${post.slug}/`)}">
          <h3>${escapeHtml(post.title)}</h3>
          <p>${escapeHtml(post.description)}</p>
          <time datetime="${post.date}">${w.date(post.date)}</time>
        </a>
      </li>`).join('\n')}
    </ul>` : '');
    write('blog/index.html', '/blog/', blogPage(language, {
      title: w.blogTitle,
      description: w.blogDescription,
      page: '/blog/',
      type: 'website',
      main: `    <h1>${w.posts}</h1>
    <p class="lead">${w.blogLead}</p>${list(w.scheduling, posts.filter((p) => p.section === 'scheduling'))}${list(w.usingTheApp, posts.filter((p) => !p.section))}`,
    }));
    listed.lastmod[sitePath(language, '/blog/')] = posts.map(changed).sort().at(-1);
  }
  if (asks) {
    writeFileSync(join(out, 'site.css'), `${readFileSync(join(landing, 'site.css'), 'utf8')}\n${consentCss}`);
    // The app's page, moved to app.html by hosting-predeploy.sh.
    const shell = join(out, 'app.html');
    if (existsSync(shell)) {
      writeFileSync(shell, readFileSync(shell, 'utf8').replace('<!--analytics-consent-->', () => `<style>\n${consentCss}</style>\n  ${consentScript}`));
    }
  }
  return listed;
}

/**
 * The scripts that count a page in GA4: [masking] keeps invite codes and, in
 * Europe, church IDs out of what is sent (the app's page has it, and is
 * where a visitor may come from); [counting] is landing/analytics.js.
 */
function analyticsScripts(origin, id) {
  const masking = /<script>\/\*martha-ga\*\/[\s\S]*?<\/script>/.exec(readFileSync(join(landing, '../app/web/index.html'), 'utf8'))?.[0];
  if (!masking) throw new Error('app/web/index.html has no /*martha-ga*/ script');
  const js = readFileSync(join(landing, 'analytics.js'), 'utf8');
  const marker = 'var SITE = {};';
  if (!js.includes(marker)) throw new Error('analytics.js has no SITE to fill in');
  const counting = (language, page) => {
    // site_home, site_delete_account, site_blog, site_blog/<post>.
    const name = page.replace(/^\/|\/$/g, '') || 'home';
    const site = { origin, id, page: `site_${name.startsWith('blog/') ? name : name.replaceAll('-', '_')}`, language, networks: NETWORKS };
    return `<script>${js.replace(marker, () => `var SITE = ${JSON.stringify(site)};`)}</script>`;
  };
  return { masking, counting };
}

/**
 * What Hosting shows, with a 404, at an address nobody has (404.html). It
 * comes in Traditional Chinese and its script puts it in the visitor's
 * language, as [chooser] picks it: the address says nothing about one.
 */
function notFoundPage(toOrigin) {
  const zh = LANGUAGES['zh-Hant'];
  const words = Object.fromEntries(TAGS.map((tag) => {
    const w = LANGUAGES[tag];
    return [tag, [w.postTitle(w.notFound), w.notFound, w.goHome, w.openApp, w.appName, sitePath(tag, '/')]];
  }));
  return `<!doctype html>
<html lang="zh-Hant">
<head>
${toOrigin}${FROM_APP}<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>${zh.postTitle(zh.notFound)}</title>
<meta name="robots" content="noindex">
<meta name="color-scheme" content="light dark">
<link rel="stylesheet" href="/site.css">
<link rel="icon" type="image/png" href="/favicon.png">
</head>
<body>

<header class="top ruled">
  <div class="wrap">
    <a class="brand" href="/"><img src="/icons/Icon-192.png" alt="" width="28" height="28"><span>${zh.appName}</span></a>
    <a class="top-link" href="/home">${zh.openApp}</a>
  </div>
</header>

<main class="page">
  <div class="wrap narrow">
    <h1>${zh.notFound}</h1>
    <p><a class="btn btn-soft" id="go-home" href="/">${zh.goHome}</a></p>
  </div>
</main>

<script>
(function () {
  ${LANGUAGE_SCRIPT}
  var words = ${JSON.stringify(words)};
  var tag = null;
  try { tag = localStorage.getItem('siteLanguage'); } catch (e) {}
  if (!words[tag]) tag = browserLanguage();
  var w = words[tag];
  document.documentElement.lang = tag;
  document.title = w[0];
  document.querySelector('h1').textContent = w[1];
  var home = document.getElementById('go-home');
  home.textContent = w[2];
  document.querySelector('.top-link').textContent = w[3];
  document.querySelector('.brand span').textContent = w[4];
  home.href = document.querySelector('.brand').href = w[5];
})();
</script>
</body>
</html>
`;
}

/**
 * [html] without its comments, which are notes for whoever edits landing/
 * (what is to do, what a part is for), not for visitors. Run once the
 * markers (payments, site-header, …) have done their work.
 */
function withoutComments(html) {
  const comment = '<!--(?:(?!-->)[\\s\\S])*-->';
  return html.replace(new RegExp(`^[ \\t]*${comment}[ \\t]*\\n`, 'gm'), '').replace(new RegExp(comment, 'g'), '');
}

function escapeHtml(s) {
  return s.replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' })[c]);
}

/** A front matter value without the quotes YAML allows around it ("…" with \\ and \" escapes, '…' with '' for '). */
function unquote(value) {
  if (value.length < 2) return value;
  if (value.startsWith('"') && value.endsWith('"')) {
    return value.slice(1, -1).replace(/\\(["\\])/g, '$1');
  }
  if (value.startsWith("'") && value.endsWith("'")) return value.slice(1, -1).replace(/''/g, "'");
  return value;
}

export function readPost(file) {
  const text = readFileSync(file, 'utf8');
  const front = /^---\n([\s\S]*?)\n---\n/.exec(text);
  if (!front) throw new Error(`${file}: no front matter`);
  const meta = Object.fromEntries(
    front[1].split('\n').filter(Boolean).map((line) => {
      const i = line.indexOf(':');
      return [line.slice(0, i).trim(), unquote(line.slice(i + 1).trim())];
    }),
  );
  for (const key of ['title', 'date', 'description']) {
    if (!meta[key]) throw new Error(`${file}: missing ${key}`);
  }
  if (meta.section && meta.section !== 'scheduling') throw new Error(`${file}: section is scheduling, or left out`);
  for (const key of ['date', 'updated']) {
    if (meta[key] && !/^\d{4}-\d{2}-\d{2}$/.test(meta[key])) throw new Error(`${file}: ${key} must be YYYY-MM-DD`);
  }
  return { ...meta, slug: basename(file, '.md'), body: marked.parse(text.slice(front[0].length)) };
}

/**
 * Throws if a post is dated (date, or updated) after [today]: the production
 * site is not to show one before its day (hosting-predeploy.sh runs this for
 * it only; the test site and local builds take any date).
 */
export function checkDates(today) {
  const late = TAGS.flatMap((tag) => {
    const dir = join(sourceDir(tag), 'blog');
    if (!existsSync(dir)) return [];
    return readdirSync(dir).filter((f) => f.endsWith('.md')).flatMap((f) => {
      const post = readPost(join(dir, f));
      const day = [post.date, post.updated ?? post.date].sort()[1];
      return day > today ? [`${join(dir, f).slice(root.length + 1)}: ${day}`] : [];
    });
  });
  if (late.length) throw new Error(`posts dated after ${today}:\n${late.join('\n')}`);
}

// Run as a script (not imported by its test); /var is /private/var on macOS.
if (process.argv[1] && realpathSync(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const args = process.argv.slice(2);
  const flag = (name) => {
    const i = args.indexOf(`--${name}`);
    return i >= 0 ? args[i + 1] : undefined;
  };
  if (args.includes('--check-dates')) {
    checkDates(flag('today') ?? todayInTaipei());
    process.exit(0);
  }
  // What deploy.sh asks before it builds the app.
  const check = args.includes('--check-counting') ? checkCountingPolicy : args.includes('--check-asking') ? checkAskingPolicy : null;
  if (check) {
    try {
      check(PRIVACY_NEXT, todayInTaipei());
    } catch (error) {
      console.error(error.message);
      process.exit(1);
    }
    process.exit(0);
  }
  const out = args[0];
  const origin = flag('origin');
  const payments = flag('payments') ?? 'off';
  const consent = flag('consent') ?? 'off';
  const analytics = flag('analytics') ?? 'off';
  if (!out || out.startsWith('--') || !origin || ![payments, consent, analytics].every((v) => ['on', 'off'].includes(v))) {
    throw new Error('usage: build-site.mjs <out> --origin <https://…> [--project <id>] [--payments on|off] [--consent on|off] [--region-url <path or https://…>] [--analytics on|off --measurement-id <G-…>]');
  }
  // A line each for the sitemap: the path, then when it last changed if known.
  const paths = buildSite({ out, origin, project: flag('project') ?? '', payments, consent, regionUrl: flag('region-url') ?? DEFAULT_REGION_URL, analytics, measurementId: flag('measurement-id') });
  for (const path of paths) console.log(paths.lastmod[path] ? `${path} ${paths.lastmod[path]}` : path);
}
