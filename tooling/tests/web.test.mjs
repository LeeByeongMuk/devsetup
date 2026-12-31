import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, mkdtempSync, rmSync, symlinkSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

const cli = fileURLToPath(new URL('../../devsetup', import.meta.url));
const installed = process.versions.node;
const major = Number(installed.split('.')[0]);

function fixture(t) {
  const root = mkdtempSync(join(tmpdir(), 'devsetup-web-'));
  t.after(() => rmSync(root, { recursive: true, force: true }));
  const bin = join(root, 'bin');
  mkdirSync(bin);
  symlinkSync(process.execPath, join(bin, 'node'));
  const sentinel = join(root, 'executed');
  const preload = join(root, 'preload.cjs');
  writeFileSync(preload, "require('node:fs').writeFileSync(" + JSON.stringify(sentinel) + ",'loaded')");
  function manager(name, version) {
    const folder = join(root, name);
    mkdirSync(join(folder, 'bin'), { recursive: true });
    writeFileSync(join(folder, 'bin', name + '.js'), '#!/bin/sh\ntouch "$HOME/executed"\n', { mode: 0o755 });
    writeFileSync(join(folder, 'package.json'), JSON.stringify({
      name, version, bin: { [name]: 'bin/' + name + '.js' },
    }));
    symlinkSync(join(folder, 'bin', name + '.js'), join(bin, name));
  }
  function project(name, config = {}, files = {}) {
    const directory = join(root, name);
    mkdirSync(directory);
    writeFileSync(join(directory, 'package.json'), JSON.stringify(config));
    for (const [key, value] of Object.entries(files)) writeFileSync(join(directory, key), value);
    return directory;
  }
  function run(args, expected = 0) {
    const child = spawnSync('/bin/bash', [cli, 'doctor', '--web', ...args], {
      cwd: root, encoding: 'utf8', timeout: 5000,
      env: { PATH: bin + ':/usr/bin:/bin', HOME: root, NODE_OPTIONS: '--require=' + JSON.stringify(preload) },
    });
    assert.equal(child.status, expected, child.stderr + child.stdout);
    assert.equal(existsSync(sentinel), false);
    assert.doesNotMatch(child.stdout + child.stderr, /PRIVATE_TEST_VALUE|devsetup-web-/);
    return child;
  }
  return { root, bin, manager, project, run };
}

test('checks multiple roots in order without running package managers, scripts or preloads', t => {
  const { manager, project, run } = fixture(t);
  manager('npm', '11.20.1');
  manager('pnpm', '10.13.1');
  const first = project('a folder', {
    packageManager: 'pnpm@10.13.1+sha224.' + 'a'.repeat(56),
    engines: { node: '>=' + major },
    scripts: { prepare: 'touch "$HOME/executed"' },
  }, { '.nvmrc': 'v' + major + '\r\n', 'pnpm-lock.yaml': '', '.npmrc': 'PRIVATE_TEST_VALUE' });
  const second = project('other', {
    packageManager: 'npm@11.20.1',
    engines: { npm: '11.20.x', node: '^1.2.0 || ^' + major + '.0.0' },
  }, { '.node-version': installed, 'package-lock.json': '' });
  const result = JSON.parse(run(['--json', first, second]).stdout);
  assert.equal(result.version, 1);
  assert.deepEqual(result.actual, { node: installed, npm: '11.20.1', pnpm: '10.13.1' });
  assert.deepEqual(result.projects.map(p => [p.index, p.status, p.install]), [
    [1, 'match', 'pnpm install --frozen-lockfile'], [2, 'match', 'npm ci'],
  ]);
  assert.match(run([second]).stdout, /#1 match · npm/);
});

test('one failing check is enough to withhold the install command', t => {
  const { manager, project, run } = fixture(t);
  manager('pnpm', '10.28.1');
  const mismatch = project('conflict', { packageManager: 'pnpm@10.13.1' }, {
    '.nvmrc': installed, '.node-version': String(major + 1), 'pnpm-lock.yaml': '',
  });
  const multi = project('multi', {}, { '.nvmrc': installed, 'pnpm-lock.yaml': '', 'package-lock.json': '' });
  const wrong = project('wrong', { packageManager: 'pnpm@10.28.1' }, { '.nvmrc': installed, 'package-lock.json': '' });
  const missing = project('missing', {}, { '.nvmrc': installed });
  const { projects } = JSON.parse(run(['--json', mismatch, multi, wrong, missing], 1).stdout);
  assert.equal(projects.length, 4);
  assert.ok(projects.every(entry => entry.status === 'mismatch' && entry.install === null));
  assert.deepEqual(projects[0].checks.map(check => check.result), ['match', 'mismatch', 'mismatch']);
  assert.ok(projects[1].issues.includes('multiple lockfiles'));
  assert.ok(projects[2].issues.includes('packageManager conflicts with lockfile'));
  assert.ok(projects[3].issues.includes('missing lockfile'));
});

test('does not resolve wrapper versions, unknown tags, partial ORs or unpublished values', t => {
  const { bin, project, run } = fixture(t);
  writeFileSync(join(bin, 'npm'), '#!/bin/sh\ntouch "$HOME/executed"\n', { mode: 0o755 });
  const shim = project('shim', { packageManager: 'npm@11.0.0' }, { '.nvmrc': installed, 'package-lock.json': '' });
  const other = project('unsupported', {
    packageManager: 'npm@https://example.invalid/PRIVATE_TEST_VALUE',
    engines: { node: installed + ' || ' + installed + '.x' },
  }, { '.node-version': 'PRIVATE_TEST_VALUE', 'package-lock.json': '' });
  const { actual, projects } = JSON.parse(run(['--json', shim, other], 1).stdout);
  assert.equal(actual.npm, 'unknown');
  assert.ok(projects.every(p => p.status === 'review' && p.install === null));
  assert.ok(projects[1].issues.includes('unsupported engines.node'));
});

test('refuses links, non-regular files, oversized input and invalid project JSON without exposing paths', t => {
  const { project, root, run } = fixture(t);
  const linked = project('linked');
  symlinkSync(join(root, 'PRIVATE_TEST_VALUE'), join(linked, '.nvmrc'));
  const folder = project('directory');
  mkdirSync(join(folder, 'package-lock.json'));
  const large = project('large', {}, { '.node-version': '9'.repeat(1024) });
  const broken = project('broken', {}, { 'package.json': '{"PRIVATE_TEST_VALUE":' });
  const { projects } = JSON.parse(run(['--json', linked, folder, large, broken, 'not-found'], 1).stdout);
  assert.equal(projects.length, 5);
  assert.ok(projects.every(p => p.issues.includes('unreadable or invalid project files')));
  assert.match(run(['--json'], 2).stderr, /usage:/);
  assert.match(run(['--only', 'node'], 2).stderr, /usage:/);
});
