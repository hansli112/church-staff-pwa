import assert from 'node:assert/strict';
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';

import {
  archivedIds,
  archivedReleases,
  bundleOf,
  isArchived,
  isBundleName,
  isMainEntryName,
  isProject,
  isReleaseFileUrl,
  isReleaseId,
  parseManifest,
  parsePointer,
  releasePaths,
  releasePointer,
  sha256,
} from '../web-archive.mjs';

const id = 'a'.repeat(20);

test('ids and project names', () => {
  assert.ok(isReleaseId(id));
  for (const bad of ['', 'A'.repeat(20), 'a'.repeat(19), 'a'.repeat(21), undefined]) assert.ok(!isReleaseId(bad));
  assert.ok(isProject('demo-martha'));
  for (const bad of ['', '1abc', 'Abc', 'a'.repeat(64), undefined]) assert.ok(!isProject(bad));
});

test('a release names its own paths', () => {
  assert.deepEqual(releasePaths(id), {
    prefix: `releases/${id}/`,
    metadata: `/releases/${id}/release.json`,
    manifest: `/releases/${id}/release-manifest.json`,
    shell: `/releases/${id}/app.html`,
    bootstrap: `/releases/${id}/flutter_bootstrap.js`,
  });
});

test('a pointer written is a pointer read, and its manifest must match', () => {
  const manifestBytes = Buffer.from(JSON.stringify({ id, files: [] }));
  const pointer = releasePointer({ project: 'demo-martha', id, manifestBytes });
  const bytes = Buffer.from(JSON.stringify(pointer));
  assert.deepEqual(parsePointer(bytes, 'demo-martha', 'site/release.json'), pointer);
  assert.deepEqual(parseManifest(manifestBytes, pointer), { id, files: [] });
  assert.throws(() => parseManifest(Buffer.from('{"id":"x","files":[]}'), pointer), /does not match release\.json/);
  const other = Buffer.from(JSON.stringify({ id: 'b'.repeat(20), files: [] }));
  assert.throws(() => parseManifest(other, { ...pointer, manifestSha256: sha256(other) }), /is not release/);
});

test("a pointer is refused when it is not one or is another project's", () => {
  const pointer = releasePointer({ project: 'demo-martha', id, manifestBytes: Buffer.from('{}') });
  assert.throws(() => parsePointer(Buffer.from(JSON.stringify(pointer)), 'other-project', 'https://x/release.json'), /serves project demo-martha's release, not other-project's/);
  for (const bad of [{ ...pointer, schema: 2 }, { ...pointer, id: 'zz' }, { ...pointer, manifest: '/releases/x/release-manifest.json' }, { ...pointer, metadata: '/x' }, {}]) {
    assert.throws(() => parsePointer(Buffer.from(JSON.stringify(bad)), 'demo-martha', 'https://x/release.json'), /is not a release pointer/);
  }
});

test('a manifest may name only what a release owns', () => {
  for (const url of ['/main.dart.0123456789.js', '/main.dart.js_3.part.0123456789.js', '/main.dart.0123456789.wasm', '/asset-bundles/0123456789/assets/fonts/a.ttf', `/releases/${id}/app.html`]) {
    assert.ok(isReleaseFileUrl(url, id), url);
  }
  for (const url of ['/main.dart.js', '/other.js', '/releases/bbbbbbbbbbbbbbbbbbbb/app.html', `/releases/${id}/../x`, '/asset-bundles/0123456789/x.js']) {
    assert.ok(!isReleaseFileUrl(url, id), url);
  }
});

test('names beside releases/', () => {
  assert.ok(isMainEntryName('main.dart.0123456789.js') && !isMainEntryName('fonts'));
  assert.equal(bundleOf('/asset-bundles/0123456789/assets/a'), '0123456789');
  assert.equal(bundleOf('/main.dart.js'), undefined);
  assert.ok(isBundleName('0123456789') && !isBundleName('012345678'));
});

test('an archive lists its releases, and refuses what is not one', (t) => {
  const history = mkdtempSync(join(tmpdir(), 'martha-archive-'));
  t.after(() => rmSync(history, { recursive: true, force: true }));
  mkdirSync(join(history, 'releases', id), { recursive: true });
  assert.ok(!isArchived(history, id));
  writeFileSync(join(history, 'releases', id, 'release-manifest.json'), JSON.stringify({ files: [{ url: '/a' }, { url: '/b' }] }));
  assert.ok(isArchived(history, id));
  assert.deepEqual(archivedIds(history), [id]);
  assert.deepEqual(archivedReleases(history).map((r) => [r.id, r.urls]), [[id, ['/a', '/b']]]);

  writeFileSync(join(history, 'releases', id, 'release-manifest.json'), '{"files":[{}]}');
  assert.throws(() => archivedReleases(history), new RegExp(`unreadable release manifest: ${id}`));
  mkdirSync(join(history, 'releases', 'notes'));
  assert.throws(() => archivedIds(history), /unsupported archived release: notes/);
});
