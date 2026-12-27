import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const root = join(dirname(fileURLToPath(import.meta.url)), '../..');
const html = readFileSync(join(root, 'app/web/index.html'), 'utf8');
// The page's own script for it, as the browser runs it.
const script = /<script>\s*(\/\*martha-viewport\*\/[\s\S]*?)<\/script>/.exec(html)?.[1];

const IPHONE = { platform: 'iPhone', maxTouchPoints: 5 };
// Measured on an iPhone 13: Safari's page without and with the App Store banner.
const TALL = 699;
const SHORT = 631;

/**
 * A page in Safari with Flutter on it. Flutter is as its engine has it
 * (full_page_dimensions_provider.dart): on iOS as tall as clientHeight, or
 * the visual viewport when that is taller and as wide, measured when it
 * starts and at the visual viewport's resize, not while typing.
 */
function page({ navigator = IPHONE, bare = false } = {}) {
  const size = { client: TALL, visual: TALL, clientWidth: 390, visualWidth: 390, scale: 1 };
  const flutter = { height: null, typing: false, asked: 0 };
  const timers = [];
  const on = { window: {}, visual: {} };
  const add = (where) => (name, fn) => (on[where][name] ??= []).push(fn);
  const fire = (where, name, event) => { for (const fn of on[where][name] ?? []) fn(event); };
  const measure = () => {
    const sameOrientation = Math.abs(visualViewport.width - size.clientWidth) < 1;
    return sameOrientation && visualViewport.height - size.client >= 1 ? visualViewport.height : size.client;
  };
  let observed = null;
  let observer = null;
  const visualViewport = {
    get height() { return size.visual / size.scale; },
    get width() { return size.visualWidth / size.scale; },
    get scale() { return size.scale; },
    addEventListener: add('visual'),
    dispatchEvent(event) { flutter.asked++; assert.ok(flutter.asked < 50, 'asks over and over'); fire('visual', event.type, event); return true; },
  };
  const body = {};
  const documentElement = { get clientHeight() { return size.client; }, get clientWidth() { return size.clientWidth; } };
  const window = {
    addEventListener: add('window'),
    visualViewport: bare ? undefined : visualViewport,
    ResizeObserver: bare ? undefined : class { constructor(fn) { observer = fn; } observe(el) { observed = el; } },
  };
  const context = {
    window, navigator, ResizeObserver: window.ResizeObserver,
    document: {
      body, documentElement,
      querySelector: (s) => (s === 'flutter-view' && flutter.height !== null ? { getBoundingClientRect: () => ({ height: flutter.height }) } : null),
    },
    Event: class { constructor(type) { this.type = type; this.isTrusted = false; } },
    setTimeout(fn, ms) { const t = { fn, ms }; timers.push(t); return t; },
    clearTimeout(t) { const i = timers.indexOf(t); if (i >= 0) timers.splice(i, 1); },
    Math, String,
  };
  runInNewContext(script, context);
  return {
    size, flutter,
    /** Flutter measures the page, and draws. */
    start() { flutter.height = measure(); add('visual')('resize', () => { if (!flutter.typing) flutter.height = measure(); }); },
    draw() { fire('window', 'flutter-first-frame', {}); },
    /** Safari lays the page out: <body>, which Flutter fixes to it, follows; <html>, around nothing, does not. */
    layout(height, width = size.clientWidth) { Object.assign(size, { client: height, clientWidth: width }); if (observed === body) observer([]); },
    /** The part that shows; Safari says so, or as on the iPhone that got stuck, not. */
    visual(height, { said = true, width = size.visualWidth } = {}) { Object.assign(size, { visual: height, visualWidth: width }); if (said) fire('visual', 'resize', { type: 'resize', isTrusted: true }); },
    zoom(scale) { size.scale = scale; fire('visual', 'resize', { type: 'resize', isTrusted: true }); },
    /** Time goes by until nothing is left to do. */
    settle() {
      for (let i = 0; timers.length; i++) { assert.ok(i < 50, 'never stops looking'); timers.shift().fn(); }
    },
  };
}

function drawn(options) {
  const p = page(options);
  p.start(); p.draw(); p.settle();
  return p;
}

test('the banner comes, and the layout follows after the visual viewport: Flutter is told again', () => {
  assert.ok(script, 'index.html has the script');
  const p = drawn();
  p.visual(SHORT);
  p.settle();
  p.layout(SHORT);
  assert.equal(p.flutter.height, TALL, 'cut off, as Flutter leaves it');
  p.settle();
  assert.equal(p.flutter.height, SHORT);
});

test('the banner comes and the visual viewport never says so', () => {
  const p = drawn();
  p.layout(SHORT);
  p.visual(SHORT, { said: false });
  p.settle();
  assert.equal(p.flutter.height, SHORT);
});

