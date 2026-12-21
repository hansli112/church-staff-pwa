// 首頁首屏：循環短片的暫停鈕，和「看完整介紹」的燈箱。
// 點按鈕之前，頁面不載入任何 YouTube 資源。
(function () {
  var LANDSCAPE_ID = '3VDXb0rDse0';
  var VERTICAL_ID = 'iGBxF-E6xu4';
  // 直式版公開之前，手機也播橫式版
  var VERTICAL_LIVE_AT = '2026-12-23T18:00:00+08:00';

  var button = document.querySelector('.intro-watch');
  if (!button) return;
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
      if (p && p.catch) p.catch(function () { toggle.hidden = true; });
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
  var onKey = function (e) { if (e.key === 'Escape') close(); };

  function close() {
    if (!dialog) return;
    document.removeEventListener('keydown', onKey);
    dialog.remove(); // iframe 一起移除，影片就停了
    dialog = null;
    document.body.style.overflow = '';
    button.focus();
  }

  function open() {
    var vertical = window.matchMedia('(max-width: 640px)').matches && Date.now() >= Date.parse(VERTICAL_LIVE_AT);
    dialog = document.createElement('div');
    dialog.className = 'lightbox' + (vertical ? ' vertical' : '');
    dialog.setAttribute('role', 'dialog');
    dialog.setAttribute('aria-modal', 'true');
    dialog.setAttribute('aria-label', button.textContent);
    var x = document.createElement('button');
    x.type = 'button';
    x.className = 'lightbox-close';
    x.setAttribute('aria-label', text.close);
    x.textContent = '\u00d7';
    x.addEventListener('click', close);
    var frame = document.createElement('div');
    frame.className = 'lightbox-frame';
    var iframe = document.createElement('iframe');
    iframe.src = 'https://www.youtube-nocookie.com/embed/' + (vertical ? VERTICAL_ID : LANDSCAPE_ID) + '?autoplay=1&rel=0';
    iframe.title = button.textContent;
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
    x.focus();
  }

  button.addEventListener('click', open);
})();
