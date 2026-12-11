import { afterEach, describe, expect, it, vi } from "vitest"

import { FEEDS, type Feed } from "../src/feeds"
import { feedWorker } from "../src/index"
import { handleAppcast, handleDownload, withReader } from "../src/sparkle-feed"
import { fakeGitHub, signedUrl, TOKEN, type FakeRelease } from "./fake-github"

const env = { CODUO_RELEASE_READ_TOKEN: TOKEN }
const MONOREPO = "Coduo-Studio/apps"

async function serve(feeds: Record<string, Feed>, path: string, releases: FakeRelease[], options?: { listStatus: number }) {
  const repository = feeds[path.split("/")[1]].repository
  vi.stubGlobal("fetch", fakeGitHub(repository, releases, options).fetchFn)
  const response = await feedWorker(feeds).fetch(new Request(`https://www.coduo.co${path}`), env)
  return { status: response.status, location: response.headers.get("location"), text: await response.text() }
}

const items = (text: string) => text.match(/<item>.*?<\/item>/g) ?? []
const versions = (text: string) => items(text).map((item) => /<sparkle:version>(.*?)</.exec(item)?.[1])

afterEach(() => vi.unstubAllGlobals())

describe("an app without a tag prefix", () => {
  const feeds = { calendar: { repository: MONOREPO } }

  it("ignores a prefixed pre-release for its beta item", async () => {
    const { text } = await serve(feeds, "/calendar/appcast.xml", [{ tag: "calendar/v0.1.2", prerelease: true }, { tag: "v0.1.0" }])
    expect(versions(text)).toEqual(["0.1.0"])
  })

  it("ignores a prefixed release that GitHub calls latest", async () => {
    const { text } = await serve(feeds, "/calendar/appcast.xml", [{ tag: "calendar/v0.1.2" }, { tag: "v0.1.0" }])
    expect(versions(text)).toEqual(["0.1.0"])
  })
})

describe("an app with a tag prefix", () => {
  const feeds = { calendar: { repository: MONOREPO, tagPrefix: "calendar" } }
  const monorepo: FakeRelease[] = [
    { tag: "email/v2.0.0" },
    { tag: "calendar/v0.1.2", prerelease: true },
    { tag: "email/v2.1.0", prerelease: true },
    { tag: "v1.0.0" },
    { tag: "calendar/v0.1.1" },
  ]

  it("lists only its own stable and beta, with the version read after the prefix", async () => {
    const { status, text } = await serve(feeds, "/calendar/appcast.xml", monorepo)
    expect(status).toBe(200)
    expect(versions(text)).toEqual(["0.1.1", "0.1.2"])
    expect(text).toContain('url="https://www.coduo.co/calendar/download/update/0.1.2"')
    expect(text).toContain("<sparkle:channel>beta</sparkle:channel>")
  })

  it("ignores plain v1.0.0", async () => {
    const { text } = await serve(feeds, "/calendar/appcast.xml", [{ tag: "v1.0.0" }, { tag: "v1.1.0", prerelease: true }])
    expect(text).toContain("<channel></channel>")
  })

  it("downloads its own stable and beta by version", async () => {
    expect((await serve(feeds, "/calendar/download/update/0.1.1", monorepo)).location).toBe(signedUrl("calendar/v0.1.1"))
    expect((await serve(feeds, "/calendar/download/update/0.1.2", monorepo)).location).toBe(signedUrl("calendar/v0.1.2"))
  })

  it.each(["1.0.0", "2.0.0", "2.1.0"])("404s the download of another app's %s", async (version) => {
    expect((await serve(feeds, `/calendar/download/update/${version}`, monorepo)).status).toBe(404)
  })
})

describe("today's feeds", () => {
  const fixtures: { releases: FakeRelease[]; listStatus?: number }[] = [
    { releases: [] },
    { releases: [{ tag: "v0.1.1", prerelease: true }, { tag: "v0.1.0", prerelease: true }] },
    { releases: [{ tag: "v1.2.0" }] },
    { releases: [{ tag: "v1.4.0-rc", draft: true, prerelease: true }, { tag: "v1.3.0", prerelease: true }, { tag: "v1.10.0", prerelease: true }, { tag: "v1.2.0" }] },
    { releases: [{ tag: "v1.2.0" }, { tag: "v1.2.0-beta", prerelease: true }] },
    { releases: [{ tag: "v1.0.1", prerelease: true }, { tag: "v1.0.0" }] },
    { releases: [{ tag: "v1.3.0", prerelease: true }, { tag: "v1.2.0" }], listStatus: 500 },
    { releases: [{ tag: "v1.3.0", prerelease: true, withSig: false }, { tag: "v1.2.0" }] },
    { releases: [{ tag: "v1.2.0", withSig: false }] },
  ]
  const paths = ["appcast.xml", "download/update/1.2.0", "download/update/1.3.0", "download/update/0.1.1", "download/update/9.9.9"]

  async function templateServes(slug: string, path: string, { releases, listStatus }: (typeof fixtures)[number]) {
    const { fetchFn } = fakeGitHub(FEEDS[slug].repository, releases, listStatus ? { listStatus } : undefined)
    const enclosure = (v: string) => `https://www.coduo.co/${slug}/download/update/${encodeURIComponent(v)}`
    const response = await withReader(
      (r) => (path === "appcast.xml" ? handleAppcast(r, enclosure) : handleDownload(r, path.split("/").pop())),
      { TOKEN, REPOSITORY: FEEDS[slug].repository },
      { tokenEnv: "TOKEN", repositoryEnv: "REPOSITORY", userAgent: "coduo-mac-feeds" },
      fetchFn,
    )
    return { status: response.status, location: response.headers.get("location"), text: await response.text() }
  }

  it("have no tag prefix", () => {
    expect(Object.values(FEEDS).filter((feed) => feed.tagPrefix !== undefined)).toEqual([])
  })

  it.each(Object.keys(FEEDS))("%s answers byte for byte what the template answers", async (slug) => {
    for (const fixture of fixtures) {
      for (const path of paths) {
        const served = await serve(FEEDS, `/${slug}/${path}`, fixture.releases, fixture.listStatus ? { listStatus: fixture.listStatus } : undefined)
        expect(served, `${slug} ${path} ${JSON.stringify(fixture)}`).toEqual(await templateServes(slug, path, fixture))
      }
    }
  })
})
