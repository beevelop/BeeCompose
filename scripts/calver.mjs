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
  getIncrementedVersionCI({ latestVersion }) {
    return nextRelease(latestVersion)
  }
}
