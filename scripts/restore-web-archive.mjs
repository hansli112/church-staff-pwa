// Puts the release a site serves now back into the project's web archive
// (.firebase/web-assets/<project>), from the site itself. For when the
// archive was lost or made again from nothing, which prune-web-archive.mjs
// --live stops a deploy for: deploying without it would take that release
// off Hosting. Only the live release can be got back this way; older ones
// are no longer served.
//
//   node scripts/restore-web-archive.mjs .firebase/web-assets --project <id> --origin https://marthasit.com
//
// Every file is checked against the release's manifest before any is
// written; a file already archived must be the same.
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, renameSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';

const sha = (bytes) => createHash('sha256').update(bytes).digest('hex');
const releaseFile = (url, id) => /^\/main\.dart(?:\.js_\d+\.part)?\.[0-9a-f]{10}\.(?:js|wasm|mjs)$/.test(url) ||
  /^\/asset-bundles\/[0-9a-f]{10}\/assets\/(?:[A-Za-z0-9_.-]+\/)*[A-Za-z0-9_.-]+$/.test(url) ||
  (url.startsWith(`/releases/${id}/`) && /^[A-Za-z0-9_.\/-]+$/.test(url) && !url.includes('/../'));

async function download(origin, url) {
  const response = await fetch(new URL(url, origin), { cache: 'no-store', signal: AbortSignal.timeout(60000) });
  if (!response.ok) throw new Error(`${url}: HTTP ${response.status}`);
  return Buffer.from(await response.arrayBuffer());
}

async function run() {
  const [archive, ...rest] = process.argv.slice(2);
  const options = {};
  for (let i = 0; i < rest.length; i += 2) {
    if (!['--project', '--origin'].includes(rest[i]) || rest[i + 1] === undefined) throw new Error(`unknown option: ${rest[i]}`);
    options[rest[i]] = rest[i + 1];
  }
  const project = options['--project'];
  const origin = options['--origin'];
  if (!archive || !/^[a-z][a-z0-9-]{0,62}$/.test(project ?? '') || !origin) {
    throw new Error('usage: restore-web-archive.mjs <archive> --project <id> --origin <site origin>');
  }
  const pointerBytes = await download(origin, '/release.json');
  const p = JSON.parse(pointerBytes);
  if (p?.schema !== 1 || !/^[0-9a-f]{20}$/.test(p.id ?? '') || p.manifest !== `/releases/${p.id}/release-manifest.json` ||
      p.metadata !== `/releases/${p.id}/release.json`) throw new Error(`${origin}/release.json is not a release pointer`);
  if (p.project !== project) throw new Error(`${origin} serves project ${p.project}'s release, not ${project}'s`);
  const manifestBytes = await download(origin, p.manifest);
  if (sha(manifestBytes) !== p.manifestSha256) throw new Error(`${p.manifest} does not match release.json`);
  const manifest = JSON.parse(manifestBytes);
  if (manifest.id !== p.id || !Array.isArray(manifest.files)) throw new Error(`${p.manifest} is not release ${p.id}'s manifest`);

  const files = [];
  for (const file of manifest.files) {
    if (typeof file?.url !== 'string' || !releaseFile(file.url, p.id)) throw new Error(`unexpected file in the manifest: ${file?.url}`);
    const bytes = await download(origin, file.url);
    if (sha(bytes) !== file.sha256 || (file.size != null && bytes.length !== file.size)) {
      throw new Error(`${file.url} is not what release ${p.id} published (is the release still live?)`);
    }
    files.push({ url: file.url, bytes });
  }
  files.push({ url: p.manifest, bytes: manifestBytes }, { url: p.metadata, bytes: pointerBytes });

  const history = join(archive, project);
  for (const { url, bytes } of files) {
    const target = join(history, url.slice(1));
    if (existsSync(target) && !readFileSync(target).equals(bytes)) throw new Error(`${target} is already archived with other contents`);
  }
  // The manifest last: prune-web-archive.mjs takes a release folder with one
  // as complete.
  for (const { url, bytes } of [...files.filter((f) => f.url !== p.manifest), files.find((f) => f.url === p.manifest)]) {
    const target = join(history, url.slice(1));
    if (existsSync(target)) continue;
    mkdirSync(dirname(target), { recursive: true });
    writeFileSync(`${target}.partial`, bytes);
    renameSync(`${target}.partial`, target);
  }
  console.log(`restore-web-archive: release ${p.id} (${files.length} files) is in ${history}`);
}

try {
  await run();
} catch (error) {
  console.error(`restore-web-archive: ${error.message}`);
  process.exitCode = 1;
}
