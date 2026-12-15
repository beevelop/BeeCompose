import { execFileSync } from 'node:child_process'
import { copyFileSync, mkdtempSync, rmSync, symlinkSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join, resolve } from 'node:path'
import { test } from 'node:test'
import assert from 'node:assert/strict'
import { nextRelease } from './calver.mjs'

test('increment within a month and reset on UTC month and year boundaries', () => {
  const now = new Date('2026-12-31T23:59:59Z')
  assert.equal(nextRelease('26.12.9', now), '26.12.10')
  assert.equal(nextRelease('26.11.3', now), '26.12.0')
  assert.equal(nextRelease('26.12.9', new Date('2027-01-01T00:00:00Z')), '27.1.0')
  assert.throws(() => nextRelease('27.1.0', now))
  assert.throws(() => nextRelease('latest', now))
})

test('release-it handles a fresh tag and uses CalVer for breaking changes', t => {
  const cwd = mkdtempSync(join(tmpdir(), 'beecompose-calver-'))
  t.after(() => rmSync(cwd, { recursive: true, force: true }))
  const run = (cmd, ...args) => execFileSync(cmd, args, {
    cwd, encoding: 'utf8', stdio: 'pipe'
  }).trim()
  const git = (...args) => run('git', '-c', 'commit.gpgSign=false', '-c', 'tag.gpgSign=false', '-c', 'user.name=Test', '-c', 'user.email=test@example.org', ...args)
  const release = flag => run(resolve('node_modules/.bin/release-it'), flag, '--no-git', '--no-github', '--ci')
  const version = '25.1.0'
  const expected = nextRelease(version)

  git('init', '-b', 'main')
  for (const dir of ['node_modules', 'scripts']) symlinkSync(resolve(dir), join(cwd, dir), 'dir')
  copyFileSync('.release-it.json', join(cwd, '.release-it.json'))
  writeFileSync(join(cwd, 'package.json'), JSON.stringify({ name: 'fixture', version, private: true }))
  git('add', 'package.json')
  git('commit', '-m', 'chore: release fixture')
  git('tag', 'v' + version)
  assert.equal(release('--release-version'), expected)

  git('commit', '--allow-empty', '-m', 'feat!: breaking change')
  const changelog = release('--changelog')
  assert.ok(changelog.includes(expected), changelog)
  assert.match(changelog, /breaking change/)
})
