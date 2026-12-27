import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { test } from 'node:test';

const root = join(dirname(fileURLToPath(import.meta.url)), '../..');
const read = (path) => readFileSync(join(root, path), 'utf8');
const css = /<style>([\s\S]*?)<\/style>/.exec(read('app/web/index.html'))[1].replace(/\/\*[\s\S]*?\*\//g, '');
const tokens = read('app/lib/core/design/tokens.dart');

/** The app's page colour in one appearance (AppColors.light or .dark). */
const appColor = (appearance) =>
  `#${new RegExp(`static const ${appearance} = AppColors\\(\\s*background: Color\\(0xFF(\\w{6})\\)`).exec(tokens)[1]}`;

/** The background of html and of body in a stylesheet. */
const pageBackground = (sheet) => /(?:^|[{}])\s*html,\s*body\s*\{\s*background:\s*(#\w+);\s*\}/.exec(sheet)?.[1];

// Turned sideways, Safari leaves the page's own background beside the app, at
// the notch and across from it (#294); its toolbar takes the body's.
test('the page around the app is the app\'s own colour, light and dark', () => {
  const dark = /@media \(prefers-color-scheme: dark\) \{([\s\S]*?\})\s*\}/g;
  assert.equal(pageBackground(css.replace(dark, '')), appColor('light'));
  assert.equal(pageBackground([...css.matchAll(dark)].map((m) => m[1]).join('\n')), appColor('dark'));
});
