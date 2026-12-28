/*martha-site-analytics*/
// GA4 on the website's pages (scripts/build-site.mjs puts it inline, when
// SITE_ANALYTICS=on; not on the support page or the 404). It counts only as
// the cookie consent script (landing/consent.js) says, in the same GA4
// property as the web app. What keeps invite codes and, in Europe, church
// IDs out of what is sent runs before it (/*martha-ga*/, app/web/index.html):
// a visitor who comes from the app has its address as the referrer.
(function () {
  // scripts/build-site.mjs fills this in.
  var SITE = {};

  // Sent on from another language's page (chooser, scripts/build-site.mjs):
  // the site the visitor came from, out of the address at once and held here
  // only. Anyone can write an address: a site's name, or nothing.
  var from = null;
  var carried = /[#&]martha-from=([^&]*)$/.exec(location.hash);
  if (carried) {
    history.replaceState(history.state, '', location.pathname + location.search + location.hash.slice(0, carried.index));
    try { from = decodeURIComponent(carried[1]); } catch (e) {}
    if (!/^(?:https?|android-app):\/\/[^\/?#]+\/$/.test(from)) from = null;
  }

  if (location.origin !== SITE.origin) return;
  var consent = window.marthaConsent;
  var allowed = false;
  // gtag.js has been put in the page.
  var loaded = false;
  var loading = false;

  function gtag() { window.dataLayer.push(arguments); }

  function load() {
    loading = false;
    if (!allowed || loaded) return;
    loaded = true;
    var script = document.createElement('script');
    script.async = true;
    script.src = 'https://www.googletagmanager.com/gtag/js?id=' + SITE.id;
    document.head.appendChild(script);
  }

  /** After the page has loaded, so that it is not slower for it. */
  function later() {
    if (loading || loaded) return;
    loading = true;
    function idle() {
      if (window.requestIdleCallback) window.requestIdleCallback(load, { timeout: 3000 });
      else setTimeout(load, 200);
    }
    if (document.readyState === 'complete') idle();
    else window.addEventListener('load', idle);
  }

  /** Whether a choice is kept: with none, opening the page again would forget a refusal. */
  function kept() {
    try {
      return !!localStorage.getItem('analyticsConsent');
    } catch (e) {
      return false;
    }
  }

  consent.use(SITE.id);
  consent.onChange(function (state) {
    var before = allowed;
    allowed = state === 'allowed';
    if (allowed) {
      if (!window.dataLayer) {
        window.dataLayer = [];
        gtag('js', new Date());
        // 180 days, as the choice is kept. Nothing for ads.
        var config = { cookie_expires: 15552000, allow_google_signals: false, allow_ad_personalization_signals: false };
        if (from) config.page_referrer = from;
        gtag('config', SITE.id, config);
      }
      later();
    } else if (before) {
      if (!loaded) delete window.dataLayer;
      else if (kept()) location.reload();
    }
  });

  var network = new URLSearchParams(location.search).get('utm_source');
  // Instagram writes ig on the link in a profile itself.
  if (network === 'ig') network = 'instagram';
  if (SITE.networks.indexOf(network) < 0) network = null;

  function send(name, params) {
    params.page = SITE.page;
    params.app_language = SITE.language;
    if (network) params.network = network;
    gtag('event', name, params);
  }

  // Read as it is pressed: a script at the foot of the page changes the
  // store links (STORE_SOURCE, scripts/build-site.mjs).
  document.addEventListener('click', function (e) {
    if (!allowed) return;
    var link = e.target.closest && e.target.closest('a[href]');
    if (!link) return;
    var url = new URL(link.href, SITE.origin);
    if (url.hostname === 'apps.apple.com') send('get_app', { store: 'appStore' });
    else if (url.hostname === 'play.google.com') send('get_app', { store: 'googlePlay' });
    else if (url.origin === SITE.origin && url.pathname === '/home') send('use_web', { via: 'site' });
  });
})();