test('the page got shorter after Flutter measured it, before it drew, and nothing changes since', () => {
  const p = page();
  p.start();
  p.size.client = p.size.visual = SHORT;
  p.draw();
  p.settle();
  assert.equal(p.flutter.height, SHORT);
});

test('a page of the right height is left alone', () => {
  const p = drawn();
  assert.equal(p.flutter.asked, 0);
  // The banner closed, Safari saying so.
  p.layout(SHORT); p.visual(SHORT); p.settle();
  p.layout(TALL); p.visual(TALL); p.settle();
  // The toolbar out of the way: only the visual viewport is taller.
  p.visual(739); p.settle();
  assert.equal(p.flutter.height, 739);
  assert.equal(p.flutter.asked, 0);
});

test('the keyboard is not a shorter page', () => {
  const p = drawn();
  p.flutter.typing = true;
  p.visual(428); p.settle();
  assert.equal(p.flutter.height, TALL);
  assert.equal(p.flutter.asked, 0);
  p.flutter.typing = false;
  p.visual(TALL); p.settle();
  assert.equal(p.flutter.asked, 0);
});

test('a banner while typing: put right once the keyboard is gone', () => {
  const p = drawn();
  p.flutter.typing = true;
  p.visual(428); p.settle();
  p.layout(SHORT); p.settle();
  assert.equal(p.flutter.height, TALL, 'Flutter keeps its height while typing');
  assert.equal(p.flutter.asked, 0);
  p.visual(SHORT); // the keyboard goes before Flutter knows it is not typing
  p.flutter.typing = false;
  p.settle();
  assert.equal(p.flutter.height, SHORT);
});

test('the toolbar out of the way, then the keyboard: Flutter keeps the taller height, and is not asked', () => {
  const p = drawn();
  p.visual(739); p.settle();
  p.flutter.typing = true;
  p.visual(428); p.settle();
  assert.equal(p.flutter.height, 739);
  assert.equal(p.flutter.asked, 0);
  // It closes with the toolbar back, before Flutter knows it is not typing.
  p.visual(TALL);
  p.flutter.typing = false;
  p.settle();
  assert.equal(p.flutter.height, TALL);
  assert.equal(p.flutter.asked, 1);
});

test('only the bar of a hardware keyboard, too low to tell: asked a few times at most', () => {
  const p = drawn();
  p.flutter.typing = true;
  p.layout(SHORT); p.visual(SHORT - 55); p.settle();
  assert.equal(p.flutter.height, TALL);
  assert.ok(p.flutter.asked <= 2, `asked ${p.flutter.asked} times`);
});

test('turned, with the width and height of the page and of the visual viewport coming one after the other', () => {
  const p = drawn();
  for (const [height, width] of [[280, 750], [TALL, 390]]) {
    p.layout(height); p.layout(height, width);
    // The visual viewport may say so with the size it had before the turn.
    p.visual(p.size.visual); p.settle();
    assert.equal(p.flutter.height, height);
    p.visual(height); p.visual(height, { width }); p.settle();
    assert.equal(p.flutter.height, height);
  }
  assert.equal(p.flutter.asked, 0);
});

test('zoomed in, it waits until zoomed out', () => {
  const p = drawn();
  p.zoom(2);
  p.layout(SHORT); p.settle();
  assert.equal(p.flutter.asked, 0);
  p.size.visual = SHORT;
  p.flutter.typing = true; p.zoom(1); p.flutter.typing = false;
  p.settle();
  assert.equal(p.flutter.height, SHORT);
});

test('only in a browser on an iPhone or iPad: elsewhere, and from the home screen, Flutter is left to itself', () => {
  const cut = (navigator) => { const p = drawn({ navigator }); p.visual(SHORT); p.layout(SHORT); p.settle(); return p.flutter.asked; };
  assert.equal(cut({ platform: 'Linux armv81', maxTouchPoints: 5 }), 0, 'Android');
  assert.equal(cut({ platform: 'MacIntel', maxTouchPoints: 0 }), 0, 'Mac');
  assert.equal(cut({ platform: 'Win32', maxTouchPoints: 10 }), 0, 'Windows with a touch screen');
  assert.equal(cut({ ...IPHONE, standalone: true }), 0, 'home screen');
  assert.equal(cut({ ...IPHONE, standalone: false }), 1);
  assert.equal(cut({ platform: 'MacIntel', maxTouchPoints: 5 }), 1, 'iPad');
});

test('an old Safari without a ResizeObserver still starts', () => {
  assert.doesNotThrow(() => { drawn({ bare: true }); });
});
