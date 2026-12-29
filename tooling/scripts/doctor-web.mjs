// Read only published version declarations. The project never supplies executable code.
import {
  accessSync, closeSync, constants, fstatSync, lstatSync, openSync, readSync, realpathSync,
} from 'node:fs';
import { dirname, isAbsolute, join, resolve } from 'node:path';
import { TextDecoder } from 'node:util';

const version = /^(?:0|[1-9]\d{0,7})(?:\.(?:0|[1-9]\d{0,7})){0,2}$/;
const exact = text => typeof text === 'string' && version.test(text) && text.split('.').length === 3;

function exists(file) {
  const info = lstatSync(file, { throwIfNoEntry: false });
  if (!info) return false;
  if (!info.isFile()) throw new Error();
  return true;
}

function read(file, limit = 1024 * 1024) {
  if (!exists(file)) return;
  const fd = openSync(file, constants.O_RDONLY | constants.O_NOFOLLOW | constants.O_NONBLOCK);
  try {
    const info = fstatSync(fd);
    if (!info.isFile() || info.size > limit) throw new Error();
    const bytes = Buffer.alloc(info.size + 1);
    if (readSync(fd, bytes, 0, bytes.length, null) !== info.size) throw new Error();
    return new TextDecoder('utf-8', { fatal: true }).decode(bytes.subarray(0, info.size));
  } finally {
    closeSync(fd);
  }
}

// Only recognize the first executable on PATH when its installed package identifies
// the same bin. A Corepack/mise shim or custom wrapper is not proof of a version.
function managerVersion(name) {
  for (const dir of process.env.PATH.split(':')) {
    const bin = join(dir, name);
    try { accessSync(bin, constants.X_OK); } catch { continue; }
    if (!isAbsolute(dir)) return 'unknown';
    try {
      const target = realpathSync(bin);
      const root = dirname(dirname(target));
      const metadata = JSON.parse(read(join(root, 'package.json')));
      const declared = metadata.bin?.[name];
      if (metadata.name !== name || !exact(metadata.version) ||
          typeof declared !== 'string' || resolve(root, declared) !== target) return 'unknown';
      return metadata.version;
    } catch { return 'unknown'; }
  }
  return 'missing';
}

const actual = {
  node: exact(process.versions.node) ? process.versions.node : 'unknown',
  npm: managerVersion('npm'),
  pnpm: managerVersion('pnpm'),
};

// Compare only the stable forms used by these workspaces. Never turn an
// unsupported expression (including part of an OR) into a positive result.
function clause(value) {
  const spec = value.trim();
  const operator = spec.startsWith('>=') ? '>=' : spec.startsWith('^') ? '^' : '';
  const wildcard = /\.[xX*]$/.test(spec);
  if (wildcard && (operator || spec.split('.').length > 3)) return;
  const number = wildcard ? spec.slice(0, -2) : spec.slice(operator.length);
  if (!version.test(number)) return;
  const parts = number.split('.').map(Number);
  if (operator === '^' && (parts[0] === 0 || parts.length !== 3)) return;
  return current => {
    const installed = current.split('.').map(Number);
    if (operator === '^' && installed[0] !== parts[0]) return false;
    const difference = parts.findIndex((part, i) => part !== installed[i]);
    return difference < 0 || (operator !== '' && installed[difference] > parts[difference]);
  };
}

