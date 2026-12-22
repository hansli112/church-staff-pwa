// 首頁首屏：循環短片的暫停鈕，和「看完整介紹」的燈箱；文章裡的影片連結
// （a.video-watch，直式）也開同一個燈箱。點按鈕之前，頁面不載入任何 YouTube 資源。
(function () {
  var LANDSCAPE_ID = 'UhgTnFJtEzA';
  var VERTICAL_ID = 'MtNCsP9KOeI';
  // 直式版公開之前，手機也播橫式版
  var VERTICAL_LIVE_AT = '2026-12-23T18:00:00+08:00';

  var button = document.querySelector('.intro-watch');
  var links = document.querySelectorAll('a.video-watch');
  if (!button && !links.length) return;
  var opener = null;
  var text = JSON.parse(document.getElementById('intro-text').textContent);

  // 循環短片：減少動態效果的人只看圖；play() 被拒也只看圖
  var video = document.querySelector('.hero-loop');
  if (video) {
    var wrap = video.parentNode;
    var still = window.matchMedia('(prefers-reduced-motion: reduce)');
    var toggle = document.createElement('button');
    toggle.type = 'button';
    toggle.className = 'hero-toggle';
    toggle.hidden = true;
    wrap.appendChild(toggle);
    var label = function () {
      var playing = !video.paused;
      toggle.setAttribute('aria-label', playing ? text.pause : text.play);
      toggle.dataset.state = playing ? 'playing' : 'paused';
    };
    var start = function () {
      var p = video.play();
      if (p && p.catch) p.catch(label); // 被拒（例如省電模式）：留著播放鈕，讓人自己按
    };
    video.addEventListener('play', label);
    video.addEventListener('pause', label);
    // 檔案載不到：最後一個 <source> 也失敗（或影片本身出錯），就只剩圖片
    video.addEventListener('error', function (e) {
      if (e.target === video || !e.target.nextElementSibling) toggle.hidden = true;
    }, true);
    toggle.addEventListener('click', function () {
      if (video.paused) start(); else video.pause();
    });
    toggle.hidden = false;
    label();
    if (!still.matches) start();
  }

  var dialog = null;
  var onKey = function (e) {
    if (e.key === 'Escape') { close(); return; }
    if (e.key !== 'Tab' || !dialog) return;
    // 焦點圈：Tab 只在關閉鈕和影片之間轉，不跑到底下的頁面
    var items = dialog.querySelectorAll('button, iframe');
    var first = items[0], last = items[items.length - 1];
    var at = document.activeElement;
    if (e.shiftKey && (at === first || !dialog.contains(at))) { e.preventDefault(); last.focus(); }
    else if (!e.shiftKey && (at === last || !dialog.contains(at))) { e.preventDefault(); first.focus(); }
  };

  // 焦點從影片（跨網域，收不到它裡面的按鍵）Tab 出來時，拉回關閉鈕
  var onFocusIn = function (e) {
    if (dialog && !dialog.contains(e.target)) dialog.querySelector('button').focus();
  };

  function close() {
    if (!dialog) return;
    document.removeEventListener('keydown', onKey);
    document.removeEventListener('focusin', onFocusIn);
    dialog.remove(); // iframe 一起移除，影片就停了
    dialog = null;
    document.body.style.overflow = '';
    opener.focus();
  }

  function open(from, id, vertical) {
    opener = from;
    dialog = document.createElement('div');
    dialog.className = 'lightbox' + (vertical ? ' vertical' : '');
    dialog.setAttribute('role', 'dialog');
    dialog.setAttribute('aria-modal', 'true');
    dialog.tabIndex = -1;
    dialog.setAttribute('aria-label', from.textContent);
    var x = document.createElement('button');
    x.type = 'button';
    x.className = 'lightbox-close';
    x.setAttribute('aria-label', text.close);
    x.textContent = '\u00d7';
    x.addEventListener('click', close);
    var frame = document.createElement('div');
    frame.className = 'lightbox-frame';
    var iframe = document.createElement('iframe');
    iframe.src = 'https://www.youtube-nocookie.com/embed/' + id + '?autoplay=1&rel=0';
    iframe.title = from.textContent;
    iframe.allow = 'autoplay; encrypted-media; picture-in-picture; fullscreen';
    iframe.allowFullscreen = true;
    frame.appendChild(iframe);
    dialog.appendChild(x);
    dialog.appendChild(frame);
    // 點背景關閉
    dialog.addEventListener('click', function (e) { if (e.target === dialog || e.target === frame) close(); });
    document.body.appendChild(dialog);
    document.body.style.overflow = 'hidden';
    document.addEventListener('keydown', onKey);
    document.addEventListener('focusin', onFocusIn);
    x.focus();
  }

  if (button) {
    button.addEventListener('click', function () {
      var vertical = window.matchMedia('(max-width: 640px)').matches && Date.now() >= Date.parse(VERTICAL_LIVE_AT);
      open(button, vertical ? VERTICAL_ID : LANDSCAPE_ID, vertical);
    });
  }
  Array.prototype.forEach.call(links, function (a) {
    a.addEventListener('click', function (e) {
      // 要開新分頁的點法照瀏覽器的
      if (e.button || e.metaKey || e.ctrlKey || e.shiftKey || e.altKey) return;
      e.preventDefault();
      open(a, a.dataset.video, true);
    });
  });
})();
