/** What the site/app filter sent to GA4 is expected to keep and drop. */
import { existsSync, readdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const landing = fileURLToPath(new URL('../../landing/', import.meta.url));
/** The folders of landing/ with a page of their own: '' (繁中) and each language. */
export const SITE_LANGUAGES = ['', ...readdirSync(landing).filter((d) => existsSync(`${landing}${d}/index.html`))];
/** Every address of the website that loads GA4, from what is in landing/ (/support does not). */
export const SITE_URLS = [
  ...SITE_LANGUAGES.flatMap((language) => {
    const dir = `${landing}${language}`;
    const prefix = language ? `/${language}` : '';
    const pages = readdirSync(dir)
      .filter((f) => f.endsWith('.html') && f !== 'support.html')
      .flatMap((f) => (f === 'index.html' ? [`${prefix}/`, `${prefix}/index.html`] : [`${prefix}/${f.slice(0, -5)}`, `${prefix}/${f}`]));
    const posts = existsSync(`${dir}/blog`) ? readdirSync(`${dir}/blog`).filter((f) => f.endsWith('.md')) : [];
    return [...pages, ...(posts.length ? [`${prefix}/blog/`, ...posts.map((f) => `${prefix}/blog/${f.slice(0, -3)}/`)] : [])];
  }),
  // As people also arrive: with a query, a slash more or less.
  '/?utm_source=facebook&utm_medium=social', '/features?lang=ja&from=app', '/terms/', '/en',
];
export const APP_URLS = [
  '/home', '/home?lang=en', '/c/abc123', '/c/abc123/join/XYZ', '/app.html', '/app', '/login', '/get-app', '/rosters',
  '/calendar', '/me', '/join/XYZ', '/create', '/account', '/admin', '/welcome', '/import', '/verify',
];

interface Expression {
  notExpression?: Expression;
  andGroup?: { expressions: Expression[] };
  filter?: { fieldName: string; stringFilter?: { matchType?: string; value: string }; inListFilter?: { values: string[] } };
}
/** Reads a Data API FilterExpression as GA4 would, for the parts used here. */
export function keeps(e: Expression, row: Record<string, string>): boolean {
  if (e.notExpression) return !keeps(e.notExpression, row);
  if (e.andGroup) return e.andGroup.expressions.every((x) => keeps(x, row));
  const { fieldName, stringFilter, inListFilter } = e.filter!;
  const v = row[fieldName];
  if (inListFilter) return inListFilter.values.includes(v);
  if (!stringFilter) throw new Error(`no filter on ${fieldName}`);
  if (!stringFilter.matchType || stringFilter.matchType === 'EXACT') return v === stringFilter.value;
  if (stringFilter.matchType === 'FULL_REGEXP') return new RegExp(`^(?:${stringFilter.value})$`).test(v);
  throw new Error(`matchType ${stringFilter.matchType}`);
}
/** GA4's pagePath of [url]: the path, without the query. */
export const pagePath = (url: string) => new URL(url, 'https://marthasit.com').pathname;
