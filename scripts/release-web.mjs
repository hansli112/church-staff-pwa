// Packages a strict app release after fingerprint-web. The archive is
// additive and project-scoped: never rotate away a published boot/chunk URL
// (scripts/prune-web-archive.mjs drops releases after 14 days).
import { existsSync, lstatSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { Script } from 'node:vm';
import { fileURLToPath } from 'node:url';
import { APP_SCRIPTS, scriptPolicy } from './csp.mjs';
import { archivedIds, isProject, releasePaths, releasePointer, sha256 as sha } from './web-archive.mjs';

function tree(dir, prefix = '') {
  const out = [];
  for (const item of readdirSync(dir, { withFileTypes: true }).sort((a, b) => a.name < b.name ? -1 : 1)) {
    if (!/^[A-Za-z0-9_.-]+$/.test(item.name) || item.name.startsWith('.')) throw new Error('unsupported release asset path');
    const path = `${prefix}${item.name}`;
    if (item.isDirectory()) out.push(...tree(join(dir, item.name), `${path}/`));
    else if (item.isFile()) out.push({ path, bytes: readFileSync(join(dir, item.name)) });
    else throw new Error(`unsupported release asset: ${path}`);
  }
  return out;
}
function immutableWrite(path, bytes) {
  if (existsSync(path)) {
    if (!lstatSync(path).isFile() || !readFileSync(path).equals(Buffer.from(bytes))) throw new Error(`immutable release collision: ${path}`);
    return;
  }
  mkdirSync(dirname(path), { recursive: true });
  writeFileSync(path, bytes, { flag: 'wx' });
}
function run() {
  const [web, archiveFlag, archive, projectFlag, project] = process.argv.slice(2);
  if (!web || archiveFlag !== '--archive' || !archive || projectFlag !== '--project' || !isProject(project)) {
    throw new Error('usage: release-web.mjs <web> --archive <dir> --project <id>');
  }
  if (readFileSync(join(web, '.web-assets-project'), 'utf8') !== project) throw new Error('release build belongs to another project');
  const inputPath = join(web, '.martha-release-input');
  const currentHtml = readFileSync(join(web, 'app.html'), 'utf8');
  const html = currentHtml.includes('/*martha-boot*/') ? readFileSync(inputPath, 'utf8') : currentHtml;
  if (!html.includes('src="flutter_bootstrap.js"') || !html.includes('src="martha_app.js"')) throw new Error('expected app shell and update runtime scripts');
  const bootstrap = readFileSync(join(web, 'flutter_bootstrap.js'), 'utf8');
  const config = JSON.parse(/_flutter\.buildConfig\s*=\s*(\{[\s\S]*?\})\s*;/.exec(bootstrap)?.[1]);
  const builds = config.builds.filter((build) => build?.compileTarget === 'dart2js');
  const wasmBuilds = config.builds.filter((build) => build?.compileTarget === 'dart2wasm');
  if (builds.length !== 1 || wasmBuilds.length > 1) throw new Error('expected one dart2js release build, and at most one dart2wasm');
  const main = builds[0].mainJsPath;
  if (!/^main\.dart\.[0-9a-f]{10}\.js$/.test(main)) throw new Error('main entry point must be content-named');
  const mainBytes = readFileSync(join(web, main));
  if (!main.includes(sha(mainBytes).slice(0, 10))) throw new Error('main entry point hash mismatch');
  const base = /\/\*martha-assets\*\/\s*"(asset-bundles\/[0-9a-f]{10}\/)"/.exec(bootstrap)?.[1];
  if (!base) throw new Error('asset bundle must be bound to the bootstrap');
  const chunks = [...new Set(mainBytes.toString().match(/main\.dart\.js_\d+\.part\.[0-9a-f]{10}\.js/g) ?? [])].sort();
  const hashed = (path, kind) => {
    const bytes = readFileSync(join(web, path));
    if (!path.includes(sha(bytes).slice(0, 10))) throw new Error(`${kind} hash mismatch: ${path}`);
    return { path, bytes };
  };
  const wasmEntries = wasmBuilds.flatMap((build) => [build.mainWasmPath, build.jsSupportRuntimePath]).map((path) => {
    if (!/^main\.dart\.[0-9a-f]{10}\.(?:wasm|mjs)$/.test(path)) throw new Error('wasm entry points must be content-named');
    return hashed(path, 'wasm entry point');
  });
  // Installed with the app from its first visit: what it needs to start, and
  // the images it draws (assets/icons, assets/add_to_home; 0.5 MB). An app
  // opened again after its release has left Hosting has only these.
  const installed = (path) => /(?:AssetManifest\.(?:bin|json|bin\.json)|FontManifest\.json|app_zh\.arb|MaterialIcons(?:-Regular)?\.[a-f0-9]+\.(?:otf|ttf)|CupertinoIcons\.[a-f0-9]+\.ttf|MaterialSymbolsRounded\.[a-f0-9]+\.ttf)$/.test(path) ||
    /^asset-bundles\/[0-9a-f]{10}\/assets\/assets\/.+\.png$/.test(path);
  // The loader runs either the JS main or the wasm main and its module, by
  // browser. Like the engine files, a first install caches only what this
  // page used; an update stages them all.
  const shared = [...[{ path: main, bytes: mainBytes }, ...wasmEntries].map((file) => ({ ...file, optional: true, engine: true })), ...chunks.map((path) => ({ ...hashed(path, 'deferred chunk'), optional: true })), ...tree(join(web, base, 'assets'), `${base}assets/`).map((file) => ({ ...file, optional: !installed(file.path) }))];
  const local = [
    ...tree(join(web, 'icons'), 'icons/').map((file) => ({ ...file, optional: file.path !== 'icons/Icon-192.png' })),
    ...tree(join(web, 'canvaskit'), 'canvaskit/').map((file) => ({ ...file, optional: true, engine: true })),
    { path: 'favicon.png', bytes: readFileSync(join(web, 'favicon.png')), optional: false },
    // manifest-<language>.json: app/web/index.html's script picks one.
    ...readdirSync(web).filter((f) => /^manifest(?:-[A-Za-z-]+)?\.json$/.test(f)).sort().map((path) => ({ path, bytes: readFileSync(join(web, path)), optional: false })),
    { path: 'martha_app.js', bytes: readFileSync(join(web, 'martha_app.js')), optional: false },
  ];
  // Identity includes the unbound inputs; binding a release URL into its own
  // HTML/bootstrap would otherwise make the content hash self-referential.
  // The headers too: the app's worker keeps the shell with the ones it came
  // with, and fetches it again only for another release.
  const { headers } = JSON.parse(readFileSync(new URL('../firebase.json', import.meta.url), 'utf8')).hosting;
  const identity = sha(JSON.stringify({ project, html, bootstrap, headers, files: [...shared, ...local].map((file) => [file.path, sha(file.bytes), file.optional, file.engine ?? false]), packager: sha(readFileSync(fileURLToPath(import.meta.url))), policy: sha(readFileSync(new URL('./csp.mjs', import.meta.url))), format: sha(readFileSync(fileURLToPath(new URL('./web-archive.mjs', import.meta.url)))), worker: sha(readFileSync(join(web, 'martha_app_sw.js'))) }));
  const id = identity.slice(0, 20);
  const { prefix, shell, bootstrap: bootstrapUrl, metadata: metadataUrl } = releasePaths(id);
  const metadata = { schema: 1, project, id, metadata: metadataUrl };
  // The scripts firebase_core_web will write into the page (firebase-preload.mjs).
  const listed = /<meta name="martha-script-hashes" content="([^"]*)">\s*/.exec(html);
  const boundHtml = scriptPolicy(html
    .replace(listed?.[0] ?? '', '')
    .replace('<head>', `<head><script>/*martha-boot*/window.marthaBootRelease=Object.freeze(${JSON.stringify(metadata)});</script>`)
    .replaceAll('src="flutter_bootstrap.js"', `src="/${prefix}flutter_bootstrap.js"`)
    .replaceAll('src="martha_app.js"', `src="/${prefix}martha_app.js"`)
    .replace(/(?:src|href)="((?:icons\/[^"\s]+|favicon\.png|manifest\.json))"/g, (match, path) => match.replace(path, `/${prefix}${path}`)), { sources: APP_SCRIPTS, hashes: listed?.[1].split(' ') });
  if (boundHtml === html || !boundHtml.includes('/*martha-boot*/')) throw new Error('expected a complete app HTML head');
  // The platform loader must never register Flutter's obsolete worker or
  // fetch an unversioned/CDN engine beneath a versioned main entry point.
  // The wasm renderer stays single-threaded: multi-threaded skwasm needs
  // cross-origin isolation, which would break the Google sign-in popup, and
  // corrupts text on some Flutter versions (flutter/flutter#190039).
  const boundBootstrap = bootstrap.replace('_flutter.loader.load(', `_flutter.loader.load(((options={})=>({...options,serviceWorkerSettings:undefined,config:{...options.config,canvasKitBaseUrl:"/${prefix}canvaskit/",forceSingleThreadedSkwasm:true}}))(`);
  // Close the one outer wrapper at the last loader call's trailing semicolon.
  const finalBootstrap = boundBootstrap.replace(/\);\s*$/, '));');
  new Script(finalBootstrap);
  const files = [
    ...shared.map((file) => ({ ...file, url: `/${file.path}` })),
    ...local.map((file) => ({ ...file, url: `/${prefix}${file.path}` })),
    { url: shell, bytes: Buffer.from(boundHtml), optional: false },
    { url: bootstrapUrl, bytes: Buffer.from(finalBootstrap), optional: false },
  ];
  const manifest = {
    schema: 1, project, id, identity, shell, bootstrap: bootstrapUrl,
    files: files.map(({ url, bytes, optional, engine }) => ({ url, sha256: sha(bytes), size: bytes.length, optional, ...(engine ? { engine: true } : {}) })),
  };
  const manifestBytes = Buffer.from(JSON.stringify(manifest));
  const pointer = releasePointer({ project, id, manifestBytes });
  const releaseFiles = [...files.filter((file) => file.url.startsWith(`/${prefix}`)),
    { url: pointer.manifest, bytes: manifestBytes }, { url: metadata.metadata, bytes: Buffer.from(JSON.stringify(pointer)) }];
  const history = join(archive, project);
  // Validate all existing immutable destinations before publishing any part.
  for (const file of releaseFiles) {
    for (const dir of [web, history]) {
      const target = join(dir, file.url.slice(1));
      if (existsSync(target) && (!lstatSync(target).isFile() || !readFileSync(target).equals(file.bytes))) throw new Error('immutable release collision');
    }
  }
  for (const file of releaseFiles) {
    immutableWrite(join(web, file.url.slice(1)), file.bytes);
    immutableWrite(join(history, file.url.slice(1)), file.bytes);
  }
  for (const archived of archivedIds(history)) {
    for (const file of tree(join(history, 'releases', archived), `releases/${archived}/`)) immutableWrite(join(web, file.path), file.bytes);
  }
  writeFileSync(inputPath, html);
  writeFileSync(join(web, 'app.html'), boundHtml);
  writeFileSync(join(web, 'release.json'), JSON.stringify(pointer));
}
try { run(); } catch (error) { console.error(`release-web: ${error.message}`); process.exitCode = 1; }
