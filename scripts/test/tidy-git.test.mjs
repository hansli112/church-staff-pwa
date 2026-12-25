import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, realpathSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { test } from 'node:test';

const script = join(dirname(fileURLToPath(import.meta.url)), '../tidy-git.sh');
// No user or system config, and no GIT_DIR inherited from a hook.
const env = {
  PATH: process.env.PATH,
  GIT_CONFIG_GLOBAL: '/dev/null',
  GIT_CONFIG_NOSYSTEM: '1',
  GIT_AUTHOR_NAME: 'a',
  GIT_AUTHOR_EMAIL: 'a@example.com',
  GIT_COMMITTER_NAME: 'a',
  GIT_COMMITTER_EMAIL: 'a@example.com',
};

function git(cwd, ...args) {
  const run = spawnSync('git', args, { cwd, env, encoding: 'utf8' });
  assert.equal(run.status, 0, `git ${args.join(' ')}: ${run.stderr}`);
  return run.stdout.trim();
}

function commit(cwd, file, text = file) {
  writeFileSync(join(cwd, file), `${text}\n`);
  git(cwd, 'add', file);
  git(cwd, 'commit', '-qm', file);
}

/**
 * A bare origin and a clone of it (`main`, the main checkout) whose main is
 * one commit behind origin's. The temp folder has a space in its name.
 */
function repo(t) {
  const dir = realpathSync(mkdtempSync(join(tmpdir(), 'martha tidy-')));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  const origin = join(dir, 'origin.git');
  const main = join(dir, 'main');
  const other = join(dir, 'other');
  git(dir, 'init', '-q', '--bare', '-b', 'main', origin);
  git(dir, 'clone', '-q', origin, other);
  git(other, 'switch', '-qc', 'main');
  commit(other, 'first');
  git(other, 'push', '-q', 'origin', 'main');
  git(dir, 'clone', '-q', origin, main);
  commit(other, 'second');
  git(other, 'push', '-q', 'origin', 'main');
  const head = (cwd = main, ref = 'HEAD') => git(cwd, 'rev-parse', ref);
  return {
    dir,
    main,
    other,
    head,
    newest: head(other),
    branches: () => git(main, 'for-each-ref', '--format=%(refname:short)', 'refs/heads').split('\n'),
    tidy(...args) {
      const cwd = args[0]?.startsWith('/') ? args.shift() : main;
      const run = spawnSync('bash', [script, ...args], { cwd, env, encoding: 'utf8' });
      assert.equal(run.status, 0, run.stdout + run.stderr);
      return run.stdout + run.stderr;
    },
  };
}

test('--apply fast-forwards the main checkout and deletes a merged worktree-agent branch', (t) => {
  const r = repo(t);
  git(r.main, 'branch', 'worktree-agent-aaa');
  r.tidy('--apply');
  assert.equal(r.head(), r.newest);
  assert.deepEqual(r.branches(), ['main']);
});

test('a worktree-agent branch with a commit of its own is kept', (t) => {
  const r = repo(t);
  git(r.main, 'switch', '-qc', 'worktree-agent-bbb');
  commit(r.main, 'unmerged');
  git(r.main, 'switch', '-q', 'main');
  r.tidy('--apply');
  assert.deepEqual(r.branches(), ['main', 'worktree-agent-bbb']);
});

test('a worktree-agent branch that a worktree has checked out is kept', (t) => {
  const r = repo(t);
  git(r.main, 'worktree', 'add', '-q', '-b', 'worktree-agent-ccc', join(r.dir, 'agent'));
  r.tidy('--apply');
  assert.deepEqual(r.branches(), ['main', 'worktree-agent-ccc']);
  assert.ok(existsSync(join(r.dir, 'agent')));
});

test('a worktree whose folder is gone is pruned, and its agent branch deleted', (t) => {
  const r = repo(t);
  git(r.main, 'worktree', 'add', '-q', '-b', 'worktree-agent-ddd', join(r.dir, 'gone'));
  rmSync(join(r.dir, 'gone'), { recursive: true });
  assert.match(r.tidy(), /worktree-agent-ddd/);
  assert.deepEqual(r.branches(), ['main', 'worktree-agent-ddd']);
  r.tidy('--apply');
  assert.deepEqual(r.branches(), ['main']);
  assert.doesNotMatch(git(r.main, 'worktree', 'list'), /gone/);
});

test('other merged branches are listed, not deleted', (t) => {
  const r = repo(t);
  git(r.main, 'branch', 'feature-done');
  assert.match(r.tidy('--apply'), /feature-done/);
  assert.deepEqual(r.branches(), ['feature-done', 'main']);
});

test('a main checkout with changes is not moved and keeps them', (t) => {
  const r = repo(t);
  const before = r.head();
  writeFileSync(join(r.main, 'first'), 'edited\n');
  const output = r.tidy('--apply');
  assert.equal(r.head(), before);
  assert.equal(readFileSync(join(r.main, 'first'), 'utf8'), 'edited\n');
  assert.equal(git(r.main, 'stash', 'list'), '');
  assert.match(output, /跳過/);
});

