const GITHUB_API = "https://api.github.com"
const CACHE_CONTROL = "public, s-maxage=60"
const APPCAST_TYPE = "application/rss+xml; charset=utf-8"
const RELEASE_LIST_SIZE = 30

export type ReleaseEnv = object

export interface ReleaseSource {
  tokenEnv: string
  repositoryEnv: string
  userAgent: string
}

export interface ReleaseAsset {
  id: number
  name: string
}

export interface Release {
  version: string
  pubDate: string
  draft: boolean
  prerelease: boolean
  assets: ReleaseAsset[]
}

export interface ReleaseReader {
  readLatestRelease(): Promise<Release | null>
  readRecentReleases(): Promise<Release[]>
  readReleaseByVersion(version: string): Promise<Release | null>
  resolveArtifactUrl(assetId: number): Promise<string>
  readAssetText(assetId: number): Promise<string>
}

export class ReleaseUnavailableError extends Error {}

export class ReleaseConfigError extends Error {
  constructor(readonly missing: string[]) {
    super(`Releases are not configured: missing ${missing.join(", ")}`)
  }
}

function toRelease(body: Record<string, unknown>): Release {
  return {
    version: String(body.tag_name ?? "").replace(/^v/i, ""),
    pubDate: String(body.published_at ?? ""),
    draft: body.draft === true,
    prerelease: body.prerelease === true,
    assets: (Array.isArray(body.assets) ? body.assets : [])
      .map((a: { id?: unknown; name?: unknown }) => ({
        id: typeof a.id === "number" ? a.id : -1,
        name: typeof a.name === "string" ? a.name : "",
      }))
      .filter((a: ReleaseAsset) => a.id > 0 && a.name),
  }
}

export function createReleaseReader(env: ReleaseEnv, source: ReleaseSource, fetchFn: typeof fetch = fetch): ReleaseReader {
  const read = (name: string) => {
    const value: unknown = (env as Record<string, unknown>)[name]
    return typeof value === "string" ? value : ""
  }
  const token = read(source.tokenEnv)
  const [owner, repo] = read(source.repositoryEnv).split("/")
  const missing = []
  if (!token) missing.push(source.tokenEnv)
  if (!owner || !repo) missing.push(source.repositoryEnv)
  if (missing.length > 0) throw new ReleaseConfigError(missing)

  const base = `${GITHUB_API}/repos/${owner}/${repo}`

  async function get(path: string, accept: string, redirect: "follow" | "manual") {
    try {
      return await fetchFn(`${base}${path}`, {
        headers: {
          Authorization: `Bearer ${token}`,
          Accept: accept,
          "X-GitHub-Api-Version": "2022-11-28",
          "User-Agent": source.userAgent,
        },
        redirect,
      })
    } catch {
      throw new ReleaseUnavailableError()
    }
  }

  async function readJson(path: string): Promise<unknown | null> {
    const response = await get(path, "application/vnd.github+json", "follow")
    if (response.status === 404) return null
    if (!response.ok) throw new ReleaseUnavailableError()
    try {
      return await response.json()
    } catch {
      throw new ReleaseUnavailableError()
    }
  }

  async function readOne(path: string): Promise<Release | null> {
    const body = await readJson(path)
    if (body === null) return null
    if (typeof body !== "object") throw new ReleaseUnavailableError()
    return toRelease(body as Record<string, unknown>)
  }

  return {
    readLatestRelease: () => readOne("/releases/latest"),

    async readRecentReleases() {
      const body = await readJson(`/releases?per_page=${RELEASE_LIST_SIZE}`)
      if (body === null) return []
      if (!Array.isArray(body)) throw new ReleaseUnavailableError()
      return body.map(toRelease)
    },

    readReleaseByVersion: (version) => readOne(`/releases/tags/v${encodeURIComponent(version)}`),

    async resolveArtifactUrl(assetId) {
      const response = await get(`/releases/assets/${assetId}`, "application/octet-stream", "manual")
      const location = response.headers.get("location")
      if ((response.status === 302 || response.status === 307) && location) return location
      throw new ReleaseUnavailableError()
    },

    async readAssetText(assetId) {
      const response = await get(`/releases/assets/${assetId}`, "application/octet-stream", "follow")
      if (!response.ok) throw new ReleaseUnavailableError()
      return (await response.text()).trim()
    },
  }
}

function json(body: Record<string, unknown>, status: number, cache = "no-store"): Response {
  return Response.json(body, { status, headers: { "Cache-Control": cache } })
}

const notFound = () => json({ error: "Not found" }, 404, CACHE_CONTROL)

const isPublished = (r: Release | null): r is Release => r !== null && !r.draft && !r.prerelease

const isBeta = (r: Release | null): r is Release => r !== null && !r.draft && r.prerelease

