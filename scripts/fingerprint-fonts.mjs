// Names the web build's fonts after their contents, and points
// assets/FontManifest.json at the new names. Flutter keeps only the icons
// the app uses, so MaterialIcons-Regular.otf changes with every build under
// the same name: a phone holding yesterday's copy shows blanks for new
// icons. Named after their contents, fonts can be cached for good (the
// hashed-font header in firebase.json, which knows these names: 10 hex
// digits before the extension). Run on every Hosting deploy
// (hosting-predeploy.sh). Copies first, then the manifest, then removes the
// old names, so a run cut short can simply run again.
//
// It also drops the Material Symbols families the app never draws with:
// it uses only Symbols.*_rounded. A native build cuts each icon font down
// to the icons used; the web build cuts down Rounded but ships Outlined
// (10.6 MB) and Sharp (8.8 MB) whole, and the web engine downloads every
// font in the manifest before its first frame.
// test/design/symbols_test.dart fails should the app use another style.
//
//   node scripts/fingerprint-fonts.mjs app/build/web
import { createHash } from 'node:crypto';
import { copyFileSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const web = process.argv[2];
const manifestPath = join(web, 'assets', 'FontManifest.json');
const manifest = JSON.parse(readFileSync(manifestPath, 'utf8'));
const named = /\.[0-9a-f]{10}\.(otf|ttf)$/;

const unused = new Set([
  'packages/material_symbols_icons/MaterialSymbolsOutlined',
  'packages/material_symbols_icons/MaterialSymbolsSharp',
]);
const dropped = [];
for (const family of manifest.filter((f) => unused.has(f.family))) {
  for (const font of family.fonts) dropped.push(join(web, 'assets', font.asset));
}
manifest.splice(0, manifest.length, ...manifest.filter((f) => !unused.has(f.family)));

const old = [];
for (const family of manifest) {
  for (const font of family.fonts) {
    if (named.test(font.asset)) continue;
    const from = join(web, 'assets', font.asset);
    const hash = createHash('sha256').update(readFileSync(from)).digest('hex').slice(0, 10);
    const asset = font.asset.replace(/\.(otf|ttf)$/, `.${hash}.$1`);
    copyFileSync(from, join(web, 'assets', asset));
    font.asset = asset;
    old.push(from);
  }
}
writeFileSync(manifestPath, JSON.stringify(manifest));
for (const file of [...old, ...dropped]) rmSync(file, { force: true });
// Fail closed: neither may reach the deploy, by the manifest or a file. A
// file already named after its contents is an older release's font that
// fingerprint-web.mjs put back from the archive (a first run's last step,
// so a Hosting deploy's retry runs this over it): it stays at its old URL
// for a tab still on that release, and the manifest no longer names it.
const left = JSON.stringify(manifest).match(/MaterialSymbols(?:Outlined|Sharp)/) ??
  readdirSync(join(web, 'assets'), { recursive: true }).find((f) => /MaterialSymbols(?:Outlined|Sharp)/.test(f) && !named.test(f));
if (left) {
  console.error(`fingerprint-fonts: unused Material Symbols font still in the build: ${left}`);
  process.exit(1);
}
