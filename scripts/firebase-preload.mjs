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
// the old one. Also lists there the scripts firebase_core_web writes into the
// page to import them, for the page's policy (release-web.mjs, csp.mjs). Run
// by hosting-predeploy.sh, before release-web.mjs.
//
//   node scripts/firebase-preload.mjs app/build/web app/.dart_tool/package_config.json
import { readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { scriptHash } from './csp.mjs';

const placeholder = '<!--firebase-preload-->';

// What firebase_core_web imports, as the FlutterFire packages the app uses
// register them: firebase-app.js, and Firestore's as its pipelines bundle.
export const modules = ['app', 'auth', 'firestore-pipelines', 'functions', 'storage', 'analytics', 'messaging'];

/** The source of firebase_core_web's lib/src/[file], as the app uses it. */
function coreWeb(packageConfigPath, file) {
  const config = JSON.parse(readFileSync(packageConfigPath, 'utf8'));
  const core = config.packages.find((p) => p.name === 'firebase_core_web');
  if (!core) throw new Error('firebase_core_web is not among the app\'s packages');
  const dir = new URL(core.rootUri.endsWith('/') ? core.rootUri : `${core.rootUri}/`, new URL(`file://${packageConfigPath}`));
  return readFileSync(fileURLToPath(new URL(`lib/src/${file}`, dir)), 'utf8');
}

export function sdkVersion(packageConfigPath) {
  const source = coreWeb(packageConfigPath, 'firebase_sdk_version.dart');
  const version = /supportedFirebaseJsSdkVersion\s*=\s*'(\d+\.\d+\.\d+)'/.exec(source)?.[1];
  if (!version) throw new Error('no supportedFirebaseJsSdkVersion in firebase_core_web');
  return version;
}

/**
 * firebase_core_web imports each module from an inline script it writes into
 * the page (injectSrcScript), one way where the browser has Trusted Types
 * and another where not: their hashes, read from its source. An upgrade
 * that writes them otherwise stops the build here, or the page's policy
 * would stop the app.
 */
export function scriptHashes(packageConfigPath) {
  const version = sdkVersion(packageConfigPath);
  // Dart drops the first line of a ''' string when it is blank.
  const templates = [...coreWeb(packageConfigPath, 'firebase_core_web.dart').matchAll(/'''\s*?\n(\s*window\.ff_trigger_\$windowVar = [\s\S]*?)'''/g)].map((m) => m[1]);
  if (templates.length !== 2 || templates.some((t) => /\$(?!windowVar\b|stringUrl\b)/.test(t))) throw new Error('firebase_core_web writes its scripts another way: see injectSrcScript');
  const names = { app: 'core', 'firestore-pipelines': 'firestore' };
  return modules.flatMap((m) => templates.map((t) => scriptHash(t
    .replaceAll('$windowVar', `firebase_${names[m] ?? m}`)
    .replaceAll('$stringUrl', `https://www.gstatic.com/firebasejs/${version}/firebase-${m}.js`))));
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
  writeFileSync(path, html.replace(placeholder, () => `<meta name="martha-script-hashes" content="${scriptHashes(packageConfig).join(' ')}">\n  ${preloadTags(sdkVersion(packageConfig))}`));
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
  try { run(); } catch (error) { console.error(`firebase-preload: ${error.message}`); process.exitCode = 1; }
}
