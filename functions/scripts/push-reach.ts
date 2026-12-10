// How many of the people who opened the app lately can get a push: counts
// of users by notification permission (users/{uid}.pushStatus.permission,
// written by the app since 2026-12) and whether they have a token saved
// (users/{uid}.fcm not empty). Only reads. Prints counts, never names, IDs
// or tokens.
//
//   npx tsx scripts/push-reach.ts --project marthasit-dev [--days 7]
//
// "Active" is users whose seenOn (the last day the app was open, UTC+8) is
// within --days (default 7). No pushStatus yet is `unknown`: the person has
// not opened a version that writes it. Credentials: Application Default
// Credentials, as the other scripts; the prod project needs --really.
import { pathToFileURL } from 'node:url';

import { initializeApp } from 'firebase-admin/app';
import { getFirestore, type Firestore } from 'firebase-admin/firestore';

import { PROD_PROJECT, dateKeyUtc8 } from '../src/common.js';

export type PushReach = Record<string, { withToken: number; noToken: number }>;

/** Active users (seenOn on or after [since], a UTC+8 date key) by permission × has a token. */
export async function countPushReach(db: Firestore, since: string): Promise<PushReach> {
  const users = await db.collection('users').where('seenOn', '>=', since).select('fcm', 'pushStatus').get();
  const reach: PushReach = {};
  for (const u of users.docs) {
    const permission = (u.get('pushStatus.permission') as string | undefined) ?? 'unknown';
    const hasToken = Object.keys((u.get('fcm') as Record<string, string> | undefined) ?? {}).length > 0;
    const row = (reach[permission] ??= { withToken: 0, noToken: 0 });
    if (hasToken) row.withToken++;
    else row.noToken++;
  }
  return reach;
}

async function main(argv: string[]) {
  const flag = (name: string) => {
    const i = argv.indexOf(`--${name}`);
    return i >= 0 ? argv[i + 1] : undefined;
  };
  const emulated = !!process.env.FIRESTORE_EMULATOR_HOST;
  const project = flag('project') ?? (emulated ? 'demo-martha' : undefined);
  if (!project) throw new Error('Need --project (or the emulators)');
  if (project === PROD_PROJECT && !argv.includes('--really')) throw new Error(`Refusing to read ${project} without --really`);
  const days = Number(flag('days') ?? 7);
  if (!Number.isInteger(days) || days < 1) throw new Error('--days must be a whole number of 1 or more');
  const since = dateKeyUtc8(new Date(Date.now() - (days - 1) * 86400e3));
  const reach = await countPushReach(getFirestore(initializeApp({ projectId: project })), since);
  console.log(JSON.stringify({ since, reach }, null, 2));
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) await main(process.argv.slice(2));