const findDmg = (release: Release) => release.assets.find((a) => a.name.toLowerCase().endsWith(".dmg"))

function compareVersions(a: string, b: string): number {
  const [coreA, ...suffixA] = a.split("-")
  const [coreB, ...suffixB] = b.split("-")
  const byCore = coreA.localeCompare(coreB, "en", { numeric: true })
  if (byCore !== 0) return byCore
  if (suffixA.length === 0 || suffixB.length === 0) return suffixB.length - suffixA.length
  return suffixA.join("-").localeCompare(suffixB.join("-"), "en", { numeric: true })
}

export async function withReader(
  run: (releases: ReleaseReader) => Promise<Response>,
  env: ReleaseEnv,
  source: ReleaseSource,
  fetchFn: typeof fetch = fetch,
): Promise<Response> {
  try {
    return await run(createReleaseReader(env, source, fetchFn))
  } catch (error) {
    if (error instanceof ReleaseConfigError) {
      console.error(error.message)
      return json({ error: "Not configured on this deployment", missing: error.missing }, 503)
    }
    if (error instanceof ReleaseUnavailableError) {
      return json({ error: "Temporarily unavailable" }, 503)
    }
    throw error
  }
}

async function redirectToDmg(releases: ReleaseReader, release: Release): Promise<Response> {
  const dmg = findDmg(release)
  if (!dmg) return notFound()
  const location = await releases.resolveArtifactUrl(dmg.id)
  return new Response(null, { status: 302, headers: { Location: location, "Cache-Control": CACHE_CONTROL } })
}

export async function handleDownload(releases: ReleaseReader, version?: string): Promise<Response> {
  if (version !== undefined) {
    const tagged = await releases.readReleaseByVersion(version)
    if (isBeta(tagged)) return redirectToDmg(releases, tagged)
  }
  const release = await releases.readLatestRelease()
  if (!isPublished(release)) return notFound()
  if (version !== undefined && release.version !== version) return notFound()
  return redirectToDmg(releases, release)
}

function xml(text: string): string {
  return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;")
}

function appcast(items: string): Response {
  return new Response(
    '<?xml version="1.0" encoding="utf-8"?>\n' +
      '<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">\n' +
      `<channel>${items}</channel>\n</rss>\n`,
    { status: 200, headers: { "Content-Type": APPCAST_TYPE, "Cache-Control": CACHE_CONTROL } },
  )
}

async function appcastItem(
  releases: ReleaseReader,
  release: Release,
  enclosureUrl: (version: string) => string,
  channel: string | null,
): Promise<string | null> {
  const dmg = findDmg(release)
  const sigAsset = dmg && release.assets.find((a) => a.name === `${dmg.name}.sig`)
  if (!dmg || !sigAsset) return null

  const sig = await releases.readAssetText(sigAsset.id)
  const edSignature = /sparkle:edSignature="([^"]+)"/.exec(sig)?.[1]
  const length = /length="(\d+)"/.exec(sig)?.[1]
  if (!edSignature || !length) throw new ReleaseUnavailableError()

  const version = xml(release.version)
  const published = new Date(release.pubDate)
  return (
    "<item>" +
    `<title>Version ${version}</title>` +
    `<sparkle:version>${version}</sparkle:version>` +
    `<sparkle:shortVersionString>${version}</sparkle:shortVersionString>` +
    (channel ? `<sparkle:channel>${channel}</sparkle:channel>` : "") +
    (Number.isNaN(published.getTime()) ? "" : `<pubDate>${published.toUTCString()}</pubDate>`) +
    `<enclosure url="${xml(enclosureUrl(release.version))}" sparkle:edSignature="${xml(edSignature)}" length="${length}" type="application/octet-stream"/>` +
    "</item>"
  )
}

function newestBeta(recent: Release[], latest: Release | null): Release | null {
  const betas = recent
    .filter(isBeta)
    .filter((r) => latest === null || compareVersions(r.version, latest.version) > 0)
    .sort((a, b) => compareVersions(b.version, a.version))
  return betas[0] ?? null
}

function withoutBeta(error: unknown): null {
  console.error("appcast: serving without the beta item:", error)
  return null
}

export async function handleAppcast(
  releases: ReleaseReader,
  enclosureUrl: (version: string) => string,
): Promise<Response> {
  const [latest, recent] = await Promise.all([
    releases.readLatestRelease(),
    releases.readRecentReleases().catch(withoutBeta),
  ])
  const published = isPublished(latest) ? latest : null

  let items = ""
  if (published) {
    const item = await appcastItem(releases, published, enclosureUrl, null)
    if (item === null) return notFound()
    items += item
  }
  const beta = recent && newestBeta(recent, published)
  if (beta) items += (await appcastItem(releases, beta, enclosureUrl, "beta").catch(withoutBeta)) ?? ""
  return appcast(items)
}
