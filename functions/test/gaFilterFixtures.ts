/** What the site/app filter sent to GA4 is expected to keep and drop. */
export const SITE_URLS = [
  '/', '/?utm_source=facebook&utm_medium=social', '/index.html', '/features', '/features.html', '/privacy', '/terms/', '/delete-account',
  '/blog/', '/blog/getting-started/', '/en/blog/roles/', '/ja/blog/', '/features?lang=ja&from=app',
  '/zh-Hans/', '/en', '/en/', '/ja/features', '/ko/privacy', '/it/terms', '/de/delete-account', '/es/', '/pt-PT/index.html',
];
export const APP_URLS = [
  '/home', '/home?lang=en', '/c/abc123', '/c/abc123/join/XYZ', '/app.html', '/app', '/login', '/get-app', '/rosters',
  '/calendar', '/me', '/join/XYZ', '/create', '/account', '/admin', '/welcome', '/import', '/verify',
];

interface Expression {
  notExpression?: Expression;
  andGroup?: { expressions: Expression[] };
  filter?: { fieldName: string; stringFilter?: { matchType?: string; value: string } };
}
/** Reads a Data API FilterExpression as GA4 would, for the parts used here. */
export function keeps(e: Expression, row: Record<string, string>): boolean {
  if (e.notExpression) return !keeps(e.notExpression, row);
  if (e.andGroup) return e.andGroup.expressions.every((x) => keeps(x, row));
  const { fieldName, stringFilter } = e.filter!;
  const v = row[fieldName];
  if (!stringFilter.matchType || stringFilter.matchType === 'EXACT') return v === stringFilter.value;
  if (stringFilter.matchType === 'FULL_REGEXP') return new RegExp(`^(?:${stringFilter.value})$`).test(v);
  throw new Error(`matchType ${stringFilter.matchType}`);
}
/** GA4's pagePath of [url]: the path, without the query. */
export const pagePath = (url: string) => new URL(url, 'https://marthasit.com').pathname;
