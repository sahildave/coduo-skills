import { describe, expect, it } from "vitest"

import { handleAppcast, handleDownload, withReader, type ReleaseSource } from "../src/sparkle-feed"
import { fakeGitHub, signedUrl, TOKEN, type FakeRelease } from "./fake-github"

const REPOSITORY = "Coduo-Studio/demo"
const SOURCE: ReleaseSource = { tokenEnv: "TOKEN", repositoryEnv: "REPOSITORY", userAgent: "test" }
const ENV = { TOKEN, REPOSITORY }
const enclosure = (v: string) => `https://www.coduo.co/demo/download/update/${v}`

async function appcastFor(releases: FakeRelease[], options?: { listStatus: number }) {
  const { fetchFn, calls } = fakeGitHub(REPOSITORY, releases, options)
  const response = await withReader((r) => handleAppcast(r, enclosure), ENV, SOURCE, fetchFn)
  return { response, text: await response.text(), calls }
}

async function downloadFor(releases: FakeRelease[], version?: string) {
  const { fetchFn } = fakeGitHub(REPOSITORY, releases)
  return withReader((r) => handleDownload(r, version), ENV, SOURCE, fetchFn)
}

const items = (text: string) => text.match(/<item>.*?<\/item>/g) ?? []

describe("appcast", () => {
  it("an empty repo answers the empty channel", async () => {
    const { response, text } = await appcastFor([])
    expect(response.status).toBe(200)
    expect(text).toContain("<channel></channel>")
  })

  it("keeps the latest published release item untagged", async () => {
    const { text, calls } = await appcastFor([{ tag: "v1.2.0" }])
    expect(items(text)).toEqual([
      "<item><title>Version 1.2.0</title><sparkle:version>1.2.0</sparkle:version>" +
        "<sparkle:shortVersionString>1.2.0</sparkle:shortVersionString>" +
        "<pubDate>Tue, 10 Nov 2026 12:00:00 GMT</pubDate>" +
        `<enclosure url="${enclosure("1.2.0")}" sparkle:edSignature="sig-v1.2.0" length="12345" type="application/octet-stream"/></item>`,
    ])
    expect(calls).toContain(`/repos/${REPOSITORY}/releases?per_page=30`)
  })

  it("adds the newest prerelease above the latest release, tagged beta", async () => {
    const { text } = await appcastFor([
      { tag: "v1.4.0-rc", draft: true, prerelease: true },
      { tag: "v1.3.0", prerelease: true },
      { tag: "v1.10.0", prerelease: true },
      { tag: "v1.2.0" },
    ])
    const [stable, beta] = items(text)
    expect(items(text)).toHaveLength(2)
    expect(stable).toContain("<sparkle:version>1.2.0</sparkle:version>")
    expect(stable).not.toContain("sparkle:channel")
    expect(beta).toContain("<sparkle:version>1.10.0</sparkle:version>")
    expect(beta).toContain("<sparkle:channel>beta</sparkle:channel>")
    expect(beta).toContain(`url="${enclosure("1.10.0")}"`)
  })

  it("leaves out a prerelease below the latest release", async () => {
    const { response, text } = await appcastFor([{ tag: "v1.2.0" }, { tag: "v1.2.0-beta", prerelease: true }])
    expect(response.status).toBe(200)
    expect(items(text)).toHaveLength(1)
    expect(items(text)[0]).toContain("<sparkle:version>1.2.0</sparkle:version>")
    expect(text).not.toContain("sparkle:channel")
  })

  it("serves the newest prerelease alone when nothing is published", async () => {
    const { text } = await appcastFor([{ tag: "v0.9.0", prerelease: true }])
    expect(items(text)).toHaveLength(1)
    expect(text).toContain("<sparkle:channel>beta</sparkle:channel>")
  })

  it("never lists a draft", async () => {
    const { text } = await appcastFor([{ tag: "v2.0.0", draft: true }, { tag: "v1.2.0" }])
    expect(items(text)).toHaveLength(1)
    expect(text).not.toContain("2.0.0")
  })

  it("skips a prerelease missing its signature, keeping the stable item", async () => {
    const { response, text } = await appcastFor([{ tag: "v1.3.0", prerelease: true, withSig: false }, { tag: "v1.2.0" }])
    expect(response.status).toBe(200)
    expect(items(text)).toHaveLength(1)
  })

  it("serves the stable item alone when the release list cannot be read", async () => {
    const { response, text } = await appcastFor([{ tag: "v1.3.0", prerelease: true }, { tag: "v1.2.0" }], { listStatus: 500 })
    expect(response.status).toBe(200)
    expect(items(text)).toHaveLength(1)
    expect(items(text)[0]).toContain("<sparkle:version>1.2.0</sparkle:version>")
  })

  it("serves the stable item alone when the prerelease signature is malformed", async () => {
    const { response, text } = await appcastFor([{ tag: "v1.3.0", prerelease: true, sig: "not a signature" }, { tag: "v1.2.0" }])
    expect(response.status).toBe(200)
    expect(items(text)).toHaveLength(1)
    expect(items(text)[0]).toContain("<sparkle:version>1.2.0</sparkle:version>")
    expect(text).not.toContain("sparkle:channel")
  })
})

describe("download", () => {
  it("302s a non-draft prerelease by version", async () => {
    const response = await downloadFor([{ tag: "v1.3.0", prerelease: true }, { tag: "v1.2.0" }], "1.3.0")
    expect(response.status).toBe(302)
    expect(response.headers.get("location")).toBe(signedUrl("v1.3.0"))
  })

  it("refuses a draft", async () => {
    expect((await downloadFor([{ tag: "v1.3.0", draft: true }, { tag: "v1.2.0" }], "1.3.0")).status).toBe(404)
    expect((await downloadFor([{ tag: "v1.3.0", draft: true, prerelease: true }, { tag: "v1.2.0" }], "1.3.0")).status).toBe(404)
  })

  it("302s the latest release by version and without one", async () => {
    const releases = [{ tag: "v1.3.0", prerelease: true }, { tag: "v1.2.0" }]
    expect((await downloadFor(releases, "1.2.0")).headers.get("location")).toBe(signedUrl("v1.2.0"))
    expect((await downloadFor(releases)).headers.get("location")).toBe(signedUrl("v1.2.0"))
  })

  it("refuses an older published version", async () => {
    expect((await downloadFor([{ tag: "v1.2.0" }, { tag: "v1.1.0" }], "1.1.0")).status).toBe(404)
  })
})