test('a main checkout on another branch is not moved', (t) => {
  const r = repo(t);
  git(r.main, 'switch', '-qc', 'topic');
  const before = r.head();
  r.tidy('--apply');
  assert.equal(r.head(), before);
  assert.equal(r.head(r.main, 'main'), before);
  assert.equal(git(r.main, 'branch', '--show-current'), 'topic');
});

test('a main that has diverged is not moved', (t) => {
  const r = repo(t);
  commit(r.main, 'local');
  const before = r.head();
  assert.match(r.tidy('--apply'), /跳過/);
  assert.equal(r.head(), before);
});

test('an untracked file in the way of the fast-forward is left as it is', (t) => {
  const r = repo(t);
  const before = r.head();
  writeFileSync(join(r.main, 'second'), 'mine\n');
  assert.match(r.tidy('--apply'), /跳過/);
  assert.equal(r.head(), before);
  assert.equal(readFileSync(join(r.main, 'second'), 'utf8'), 'mine\n');
});

test('an ignored file that origin now tracks is not overwritten', (t) => {
  const r = repo(t);
  const before = r.head();
  writeFileSync(join(r.main, '.git/info/exclude'), 'key.properties\n');
  writeFileSync(join(r.main, 'key.properties'), 'mine\n');
  commit(r.other, 'key.properties', 'theirs');
  git(r.other, 'push', '-q', 'origin', 'main');
  assert.match(r.tidy('--apply'), /跳過快轉/);
  assert.equal(readFileSync(join(r.main, 'key.properties'), 'utf8'), 'mine\n');
  assert.equal(r.head(), before);
});

for (const [name, remove] of [
  ['origin/main', (r) => git(join(r.dir, 'origin.git'), 'branch', '-m', 'main', 'trunk')],
  ['a local main', (r) => git(r.main, 'switch', '-qc', 'topic') + git(r.main, 'branch', '-qD', 'main')],
]) {
  test(`without ${name} it says so and stops`, (t) => {
    const r = repo(t);
    git(r.main, 'branch', 'worktree-agent-fff');
    remove(r);
    const run = spawnSync('bash', [script, '--apply'], { cwd: r.main, env, encoding: 'utf8' });
    assert.equal(run.status, 1, run.stdout + run.stderr);
    assert.match(run.stderr, /^找不到 .*main.*\n$/);
    assert.ok(r.branches().includes('worktree-agent-fff'));
  });
}

test('without --apply nothing changes, and it says what it would do', (t) => {
  const r = repo(t);
  const before = r.head();
  git(r.main, 'branch', 'worktree-agent-eee');
  git(r.main, 'worktree', 'add', '-q', '--detach', join(r.dir, 'gone'));
  rmSync(join(r.dir, 'gone'), { recursive: true });
  const output = r.tidy();
  assert.equal(r.head(), before);
  assert.deepEqual(r.branches(), ['main', 'worktree-agent-eee']);
  assert.match(git(r.main, 'worktree', 'list'), /gone/);
  assert.match(output, /worktree-agent-eee/);
  assert.match(output, /--apply/);
});

test('run from another worktree: lists untracked files and dirty counts, deletes none', (t) => {
  const r = repo(t);
  const wt = join(r.dir, 'work tree');
  git(r.main, 'worktree', 'add', '-q', '-b', 'topic', wt);
  writeFileSync(join(r.main, 'c3.sh'), 'x\n');
  mkdirSync(join(r.main, 'junk'));
  writeFileSync(join(r.main, 'junk/a'), 'x\n');
  mkdirSync(join(r.main, 'kept/deep'), { recursive: true });
  writeFileSync(join(r.main, 'kept/deep/c4.sh'), 'x\n');
  writeFileSync(join(r.main, '.git/info/exclude'), '*.secret\n');
  writeFileSync(join(r.main, 'kept/a.secret'), 'x\n');
  writeFileSync(join(wt, 'one'), 'x\n');
  writeFileSync(join(wt, 'two'), 'x\n');
  const output = r.tidy(wt, '--apply');
  assert.equal(r.head(), r.newest);
  assert.match(output, /c3\.sh/);
  assert.match(output, /junk\/a/);
  assert.match(output, /kept\/deep\/c4\.sh/);
  assert.doesNotMatch(output, /a\.secret/);
  assert.ok(output.includes(`2 個  ${wt}`), output);
  assert.ok(existsSync(join(r.main, 'c3.sh')) && existsSync(join(wt, 'two')));
});

test('an unknown argument is refused', (t) => {
  const r = repo(t);
  const run = spawnSync('bash', [script, '--aply'], { cwd: r.main, env, encoding: 'utf8' });
  assert.equal(run.status, 2);
});
