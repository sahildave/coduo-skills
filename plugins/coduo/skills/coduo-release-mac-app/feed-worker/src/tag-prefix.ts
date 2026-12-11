import type { Release, ReleaseReader } from "./sparkle-feed"

const SEMVER = /^\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?$/

export function onlyTagged(releases: ReleaseReader, tagPrefix?: string): ReleaseReader {
  const lead = tagPrefix === undefined ? "" : `${tagPrefix}/v`.replace(/^v/i, "")
  const own = (release: Release | null): Release | null => {
    if (release === null || !release.version.startsWith(lead)) return null
    const version = release.version.slice(lead.length)
    return SEMVER.test(version) ? { ...release, version } : null
  }

  let recent: Promise<Release[]> | null = null
  const readRecentReleases = () =>
    (recent ??= releases.readRecentReleases().then((list) => list.map(own).filter((r): r is Release => r !== null)))

  return {
    async readLatestRelease() {
      const latest = own(await releases.readLatestRelease())
      if (latest) return latest
      return (await readRecentReleases()).find((r) => !r.draft && !r.prerelease) ?? null
    },
    readRecentReleases,
    async readReleaseByVersion(version) {
      if (tagPrefix === undefined) return own(await releases.readReleaseByVersion(version))
      return (await readRecentReleases()).find((r) => r.version === version) ?? null
    },
    resolveArtifactUrl: (assetId) => releases.resolveArtifactUrl(assetId),
    readAssetText: (assetId) => releases.readAssetText(assetId),
  }
}
