// Drops old app releases from the project's web archive
// (.firebase/web-assets/<project>), so each Hosting deploy stops carrying
// every release ever published. Keeps the releases packaged in the last
// --keep-days days, and at least the newest --keep of them, with the main
// entries, deferred chunks and asset bundles their manifests name.
//
//   node scripts/prune-web-archive.mjs .firebase/web-assets --project <id>
//     [--keep-days 14] [--keep 10] [--now <ISO time>] [--live <site origin>]
//
// --live: the site the deploy goes to. The release it serves now
// (release.json) must be in the archive, or this stops before anything is
// deleted: the deploy would take it, and every release before it, off
// Hosting, and tabs still running one would get the app page for its files
// (#170: the archive had been made again from nothing). It is always kept.
// A site with no release.json yet is fine; one that cannot be read is not.
//
// What an older release loses: an installed app last opened before then
// boots its cached shell once, then the latest; in that one session a
// deferred page (管理後台, 教會資訊, …) it never opened says 載入失敗.
// Loose fonts in assets/ are left as they are. Nothing is deleted when any
// release's manifest cannot be read.
import { existsSync, readdirSync, rmSync, statSync } from 'node:fs';
import { join } from 'node:path';
import { archivedReleases, bundleOf, isArchived, isBundleName, isMainEntryName, isProject, isReleaseId, releasesDir as releasesOf } from './web-archive.mjs';

/** The release [origin] serves now; null when it has none yet. */
async function liveRelease(origin, project) {
  const url = new URL('/release.json', origin).href;
  let response;
  try {
    response = await fetch(url, { cache: 'no-store', signal: AbortSignal.timeout(20000) });
  } catch (error) {
    throw new Error(`cannot read ${url} (${error.cause?.code ?? error.message}), so cannot tell whether the release live there is archived. Deploy when it can be read.`);
  }
  // Before any release, the `**` rewrite answers it with the app page.
  if (!response.ok || !/json/.test(response.headers.get('content-type') ?? '')) return null;
  const p = await response.json().catch(() => null);
  if (!p || !isReleaseId(p.id)) throw new Error(`${url} is not a release pointer`);
  if (p.project !== project) throw new Error(`${url} is project ${p.project}'s release, not ${project}'s`);
  return p.id;
}

async function run() {
  const [archive, ...rest] = process.argv.slice(2);
  const options = { '--keep-days': '14', '--keep': '10', '--now': new Date().toISOString(), '--live': '' };
  let project;
  for (let i = 0; i < rest.length; i += 2) {
    if (rest[i] === '--project') project = rest[i + 1];
    else if (rest[i] in options && rest[i + 1] !== undefined) options[rest[i]] = rest[i + 1];
    else throw new Error(`unknown option: ${rest[i]}`);
  }
  if (!archive || !isProject(project)) {
    throw new Error('usage: prune-web-archive.mjs <archive> --project <id> [--keep-days N] [--keep N] [--now ISO]');
  }
  const keepDays = Number(options['--keep-days']);
  const keepCount = Number(options['--keep']);
  const now = new Date(options['--now']).getTime();
  if (!(keepDays >= 0) || !Number.isInteger(keepCount) || keepCount < 1 || Number.isNaN(now)) throw new Error('invalid --keep-days, --keep or --now');

  const history = join(archive, project);
  const releasesDir = releasesOf(history);
  const live = options['--live'] ? await liveRelease(options['--live'], project) : null;
  if (live && !isArchived(history, live)) {
    throw new Error([
      `release ${live}, live on ${options['--live']}, is not in the archive (${releasesDir}).`,
      'Deploying would take it and every older release off Hosting; tabs still running them would get the app page for their files.',
      'Put it back first, from another checkout\'s .firebase/web-assets or from the site itself:',
      `  node scripts/restore-web-archive.mjs ${archive} --project ${project} --origin ${options['--live']}`,
    ].join('\n'));
  }
  if (!existsSync(releasesDir)) return;

  // Read every manifest before deleting anything.
  const releases = archivedReleases(history);

  const cutoff = now - keepDays * 86400000;
  const kept = releases.filter((r, i) => i < keepCount || r.packaged >= cutoff || r.id === live);
  const dropped = releases.filter((r) => !kept.includes(r));
  if (!dropped.length) return;

  const used = new Set(kept.flatMap((r) => r.urls));
  const bundlesUsed = new Set([...used].map(bundleOf).filter(Boolean));
  let removed = 0;
  for (const r of dropped) {
    rmSync(join(releasesDir, r.id), { recursive: true, force: true });
    removed++;
  }
  for (const name of readdirSync(history)) {
    if (isMainEntryName(name) && statSync(join(history, name)).isFile() && !used.has(`/${name}`)) {
      rmSync(join(history, name));
      removed++;
    }
  }
  const bundles = join(history, 'asset-bundles');
  if (existsSync(bundles)) {
    for (const name of readdirSync(bundles)) {
      if (isBundleName(name) && !bundlesUsed.has(name)) {
        rmSync(join(bundles, name), { recursive: true, force: true });
        removed++;
      }
    }
  }
  console.log(`prune-web-archive: ${dropped.length} old releases dropped, ${kept.length} kept (${removed} entries removed)`);
}

try {
  await run();
} catch (error) {
  console.error(`prune-web-archive: ${error.message}`);
  process.exitCode = 1;
}
