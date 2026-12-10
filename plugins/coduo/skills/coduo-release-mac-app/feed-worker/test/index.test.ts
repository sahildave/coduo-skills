import { describe, expect, it, vi } from "vitest"

import worker from "../src/index"
import { fakeGitHub, signedUrl, TOKEN } from "./fake-github"

const env = { CODUO_RELEASE_READ_TOKEN: TOKEN }
const get = (path: string) => worker.fetch(new Request(`https://www.coduo.co${path}`), env)

describe("coduo-mac-feeds", () => {
  it("serves each slug's appcast from its own repo with enclosures under the slug", async () => {
    const github = fakeGitHub("Coduo-Studio/folder-shelf", [{ tag: "v1.0.1", prerelease: true }, { tag: "v1.0.0" }])
    vi.stubGlobal("fetch", github.fetchFn)
    const response = await get("/foldir/appcast.xml")
    const text = await response.text()
    expect(response.status).toBe(200)
    expect(text).toContain('url="https://www.coduo.co/foldir/download/update/1.0.0"')
    expect(text).toContain('url="https://www.coduo.co/foldir/download/update/1.0.1"')
    expect(text).toContain("<sparkle:channel>beta</sparkle:channel>")
    vi.unstubAllGlobals()
  })

  it("302s a version download", async () => {
    vi.stubGlobal("fetch", fakeGitHub("Coduo-Studio/menubar-calendar", [{ tag: "v1.0.1", prerelease: true }]).fetchFn)
    const response = await get("/calendar/download/update/1.0.1")
    expect(response.status).toBe(302)
    expect(response.headers.get("location")).toBe(signedUrl("v1.0.1"))
    vi.unstubAllGlobals()
  })

  it("answers the empty appcast for a repo with no releases", async () => {
    vi.stubGlobal("fetch", fakeGitHub("Coduo-Studio/menubar-habit", []).fetchFn)
    expect(await (await get("/habit/appcast.xml")).text()).toContain("<channel></channel>")
    vi.unstubAllGlobals()
  })

  it.each(["/mico/appcast.xml", "/calendar", "/calendar/download/mac", "/constructor/appcast.xml"])("404s %s", async (path) => {
    expect((await get(path)).status).toBe(404)
  })

  it("503s without the token", async () => {
    const response = await worker.fetch(new Request("https://www.coduo.co/todo/appcast.xml"), {})
    expect(response.status).toBe(503)
  })
})
