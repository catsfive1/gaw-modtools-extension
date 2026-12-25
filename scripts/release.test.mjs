import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { copyFileSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('../', import.meta.url));
const proof = JSON.parse(readFileSync(join(root, 'release/current.json')));
function fixture(t) {
  const dir = mkdtempSync(join(tmpdir(), 'gaw-release-'));
  t.after(() => rmSync(dir, {recursive: true, force: true}));
  for (const name of [...Object.keys(proof.files), 'release/current.json', 'scripts/release.mjs']) {
    mkdirSync(dirname(join(dir, name)), {recursive: true});
    copyFileSync(join(root, name), join(dir, name));
  }
  return dir;
}
function execute(dir, exe, args, failure) {
  const r = spawnSync(exe, args, { cwd: dir, encoding: 'utf8', windowsHide: true, timeout: 30000 });
  if (failure) {
    assert.equal(r.status, 1, r.stdout + r.stderr);
    assert.match(r.stderr, failure);
  } else assert.equal(r.status, 0, r.stderr);
  return r.stdout.trim();
}
const check = (dir, args, failure) => execute(dir, process.execPath, ['scripts/release.mjs', ...args], failure);
const git = (dir, ...args) => execute(dir, 'git', args);

test('verify rejects drift, an unlisted file, a missing icon and a different extension key', t => {
  const dir = fixture(t);
  check(dir, ['verify']);
  check(dir, ['verify', '--dir', '.'], /inventory/);
  writeFileSync(join(dir, 'popup.css'), '\n', {flag: 'a'});
  check(dir, ['verify'], /SHA-256 mismatch for popup.css/);
  const manifest = JSON.parse(readFileSync(join(dir, 'manifest.json')));
  manifest.key = Buffer.from('wrong public key').toString('base64');
  writeFileSync(join(dir, 'manifest.json'), JSON.stringify(manifest));
  check(dir, ['verify'], /Wrong extension identity/);
  rmSync(join(dir, 'icons/icon16.png'));
  check(dir, ['verify'], /icon16.png/);
});

test('changing both the file and its hash still requires a version increase against base', t => {
  const dir = fixture(t);
  git(dir, 'init', '--quiet');
  git(dir, 'config', 'core.autocrlf', 'false');
  const commit = () => {
    git(dir, 'add', '.');
    git(dir, '-c', 'user.name=Fixture', '-c', 'user.email=test@example.invalid', 'commit', '-qm', 'fixture');
  };
  commit();
  const base = git(dir, 'rev-parse', 'HEAD');
  check(dir, ['record'], /higher manifest version/);
  writeFileSync(join(dir, 'popup.css'), '\n', {flag: 'a'});
  const manifest = JSON.parse(readFileSync(join(dir, 'manifest.json')));
  const original = readFileSync(join(dir, 'manifest.json'));
  const next = manifest.version.split('.').map(Number);
  next[next.length - 1]++;
  manifest.version = next.join('.');
  writeFileSync(join(dir, 'manifest.json'), JSON.stringify(manifest));
  check(dir, ['record']);
  const updated = JSON.parse(readFileSync(join(dir, 'release/current.json')));
  writeFileSync(join(dir, 'manifest.json'), original);
  writeFileSync(join(dir, 'release/current.json'), JSON.stringify({
    ...updated, version: proof.version, files: {...updated.files, 'manifest.json': proof.files['manifest.json']}
  }));
  commit();
  check(dir, ['verify', '--base', base], /higher manifest version/);
  writeFileSync(join(dir, 'manifest.json'), JSON.stringify(manifest));
  check(dir, ['record']);
  commit();
  check(dir, ['verify', '--base', base]);
});
