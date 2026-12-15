import { Plugin } from 'release-it'

// BeeCompose tags use UTC YY.M.release with a zero-based monthly counter.
export function nextRelease(latestVersion, now = new Date()) {
  const match = /^(\d+)\.(\d+)\.(\d+)$/.exec(latestVersion)
  if (!match) throw new Error(`Invalid calendar version ${latestVersion}`)
  const [, year, month, counter] = match.map(Number)
  const currentYear = now.getUTCFullYear() % 100
  const currentMonth = now.getUTCMonth() + 1
  if (year > currentYear || (year === currentYear && month > currentMonth)) {
    throw new Error('Latest release is in the future')
  }
  const next = year === currentYear && month === currentMonth ? counter + 1 : 0
  return `${currentYear}.${currentMonth}.${next}`
}

export default class CalendarRelease extends Plugin {
  // release-it builds the changelog before asking for the final version.
  // Provide CalVer here so an empty history or a breaking commit cannot
  // produce a null version or a SemVer heading for a calendar release.
  getChangelog(latestVersion) {
    if (!this.config.isIncrement) return
    this.releaseVersion = nextRelease(latestVersion)
    this.config.setContext({ version: { increment: this.releaseVersion } })
  }

  getIncrementedVersionCI({ latestVersion }) {
    return this.releaseVersion ?? nextRelease(latestVersion)
  }
}