function inspect(directory, index) {
  const checks = [];
  const issues = [];
  let blocked = false;
  function block(reason) {
    blocked = true;
    issues.push(reason);
  }
  function check(tool, source, declared) {
    if (typeof declared !== 'string' || declared.length > 128) {
      issues.push('unsupported ' + source);
      return;
    }
    const options = declared.split('||').map(clause);
    if (options.some(option => !option)) {
      issues.push('unsupported ' + source);
      return;
    }
    const result = actual[tool] === 'unknown' ? 'unknown'
      : actual[tool] !== 'missing' && options.some(option => option(actual[tool])) ? 'match' : 'mismatch';
    checks.push({ tool, source, expected: declared.trim().replace(/\s+/g, ' '), result });
  }

  let manager;
  try {
    const root = realpathSync(directory);
    const pkg = JSON.parse(read(join(root, 'package.json')));
    if (!pkg || typeof pkg !== 'object' || Array.isArray(pkg)) throw new Error();
    for (const file of ['.nvmrc', '.node-version']) {
      const raw = read(join(root, file), 256);
      if (raw === undefined) continue;
      const text = raw.trim().replace(/^v/, '');
      if (version.test(text)) check('node', file, text);
      else issues.push('unsupported ' + file);
    }
    if (Object.hasOwn(pkg, 'engines') &&
        (!pkg.engines || typeof pkg.engines !== 'object' || Array.isArray(pkg.engines))) throw new Error();
    if (Object.hasOwn(pkg.engines ?? {}, 'node')) check('node', 'engines.node', pkg.engines.node);
    if (!checks.some(item => item.tool === 'node')) issues.push('no Node version');

    const locks = ['package-lock.json', 'npm-shrinkwrap.json', 'pnpm-lock.yaml', 'yarn.lock', 'bun.lock', 'bun.lockb']
      .filter(file => exists(join(root, file)));
    if (locks.length !== 1) block(locks.length ? 'multiple lockfiles' : 'missing lockfile');
    else if (locks[0] === 'pnpm-lock.yaml') manager = 'pnpm';
    else if (locks[0].endsWith('.json')) manager = 'npm';
    else issues.push('unsupported lockfile');

    if (Object.hasOwn(pkg, 'packageManager')) {
      const pin = typeof pkg.packageManager === 'string' &&
        pkg.packageManager.match(/^(npm|pnpm)@([0-9.]+)(?:\+sha(?:224|256|384|512)\.[a-f0-9]+)?$/);
      if (!pin || !exact(pin[2])) issues.push('unsupported packageManager');
      else {
        if (manager && manager !== pin[1]) block('packageManager conflicts with lockfile');
        check(pin[1], 'packageManager', pin[2]);
      }
    }
    if (manager) {
      if (Object.hasOwn(pkg.engines ?? {}, manager)) check(manager, 'engines.' + manager, pkg.engines[manager]);
      if (actual[manager] === 'unknown') issues.push('cannot identify ' + manager);
      if (actual[manager] === 'missing') block('missing ' + manager);
    }
  } catch {
    block('unreadable or invalid project files');
  }
  let status = 'match';
  if (blocked || checks.some(item => item.result === 'mismatch')) status = 'mismatch';
  else if (issues.length || checks.some(item => item.result === 'unknown')) status = 'review';
  const install = status !== 'match' ? null : manager === 'npm' ? 'npm ci' : 'pnpm install --frozen-lockfile';
  return { index: index + 1, status, manager: manager ?? null, checks, issues, install };
}

const args = process.argv.slice(2);
const json = args[0] === '--json';
if (json) args.shift();
if (!args.length || args.some(value => !value || value.startsWith('-'))) {
  console.error('usage: ./devsetup doctor --web [--json] DIR...');
  process.exit(2);
}

const projects = args.map(inspect);
if (json) console.log(JSON.stringify({ version: 1, actual, projects }));
else {
  console.log('PATH · Node ' + actual.node + ' · npm ' + actual.npm + ' · pnpm ' + actual.pnpm);
  for (const project of projects) {
    console.log('#' + project.index + ' ' + project.status + (project.manager ? ' · ' + project.manager : ''));
    for (const item of project.checks)
      console.log('  ' + item.result + ' · ' + item.source + ' · ' + item.tool + ' ' + item.expected);
    for (const issue of project.issues) console.log('  ' + issue);
    if (project.install) console.log('  설치 명령 · ' + project.install);
  }
}
process.exitCode = projects.every(project => project.status === 'match') ? 0 : 1;
