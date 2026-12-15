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
