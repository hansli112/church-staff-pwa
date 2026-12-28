// docs/insights/scripts/ga.sh run as it is, with gcloud and curl stood in
// for: what it would ask GA4.
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { chmodSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { after, test } from 'node:test';
import { fileURLToPath } from 'node:url';

import { APP_URLS, keeps, pagePath, SITE_URLS } from './gaFilterFixtures.js';

const script = fileURLToPath(new URL('../../docs/insights/scripts/ga.sh', import.meta.url));
const dir = mkdtempSync(join(tmpdir(), 'ga-sh-'));
after(() => rmSync(dir, { recursive: true, force: true }));

test('ga.sh leaves website visitors out of church events and screens', () => {
  const stub = (name: string, body: string) => {
    writeFileSync(join(dir, name), `#!/usr/bin/env bash\n${body}\n`);
    chmodSync(join(dir, name), 0o755);
  };
  stub('gcloud', 'echo token');
  stub('curl', `while [ $# -gt 0 ]; do
  case "$1" in -d) body="$2"; shift ;; -o) out="$2"; shift ;; esac
  shift
done
printf '%s' "$body" > "$out.query"
echo '{"rowCount":0}' > "$out"`);
  execFileSync('bash', [script], {
    env: {
      ...process.env, PATH: `${dir}:${process.env.PATH}`, RAW_DIR: dir, GA_PROPERTY: '42', GA_IMPERSONATE: 'reader@example.com',
      GA_START: '2026-11-07', END: '2026-12-27', MARTHA_GCLOUD_CONFIG: 'test',
    },
  });
  const query = (name: string) => JSON.parse(readFileSync(join(dir, `${name}.json.query`), 'utf8'));

  for (const name of ['ga_events', 'ga_screens']) {
    const filter = query(name).dimensionFilter;
    assert.ok(filter, `${name} has a filter`);
    for (const url of SITE_URLS) assert.equal(keeps(filter, { platform: 'web', pagePath: pagePath(url) }), false, `${name}: ${url}`);
    for (const url of APP_URLS) assert.equal(keeps(filter, { platform: 'web', pagePath: pagePath(url) }), true, `${name}: ${url}`);
    assert.equal(keeps(filter, { platform: 'web', pagePath: '' }), true, `${name}: a web event without an address`);
    assert.equal(keeps(filter, { platform: 'iOS', pagePath: '/' }), true, name);
  }
  // Events only the app sends: asked for by name as before.
  assert.deepEqual(query('ga_platform').dimensionFilter, { filter: { fieldName: 'eventName', stringFilter: { value: 'roster_edit' } } });
  assert.equal(query('ga_push').dimensionFilter, undefined);
});
