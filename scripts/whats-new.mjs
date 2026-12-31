#!/usr/bin/env node
// Every release says what is new (the app's 新功能,
// app/lib/domain/whats_new_list.dart). The site keeps the IDs it was
// deployed with at /whats-new.json, and scripts/deploy.sh prod stops when
// this release adds none to them, unless WHATS_NEW=none says it has nothing
// to write (docs/firebase-setup.md〈新功能〉).
//
//   node scripts/whats-new.mjs check <site origin> [list]
//   node scripts/whats-new.mjs publish [list] <web build>
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const shipped = join(dirname(fileURLToPath(import.meta.url)), '../app/lib/domain/whats_new_list.dart');

const idsIn = (list) => {
  const source = readFileSync(list, 'utf8');
  const ids = [...source.matchAll(/^\s*id: '([a-z0-9-]+)',$/gm)].map((m) => m[1]);
  if (!ids.length) throw new Error(`No "id: '…'," lines in ${list}`);
  // The privacy policy's item is listed only from the day it is announced, as
  // the app has it: deployed ahead, it counts as new on the deploy that day.
  const privacy = source.match(/^const privacyId = '([a-z0-9-]+)';$/m);
  const change = source.match(/^final [^;]*?\bprivacyChange\s*=\s*\(\s*announced:\s*Day\((\d+),\s*(\d+),\s*(\d+)\)/m);
  if (privacy && change) {
    const [, y, m, d] = change;
    const announced = `${y}-${m.padStart(2, '0')}-${d.padStart(2, '0')}`;
    if (announced <= new Date().toLocaleDateString('en-CA', { timeZone: 'Asia/Taipei' })) ids.push(privacy[1]);
  }
  return ids;
};

/** The IDs [origin] was deployed with; none before the first one. */
async function published(origin) {
  const response = await fetch(`${origin}/whats-new.json`, { cache: 'no-store', signal: AbortSignal.timeout(20000) });
  if (response.status === 404) return [];
  if (!response.ok) throw new Error(`HTTP ${response.status}`);
  const { ids } = await response.json();
  if (!Array.isArray(ids)) throw new Error('no ids in it');
  return ids;
}

const skip = 'Nothing to write this release? Run again with WHATS_NEW=none in front.';

async function check(origin, list = shipped) {
  if (process.env.WHATS_NEW === 'none') return console.log('新功能: nothing to write this release (WHATS_NEW=none)');
  let live;
  try {
    live = await published(origin);
  } catch (error) {
    throw new Error(`Cannot read ${origin}/whats-new.json (${error.cause?.message ?? error.message}), so whether 新功能 got a new item is unknown.\n${skip}`);
  }
  const added = idsIn(list).filter((id) => !live.includes(id));
  if (!added.length) {
    throw new Error(`新功能 has nothing ${origin} does not list already.
Add an item at the top of app/lib/domain/whats_new_list.dart and commit it (docs/firebase-setup.md〈新功能〉says what is worth one).
${skip}`);
  }
  console.log(`新功能: new in this release: ${added.join(', ')}`);
}

const [command, ...args] = process.argv.slice(2);
try {
  if (command === 'check' && args.length) await check(...args);
  else if (command === 'publish' && args.length) {
    const [web, list] = args.reverse();
    writeFileSync(join(web, 'whats-new.json'), JSON.stringify({ ids: idsIn(list ?? shipped) }));
  } else throw new Error('Usage: whats-new.mjs check <site origin> [list] | publish [list] <web build>');
} catch (error) {
  console.error(error.message);
  process.exit(1);
}
