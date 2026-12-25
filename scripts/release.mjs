// GAW release checks. No package installation or browser required.
import { createHash } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { lstatSync, readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { parseArgs } from 'node:util';

const root = fileURLToPath(new URL('../', import.meta.url));
const repository = 'https://github.com/catsfive1/gaw-modtools-extension.git';
const id = 'bibeneljldgefmgggajdjlalienkoghj';
const inventory = [
  'background.js', 'manifest.json', 'modtools-aux.js', 'modtools.js',
  'popup.css', 'popup.html', 'popup.js', 'README.md',
  'icons/icon128.png', 'icons/icon16.png', 'icons/icon48.png'
];
const receipt = 'release/current.json';
const hash = data => createHash('sha256').update(data).digest('hex');
const run = (exe, args) => execFileSync(exe, args, {
  cwd: root, windowsHide: true, timeout: 30000, maxBuffer: 16 * 1024 * 1024,
  env: { ...process.env, GIT_TERMINAL_PROMPT: '0', GCM_INTERACTIVE: 'never' }
});
const git = (...args) => run('git', args).toString().trim();
const check = (condition, message) => { if (!condition) throw new Error(message); };

function versionParts(version) {
  const parts = String(version).split('.');
  check(typeof version === 'string' && parts.length <= 4 && parts.every(
    n => /^(0|[1-9]\d{0,4})$/.test(n) && Number(n) <= 65535
  ) && parts.some(n => n !== '0'), 'Invalid extension version');
  return parts.map(Number).concat([0, 0, 0]);
}

function requireIncrease(previous, next) {
  const before = versionParts(previous);
  const after = versionParts(next);
  const i = before.findIndex((n, index) => index < 4 && n !== after[index]);
  check(i >= 0 && after[i] > before[i], 'Changed release files require a higher manifest version than ' + previous);
}

function inspect(dir, exact) {
  check(lstatSync(dir).isDirectory(), 'Expected a regular release directory');
  check(lstatSync(join(dir, 'icons')).isDirectory(), 'Expected a regular icons directory');
  if (exact) {
    const entries = readdirSync(dir, { recursive: true, withFileTypes: true });
    check(entries.length === inventory.length + 1, 'Unexpected release inventory');
  }
  const files = {};
  for (const name of inventory) {
    const path = join(dir, name);
    check(lstatSync(path).isFile(), 'Expected a regular file at ' + name);
    files[name] = hash(readFileSync(path));
  }
  const manifest = JSON.parse(readFileSync(join(dir, 'manifest.json'), 'utf8'));
  const extensionId = hash(Buffer.from(manifest.key, 'base64')).slice(0, 32)
    .replace(/./g, c => String.fromCharCode(97 + parseInt(c, 16)));
  check(manifest.name === 'GAW ModTools' && extensionId === id, 'Wrong extension identity');
  versionParts(manifest.version);
  const referenced = [
    manifest.background.service_worker, manifest.action.default_popup,
    ...Object.values(manifest.action.default_icon), ...Object.values(manifest.icons),
    ...manifest.content_scripts.flatMap(entry => [...entry.js, ...(entry.css || [])])
  ];
  for (const name of referenced) check(inventory.includes(name), 'Unpackaged manifest reference ' + name);
  for (const name of inventory.filter(n => n.endsWith('.js'))) run(process.execPath, ['--check', join(dir, name)]);
  return { version: manifest.version, extensionId, files };
}

function verify(dir, expected, exact = false) {
  const actual = inspect(dir, exact);
  check(actual.version === expected.version && expected.extensionId === id, 'Release version or ID mismatch');
  check(Object.keys(expected.files).length === inventory.length, 'Wrong receipt inventory');
  for (const name of inventory) check(actual.files[name] === expected.files[name], 'SHA-256 mismatch for ' + name);
}

function published() {
  const head = git('rev-parse', 'HEAD');
  const remote = git('ls-remote', '--exit-code', repository, 'refs/heads/master').split(/\s/)[0];
  check(head === remote, 'Release blocked. Use a clean checkout of GitHub master after merging the PR.');
  check(!git('status', '--porcelain', '--untracked-files=no'), 'Release blocked. Checkout has local changes.');
  // Compare Git blobs too. An index marked assume-unchanged must not hide a local edit.
  for (const name of [receipt, ...inventory]) {
    check(readFileSync(join(root, name)).equals(run('git', ['show', 'HEAD:' + name])), 'Uncommitted bytes in ' + name);
  }
  console.log('GitHub master verified at ' + head);
}

function main() {
  const { positionals, values } = parseArgs({ allowPositionals: true, options: {
    base: { type: 'string' }, published: { type: 'boolean' }, dir: { type: 'string' }
  }});
  const path = join(root, receipt);
  const expected = JSON.parse(readFileSync(path, 'utf8'));
  if (positionals.length === 2 && positionals[0] === 'installed' && !Object.keys(values).length) {
    const dir = resolve(positionals[1]);
    const current = inspect(dir, true);
    if (current.version !== expected.version) requireIncrease(current.version, expected.version);
    const commits = git('log', '--first-parent', '--format=%H', 'HEAD', '--', receipt);
    for (const sha of commits.split('\n').filter(Boolean)) {
      const release = JSON.parse(git('show', sha + ':' + receipt));
      if (release.version !== current.version) continue;
      verify(dir, release, true);
      console.log('Installed files match version ' + current.version + ' at ' + sha);
      return;
    }
    throw new Error('No release record for this install. Check history in a full clone.');
  }
  if (positionals.length === 1 && positionals[0] === 'record' && !Object.keys(values).length) {
    const next = inspect(root, false);
    requireIncrease(expected.version, next.version);
    writeFileSync(path, JSON.stringify(next, null, 2) + '\n');
    console.log('Recorded ' + next.version + '. Review and commit the receipt with the release files.');
    return;
  }
  check(positionals.length === 1 && positionals[0] === 'verify',
    'Use record or verify [--base SHA] [--published] [--dir unpacked-folder]');
  verify(root, expected);
  if (values.base !== undefined) {
    check(/^[0-9a-f]{40}$/.test(values.base), 'Invalid base commit');
    if (git('diff', '--name-only', values.base, 'HEAD', '--', ...inventory, receipt)) {
      const previous = JSON.parse(git('show', values.base + ':manifest.json'));
      requireIncrease(previous.version, expected.version);
    }
  }
  if (values.dir !== undefined) verify(resolve(values.dir), expected, true);
  if (values.published) published();
  console.log('GAW ModTools ' + expected.version + ' verified (' + inventory.length + ' files, ' + id + ')');
}

try { main(); }
catch (error) { console.error(error.message); process.exitCode = 1; }
