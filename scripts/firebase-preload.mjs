// Starts the Firebase JS SDK's download with the page. The app's Dart code
// (firebase_core_web) imports it from www.gstatic.com only once main.dart.js
// has downloaded and run: firebase-app.js first, then each product's module
// side by side, which on a phone was the last step before the first frame.
// Preloaded, the modules are in the browser's cache by then; nothing runs
// until the app imports them, in the order it does.
//
// Fills in app/web/index.html's <!--firebase-preload--> in the web build's
// app.html, with the Firebase JS SDK version the app's firebase_core_web
// imports (its supportedFirebaseJsSdkVersion), so an upgrade never preloads
// the old one. Run by hosting-predeploy.sh, before release-web.mjs.
//
//   node scripts/firebase-preload.mjs app/build/web app/.dart_tool/package_config.json
import { readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const placeholder = '<!--firebase-preload-->';

// What firebase_core_web imports, as the FlutterFire packages the app uses
// register them: firebase-app.js, and Firestore's as its pipelines bundle.
export const modules = ['app', 'auth', 'firestore-pipelines', 'functions', 'storage', 'analytics', 'messaging'];

export function sdkVersion(packageConfigPath) {
  const config = JSON.parse(readFileSync(packageConfigPath, 'utf8'));
  const core = config.packages.find((p) => p.name === 'firebase_core_web');
  if (!core) throw new Error('firebase_core_web is not among the app\'s packages');
  const dir = new URL(core.rootUri.endsWith('/') ? core.rootUri : `${core.rootUri}/`, new URL(`file://${packageConfigPath}`));
  const source = readFileSync(fileURLToPath(new URL('lib/src/firebase_sdk_version.dart', dir)), 'utf8');
  const version = /supportedFirebaseJsSdkVersion\s*=\s*'(\d+\.\d+\.\d+)'/.exec(source)?.[1];
  if (!version) throw new Error('no supportedFirebaseJsSdkVersion in firebase_core_web');
  return version;
}

export function preloadTags(version) {
  return [
    '<link rel="preconnect" href="https://www.gstatic.com" crossorigin>',
    ...modules.map((m) => `<link rel="modulepreload" href="https://www.gstatic.com/firebasejs/${version}/firebase-${m}.js">`),
  ].join('\n  ');
}

function run() {
  const [web, packageConfig] = process.argv.slice(2);
  if (!web || !packageConfig) throw new Error('usage: firebase-preload.mjs <web> <package_config.json>');
  const path = join(web, 'app.html');
  const html = readFileSync(path, 'utf8');
  // Already filled in (a predeploy run again), or a shell without it.
  if (!html.includes(placeholder)) return;
  writeFileSync(path, html.replace(placeholder, preloadTags(sdkVersion(packageConfig))));
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
  try { run(); } catch (error) { console.error(`firebase-preload: ${error.message}`); process.exitCode = 1; }
}
