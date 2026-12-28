/*martha-consent*/
// Cookie consent for usage statistics, on the website's pages and the web
// app's (scripts/build-site.mjs puts it inline, when ANALYTICS_CONSENT=on).
// It decides; whoever counts asks it (window.marthaConsent):
//   ready         Promise of 'allowed' | 'ask' | 'denied'
//   state         the same, now; null until decided
//   europe        whether the church ID stays out of what is counted
//   onChange(fn)  fn(state, europe, pressed), now and at each change;
//                 pressed: 同意 or 不同意 was just chosen
//   set(choice)   'granted' | 'denied'
//   open()        the box again, with what is chosen ticked
// and for the app: use(measurementId), speak(language), place(px above the
// bottom), onBox(fn) with the room the first ask takes.
(function () {
  var KEY = 'analyticsConsent';
  // scripts/build-site.mjs puts REGION_URL here.
  var REGION_URL = '/region.json';
  // One more only when what is collected, or why, changes: all asked again.
  var VERSION = 1;
  var KEPT = 180 * 86400e3;
  // Title, what for, how to change, the policy, no, yes, close.
  var WORDS = {
    'zh-Hant': ['Cookie 設定', '你可以同意用 Cookie 統計使用狀況，協助我們改善網站和網頁版 App。', '之後可以在「Cookie 設定」更改。', '隱私權政策', '不同意', '同意', '關閉'],
    'zh-Hans': ['Cookie 设置', '你可以同意使用 Cookie 统计使用情况，帮助我们改进网站和网页版 App。', '之后可以在“Cookie 设置”中更改。', '隐私政策', '不同意', '同意', '关闭'],
    en: ['Cookie settings', 'You can agree to cookies that measure usage and help us improve the website and web app.', 'You can change this anytime in Cookie settings.', 'Privacy Policy', 'Disagree', 'Agree', 'Close'],
    ja: ['Cookie の設定', 'Cookie による利用状況の測定に同意すると、ウェブサイトと Web 版の改善に役立ちます。', '設定はいつでも「Cookie の設定」で変更できます。', 'プライバシーポリシー', '同意しない', '同意する', '閉じる'],
    ko: ['쿠키 설정', '쿠키로 사용 현황을 측정하는 데 동의하면 웹사이트와 웹 버전을 개선하는 데 도움이 돼요.', '언제든지 ‘쿠키 설정’에서 바꿀 수 있어요.', '개인정보처리방침', '동의 안 함', '동의', '닫기'],
    it: ['Impostazioni cookie', 'Puoi accettare i cookie che misurano l’utilizzo e ci aiutano a migliorare il sito e la versione web.', 'Puoi cambiare scelta in qualsiasi momento in «Impostazioni cookie».', 'Informativa sulla privacy', 'Rifiuta', 'Accetta', 'Chiudi'],
    de: ['Cookie-Einstellungen', 'Du kannst Cookies zustimmen, die die Nutzung messen und uns helfen, Website und Web-App zu verbessern.', 'Du kannst das jederzeit unter „Cookie-Einstellungen“ ändern.', 'Datenschutzerklärung', 'Ablehnen', 'Zustimmen', 'Schließen'],
    es: ['Configuración de cookies', 'Puedes aceptar cookies que miden el uso y nos ayudan a mejorar el sitio web y la versión web.', 'Puedes cambiarlo cuando quieras en «Configuración de cookies».', 'Política de privacidad', 'Rechazar', 'Aceptar', 'Cerrar'],
    'pt-PT': ['Definições de cookies', 'Pode aceitar cookies que medem a utilização e nos ajudam a melhorar o site e a versão web.', 'Pode alterar a sua escolha a qualquer momento em “Definições de cookies”.', 'Política de privacidade', 'Rejeitar', 'Aceitar', 'Fechar'],
  };
  var TICK = 'M5 12.5l4.5 4.5L19 7.5';
  var CROSS = 'M6 6l12 12M18 6L6 18';

  var listeners = [];
  var boxListeners = [];
  var box = null;
  var reopened = false;
  // Where the focus came from into the box, and whether Tab has taken it
  // into the first ask.
  var from = null;
  var tabbedIn = false;
  var language = null;
  var lift = 0;
  var measurement = null;
  // Whether /region.json has answered, and whether it is being asked for.
  var known = false;
  var asking = false;
  var settle;
  var record = read();
  var api = {
    state: null,
    europe: true,
    ready: new Promise(function (resolve) { settle = resolve; }),
    onChange: function (fn) {
      listeners.push(fn);
      if (api.state) fn(api.state, api.europe, false);
    },
    onBox: function (fn) {
      boxListeners.push(fn);
      fn(room());
    },
    set: function (choice) {
      record = { v: VERSION, choice: choice, at: new Date().toISOString() };
      try { localStorage.setItem(KEY, JSON.stringify(record)); } catch (e) {}
      hide();
      chosen();
    },
    open: function () { show(true); },
    use: function (id) {
      measurement = id;
      if (api.state) disable(api.state !== 'allowed');
    },
    speak: function (tag) {
      if (language === tag) return;
      language = tag;
      if (box) show(reopened);
    },
    place: function (px) {
      lift = px;
      if (box) box.style.setProperty('--ck-lift', lift + 'px');
    },
  };
  window.marthaConsent = api;
  // Until /region.json answers, as in Europe.
  window.marthaNoChurch = true;

  // GA4 reads the page's title, and the one the server gives a church's page
  // is the church's name (functions/src/churchPage.ts): in Europe it reads as
  // the app's while the app is counted. The tab shows the real one.
  var title = window.Document && Object.getOwnPropertyDescriptor(window.Document.prototype, 'title');
  if (title) {
    Object.defineProperty(document, 'title', {
      configurable: true,
      get: function () {
        var hidden = api.state === 'allowed' && api.europe && document.querySelector('script[type="martha/boot"]');
        return hidden ? '馬大別忙' : title.get.call(document);
      },
      set: function (value) { title.set.call(document, value); },
    });
  }

  /** The choice kept on this device; null when none holds any more. */
  function read() {
    try {
      var kept = JSON.parse(localStorage.getItem(KEY));
      if (holds(kept)) return kept;
    } catch (e) {}
    return null;
  }

  function holds(kept) {
    return kept.v === VERSION && (kept.choice === 'granted' || kept.choice === 'denied') && Date.now() - Date.parse(kept.at) < KEPT;
  }

  function disable(off) {
    if (measurement) window['ga-disable-' + measurement] = off;
  }

  /** The analytics cookies (_ga*), set for this host or a domain above it. */
  function forget() {
    var host = location.hostname.split('.');
    document.cookie.split(';').forEach(function (pair) {
      var name = pair.split('=')[0].trim();
      if (!/^_ga($|_)/.test(name)) return;
      var gone = name + '=; Max-Age=0; path=/';
      document.cookie = gone;
      for (var i = 0; i < host.length - 1; i++) document.cookie = gone + '; domain=.' + host.slice(i).join('.');
    });
  }

  function become(state, pressed) {
    api.state = state;
    disable(state !== 'allowed');
    if (state !== 'allowed') forget();
    settle(state);
    listeners.forEach(function (fn) { fn(state, api.europe, !!pressed); });
  }

  function follow(pressed) {
    become(record.choice === 'granted' ? 'allowed' : 'denied', pressed);
  }

  /** A choice just made, here or in another tab. */
  function chosen() {
    follow(true);
    // A refusal kept from before was followed without asking where this is.
    if (record.choice === 'granted' && !known && !asking) decide();
  }

  /** The region file: false outside Europe, true in it, unreadable or not all
   *  here in time; null when nothing came. */
  function region() {
    var timer;
    var late = new Promise(function (resolve) { timer = setTimeout(function () { resolve(true); }, 10000); });
    var answer = fetch(REGION_URL, { cache: 'no-store', credentials: 'omit' }).then(function (response) {
      if (!response.ok) return true;
      return response.json().then(function (data) { return !data || data.ask !== false; }, function () { return true; });
    }, function () { return null; });
    return Promise.race([answer, late]).then(function (result) {
      clearTimeout(timer);
      return result;
    });
  }

  function decide() {
    // Refused: nothing is counted wherever this is, so nothing to ask.
    if (record && record.choice === 'denied') return follow();
    asking = true;
    region().then(function (answer) {
      asking = false;
      known = answer !== null;
      var offline = answer === null && navigator.onLine === false;
      api.europe = answer !== false;
      window.marthaNoChurch = api.europe;
      if (offline) window.addEventListener('online', decide, { once: true });
      record = read() || record;
      if (record) follow();
      else if (!api.europe) become('allowed');
      else if (!offline) {
        become('ask');
        show(false);
      }
    });
  }

  function room() {
    return box && !reopened ? box.offsetHeight + 12 : 0;
  }

  function tellRoom() {
    boxListeners.forEach(function (fn) { fn(room()); });
  }

  function hide() {
    if (!box) return;
    var inside = box.contains(document.activeElement);
    box.remove();
    box = null;
    if (inside) giveBack();
    from = null;
    tabbedIn = false;
    document.documentElement.classList.remove('ck-open');
    tellRoom();
  }

  function giveBack() {
    if (from && from.isConnected) from.focus({ preventScroll: true });
    else if (document.activeElement && document.activeElement.blur) document.activeElement.blur();
  }

  /** Whether the focus is where text is typed. */
  function typing() {
    var at = document.activeElement;
    while (at && at.shadowRoot && at.shadowRoot.activeElement) at = at.shadowRoot.activeElement;
    return !!at && (at.isContentEditable || /^(INPUT|TEXTAREA|SELECT)$/.test(at.tagName));
  }

  // Before the app's own listeners, which take Tab for itself and would
  // leave the box out of a keyboard's reach.
  function key(e) {
    if (!box) return;
    var down = e.type === 'keydown';
    if (down && e.key === 'Escape' && reopened) {
      e.preventDefault();
      e.stopImmediatePropagation();
      return hide();
    }
    var inApp = !!document.querySelector('script[type="martha/boot"]');
    var items = box.querySelectorAll('a, button');
    if (box.contains(e.target)) {
      e.stopImmediatePropagation();
      var at = Array.prototype.indexOf.call(items, e.target);
      // Past either end, in the app: back to it.
      if (down && inApp && e.key === 'Tab' && (e.shiftKey ? at <= 0 : at === items.length - 1)) {
        e.preventDefault();
        giveBack();
      }
    } else if (down && inApp && e.key === 'Tab' && (reopened || (!tabbedIn && !typing()))) {
      e.preventDefault();
      e.stopImmediatePropagation();
      tabbedIn = true;
      items[0].focus();
    }
  }
  window.addEventListener('keydown', key, true);
  window.addEventListener('keyup', key, true);

  /** And once more: after a click the app takes the focus back to itself. */
  function takeFocus(dialog) {
    dialog.focus({ preventScroll: true });
    setTimeout(function () {
      if (box === dialog && !dialog.contains(document.activeElement)) dialog.focus({ preventScroll: true });
    }, 100);
  }

  function add(parent, tag, attributes, text) {
    var element = document.createElement(tag);
    for (var name in attributes) element.setAttribute(name, attributes[name]);
    if (text) element.textContent = text;
    return parent.appendChild(element);
  }

  function mark(parent, path, size) {
    var svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
    var attributes = { viewBox: '0 0 24 24', width: size, height: size, fill: 'none', stroke: 'currentColor', 'stroke-width': 2.2, 'stroke-linecap': 'round', 'stroke-linejoin': 'round', 'aria-hidden': 'true' };
    for (var name in attributes) svg.setAttribute(name, attributes[name]);
    var line = document.createElementNS('http://www.w3.org/2000/svg', 'path');
    line.setAttribute('d', path);
    svg.appendChild(line);
    parent.appendChild(svg);
  }

  function tagNow() {
    var tag = language || document.documentElement.lang || '';
    if (tag === 'zh') return 'zh-Hant';
    if (tag === 'pt') return 'pt-PT';
    return WORDS[tag] ? tag : 'en';
  }

  function show(again) {
    if (window.marthaWeChat) return;
    if (!document.body) {
      document.addEventListener('DOMContentLoaded', function () { show(again); });
      return;
    }
    var inside = !!box && box.contains(document.activeElement);
    if (box) box.remove();
    reopened = again;
    var tag = tagNow();
    var words = WORDS[tag];
    var inApp = !!document.querySelector('script[type="martha/boot"]');
    var attributes = { class: 'ck', lang: tag, 'aria-label': words[0] };
    // Opened again: a dialog that takes the focus. Not a button of it, which
    // the key that opened it might press.
    if (again) {
      attributes.role = 'dialog';
      attributes.tabindex = '-1';
    }
    box = add(document.body, 'section', attributes);
    box.addEventListener('focusin', function (e) {
      if (e.relatedTarget && !this.contains(e.relatedTarget)) from = e.relatedTarget;
    }.bind(box));
    var text = add(box, 'div', { class: 'ck-text' });
    if (again) {
      var head = add(text, 'div', { class: 'ck-head' });
      add(head, 'h2', {}, words[0]);
      var close = add(head, 'button', { type: 'button', class: 'ck-x', 'aria-label': words[6] });
      mark(close, CROSS, 20);
      close.addEventListener('click', hide);
    }
    var p = add(text, 'p', {});
    // No space between sentences in Chinese and Japanese.
    add(p, 'span', {}, words[1] + (/^(zh|ja)/.test(tag) ? '' : ' ') + words[2] + ' ');
    var link = { href: (tag === 'zh-Hant' ? '' : '/' + tag) + '/privacy' + (inApp ? '?lang=' + tag : '') };
    if (inApp) link.target = '_blank';
    add(p, 'a', link, words[3]);
    var buttons = add(box, 'div', { class: 'ck-btns' });
    var ticked = record ? record.choice : api.state === 'allowed' ? 'granted' : null;
    [['denied', words[4]], ['granted', words[5]]].forEach(function (pair) {
      var attributes = { type: 'button', 'data-choice': pair[0] };
      if (again) attributes['aria-pressed'] = String(ticked === pair[0]);
      var button = add(buttons, 'button', attributes);
      if (again && ticked === pair[0]) mark(button, TICK, 18);
      add(button, 'span', {}, pair[1]);
      button.addEventListener('click', function () { api.set(pair[0]); });
    });
    box.style.setProperty('--ck-lift', lift + 'px');
    if (!again) document.documentElement.classList.add('ck-open');
    // Rebuilt under the focus (the language changed), it keeps it.
    if (again) takeFocus(box);
    else if (inside) box.querySelectorAll('a, button')[0].focus();
    tellRoom();
  }

  // The link at the foot of the website's pages.
  document.addEventListener('click', function (e) {
    if (!e.target.closest || !e.target.closest('[data-cookie-settings]')) return;
    e.preventDefault();
    show(true);
  });
  window.addEventListener('storage', function (e) {
    if (e.key !== KEY || !read()) return;
    record = read();
    hide();
    chosen();
  });
  // Back on a page the browser had put away, which hears no storage event: a
  // choice made on another page since is followed here too.
  window.addEventListener('pageshow', function (e) {
    var kept = e.persisted && read();
    if (!kept) return;
    record = kept;
    if (api.state === (kept.choice === 'granted' ? 'allowed' : 'denied')) return;
    hide();
    chosen();
  });
  // A tab left open past the 6 months: counting stops, and it is judged again.
  document.addEventListener('visibilitychange', function () {
    if (document.visibilityState !== 'visible' || !record || holds(record)) return;
    record = read();
    if (record) return follow();
    if (api.europe) become('ask');
    decide();
  });
  window.addEventListener('resize', function () { if (box) tellRoom(); });
  decide();
})();
