'use strict';
/* Static checks on docs/index.html. The kids repo has no DOM library (no
 * new dependencies), so the screens are exercised in the browser run
 * described in FEATURES.md; these checks cover what the HTML itself
 * promises. */
const test = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const path = require('node:path');

const DOCS = path.join(__dirname, '..', 'docs');
const HTML = fs.readFileSync(path.join(DOCS, 'index.html'), 'utf8');

test('the security headers match the adult app', () => {
  const csp = /<meta http-equiv="Content-Security-Policy" content="([^"]+)">/.exec(HTML)[1];
  assert.strictEqual(csp, "default-src 'self'; script-src 'self'; style-src 'self'; img-src 'self'; connect-src 'none'; frame-src 'none'; object-src 'none'; base-uri 'none'; form-action 'none'");
  assert.match(HTML, /<meta name="referrer" content="strict-origin-when-cross-origin">/);
});

test('scripts load in order from this site only, with no inline script', () => {
  const scripts = Array.from(HTML.matchAll(/<script([^>]*)>([\s\S]*?)<\/script>/g));
  assert.deepStrictEqual(scripts.map(m => (/src="([^"]+)"/.exec(m[1]) || [])[1]),
    ['session-engine.js', 'session-screens.js', 'program.js', 'app.js']);
  scripts.forEach(m => assert.strictEqual(m[2].trim(), ''));
  scripts.forEach(m => assert.ok(fs.existsSync(path.join(DOCS, /src="([^"]+)"/.exec(m[1])[1]))));
});

test('the checklist and the old video library are gone', () => {
  assert.ok(!fs.existsSync(path.join(DOCS, 'video-library.js')));
  assert.doesNotMatch(HTML, /checklist|video-library|exercise-list/i);
  const js = ['app.js', 'program.js'].map(f => fs.readFileSync(path.join(DOCS, f), 'utf8')).join('\n');
  assert.doesNotMatch(js, /checks\[|toggleCheck|renderChecklist|VIDEO_LIBRARY/);
});

test('the page has the hosts the session screens and the level picker need', () => {
  ['session-root', 'app-notice', 'level-btn-1', 'level-btn-2', 'level-btn-3', 'level-label', 'theme-grid', 'theme-intro', 'skin-grid', 'btn-advance', 'week-grid', 'disclaimer-footer']
    .forEach(id => assert.match(HTML, new RegExp('data-testid="' + id + '"'), id));
  assert.match(HTML, /<body data-session="idle">/);
});

test('every skin has every move drawn, and nothing else is left in moves/', () => {
  const KP = require(path.join(DOCS, 'program.js'));
  const App = require(path.join(DOCS, 'app.js'));
  const expected = App.SKINS.flatMap(s => KP.MOVES.map(m => App.demoSrc(s.id, m.id))).sort();
  const found = fs.readdirSync(path.join(DOCS, 'moves'), { recursive: true })
    .filter(f => f.endsWith('.gif') || f.startsWith('.')).map(f => 'moves/' + f.split(path.sep).join('/')).sort();
  assert.deepStrictEqual(found, expected);
});

test('an unknown skin falls back to the boy', () => {
  const App = require(path.join(DOCS, 'app.js'));
  assert.strictEqual(App.demoSrc('../x', 'short-plank'), 'moves/short-plank.gif');
  assert.strictEqual(App.demoSrc('puppy', 'short-plank'), 'moves/puppy/short-plank.gif');
});
