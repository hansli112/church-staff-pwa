// The format of the web archive (.firebase/web-assets/<project>), known only
// here. release-web.mjs writes it, prune-web-archive.mjs and
// restore-web-archive.mjs read it back; none of them spells a release id,
// a path or a schema check of its own.
//
// <archive>/<project>/
//   releases/<id>/release.json            the pointer (also /release.json)
//   releases/<id>/release-manifest.json   every file of the release, written
//                                         last: a folder with one is complete
//   releases/<id>/...                     the release's own files
//   main.dart*.{js,wasm,mjs}              main entries and deferred chunks
//   asset-bundles/<10 hex>/assets/...     the asset bundle a release binds
import { createHash } from 'node:crypto';
import { existsSync, readFileSync, readdirSync, statSync } from 'node:fs';
import { join } from 'node:path';

export const sha256 = (bytes) => createHash('sha256').update(bytes).digest('hex');

/** Whether [name] is a Firebase project id, as the scripts take it. */
export const isProject = (name) => /^[a-z][a-z0-9-]{0,62}$/.test(name ?? '');

/** Whether [id] is a release id: 20 hex characters of its identity hash. */
export const isReleaseId = (id) => /^[0-9a-f]{20}$/.test(id ?? '');

/** Where release [id] lives, as site URLs (leading slash) and as a path prefix (no leading slash). */
export function releasePaths(id) {
  const prefix = `releases/${id}/`;
  return {
    prefix,
    metadata: `/${prefix}release.json`,
    manifest: `/${prefix}release-manifest.json`,
    shell: `/${prefix}app.html`,
    bootstrap: `/${prefix}flutter_bootstrap.js`,
  };
}

/** The pointer a release folder keeps (and `/release.json` serves) for release [id] whose manifest is [manifestBytes]. */
export function releasePointer({ project, id, manifestBytes }) {
  const paths = releasePaths(id);
  return { schema: 1, project, id, metadata: paths.metadata, manifest: paths.manifest, manifestSha256: sha256(manifestBytes) };
}

/**
 * The pointer in [bytes], of project [project]'s release. Throws, saying
 * [where] it was read from, when it is no pointer or another project's.
 */
export function parsePointer(bytes, project, where) {
  const p = JSON.parse(bytes);
  const paths = releasePaths(p?.id);
  if (p?.schema !== 1 || !isReleaseId(p.id) || p.manifest !== paths.manifest || p.metadata !== paths.metadata) {
    throw new Error(`${where} is not a release pointer`);
  }
  if (p.project !== project) throw new Error(`${where.replace(/\/release\.json$/, '')} serves project ${p.project}'s release, not ${project}'s`);
  return p;
}

/** The manifest in [bytes] that [pointer] names. Throws when it is not that release's. */
export function parseManifest(bytes, pointer) {
  if (sha256(bytes) !== pointer.manifestSha256) throw new Error(`${pointer.manifest} does not match release.json`);
  const manifest = JSON.parse(bytes);
  if (manifest.id !== pointer.id || !Array.isArray(manifest.files)) throw new Error(`${pointer.manifest} is not release ${pointer.id}'s manifest`);
  return manifest;
}

/** Whether a manifest of release [id] may name [url]: a main entry or chunk, an asset bundle's file, or the release's own. */
export const isReleaseFileUrl = (url, id) => /^\/main\.dart(?:\.js_\d+\.part)?\.[0-9a-f]{10}\.(?:js|wasm|mjs)$/.test(url) ||
  /^\/asset-bundles\/[0-9a-f]{10}\/assets\/(?:[A-Za-z0-9_.-]+\/)*[A-Za-z0-9_.-]+$/.test(url) ||
  (url.startsWith(`/releases/${id}/`) && /^[A-Za-z0-9_.\/-]+$/.test(url) && !url.includes('/../'));

/** Whether [name], a file beside `releases/`, is a main entry or deferred chunk. */
export const isMainEntryName = (name) => /^main\.dart\./.test(name);

/** The asset bundle (10 hex) site URL [url] is in; undefined for none. */
export const bundleOf = (url) => /^\/asset-bundles\/([0-9a-f]{10})\//.exec(url)?.[1];

/** Whether [name], a folder of `asset-bundles/`, is a bundle's. */
export const isBundleName = (name) => /^[0-9a-f]{10}$/.test(name);

/** The folder of `releases/` under [history], a project's archive. */
export const releasesDir = (history) => join(history, 'releases');

/** Whether release [id] is archived whole in [history]: its manifest is there. */
export const isArchived = (history, id) => existsSync(join(releasesDir(history), id, 'release-manifest.json'));

/**
 * The ids of the release folders in [history], each checked to be one.
 * Throws on anything else in `releases/`.
 */
export function archivedIds(history) {
  return readdirSync(releasesDir(history), { withFileTypes: true }).map((entry) => {
    if (!entry.isDirectory() || !isReleaseId(entry.name)) throw new Error(`unsupported archived release: ${entry.name}`);
    return entry.name;
  });
}

/**
 * Every release archived in [history], newest packaged first, with the URLs
 * its manifest names. Throws on a folder that is no release or a manifest
 * that cannot be read.
 */
export function archivedReleases(history) {
  return archivedIds(history).map((id) => {
    const path = join(releasesDir(history), id, 'release-manifest.json');
    let manifest;
    try {
      manifest = JSON.parse(readFileSync(path, 'utf8'));
      if (!Array.isArray(manifest.files) || manifest.files.some((f) => typeof f?.url !== 'string')) throw new Error();
    } catch {
      throw new Error(`unreadable release manifest: ${id}`);
    }
    return { id, packaged: statSync(path).mtimeMs, urls: manifest.files.map((f) => f.url) };
  }).sort((a, b) => b.packaged - a.packaged);
}
