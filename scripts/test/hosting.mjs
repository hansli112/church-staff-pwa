// What Firebase Hosting answers for a path, from firebase.json: for tests.
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '../..');
export const { hosting } = JSON.parse(readFileSync(join(root, 'firebase.json'), 'utf8'));

function matches(rule, path) {
  if (rule.regex) return new RegExp(rule.regex).test(path);
  const pattern = rule.source
    .replace(/[.+?^${}()|[\]\\]/g, '\\$&')
    .replaceAll('**', '\u0000').replaceAll('*', '[^/]*').replaceAll('\u0000', '.*');
  return new RegExp(`^${pattern}$`).test(rule.source.startsWith('/') ? path : path.slice(1));
}

/** The value of header [name] on [path]: the last rule that sets it wins. */
export function header(path, name, rules = hosting.headers) {
  let value;
  for (const rule of rules.filter((r) => matches(r, path))) {
    for (const h of rule.headers) if (h.key.toLowerCase() === name.toLowerCase()) value = h.value;
  }
  return value;
}

/** The rewrite [path] gets when no file has its name; undefined is a 404. */
export const rewrite = (path) => hosting.rewrites.find((r) => matches(r, path));

/** Where [path] is sent instead of being served. */
export function redirect(path) {
  const rule = hosting.redirects.find((r) => matches(r, path));
  if (!rule) return undefined;
  const groups = rule.regex ? new RegExp(rule.regex).exec(path) : [];
  return rule.destination.replace(/:(\d)/g, (_, i) => groups[i] ?? '');
}

/** A Content-Security-Policy as { directive: [sources] }. */
export const directives = (policy) =>
  Object.fromEntries(policy.split(';').map((d) => d.trim().split(/\s+/)).filter(([name]) => name).map(([name, ...sources]) => [name, sources]));
