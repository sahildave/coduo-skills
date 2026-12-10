export interface FakeRelease {
  tag: string
  draft?: boolean
  prerelease?: boolean
  withSig?: boolean
  sig?: string
}

export const TOKEN = "release-token"

const dmgId = (index: number) => 100 + index * 2
const sigId = (index: number) => 101 + index * 2

export const signedUrl = (tag: string) => `https://objects.githubusercontent.com/signed/App_${tag}.dmg`

export function fakeGitHub(repository: string, releases: FakeRelease[], { listStatus = 200 } = {}) {
  const calls: string[] = []
  const body = (r: FakeRelease, index: number) => ({
    tag_name: r.tag,
    published_at: "2026-11-10T12:00:00Z",
    draft: r.draft ?? false,
    prerelease: r.prerelease ?? false,
    assets: [
      { id: dmgId(index), name: `App_${r.tag}_universal.dmg` },
      ...(r.withSig === false ? [] : [{ id: sigId(index), name: `App_${r.tag}_universal.dmg.sig` }]),
    ],
  })
  const fetchFn = (async (input: RequestInfo | URL, init?: RequestInit) => {
    const url = new URL(String(input))
    calls.push(`${url.pathname}${url.search}`)
    const auth = new Headers(init?.headers).get("authorization")
    if (auth !== `Bearer ${TOKEN}`) return new Response(null, { status: 401 })
    const base = `/repos/${repository}`
    if (url.pathname === `${base}/releases`) {
      return listStatus === 200 ? Response.json(releases.map(body)) : new Response(null, { status: listStatus })
    }
    if (url.pathname === `${base}/releases/latest`) {
      const index = releases.findIndex((r) => !r.draft && !r.prerelease)
      return index < 0 ? new Response(null, { status: 404 }) : Response.json(body(releases[index], index))
    }
    const tag = url.pathname.match(new RegExp(`^${base}/releases/tags/(.+)$`))?.[1]
    if (tag) {
      const index = releases.findIndex((r) => r.tag === decodeURIComponent(tag))
      return index < 0 ? new Response(null, { status: 404 }) : Response.json(body(releases[index], index))
    }
    const asset = Number(url.pathname.match(new RegExp(`^${base}/releases/assets/(\\d+)$`))?.[1])
    const index = Math.floor((asset - 100) / 2)
    if (releases[index] && asset === dmgId(index)) {
      return new Response(null, { status: 302, headers: { location: signedUrl(releases[index].tag) } })
    }
    if (releases[index] && asset === sigId(index)) {
      return new Response(releases[index].sig ?? `sparkle:edSignature="sig-${releases[index].tag}" length="12345"\n`)
    }
    return new Response(null, { status: 404 })
  }) as typeof fetch
  return { fetchFn, calls }
}
