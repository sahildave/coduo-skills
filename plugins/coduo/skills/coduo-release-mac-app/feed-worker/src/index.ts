import { FEEDS, SITE, type Feed } from "./feeds"
import { handleAppcast, handleDownload, withReader, type ReleaseSource } from "./sparkle-feed"
import { onlyTagged } from "./tag-prefix"

export interface Env {
  CODUO_RELEASE_READ_TOKEN?: string
}

const SOURCE: ReleaseSource = {
  tokenEnv: "CODUO_RELEASE_READ_TOKEN",
  repositoryEnv: "RELEASE_REPOSITORY",
  userAgent: "coduo-mac-feeds",
}

const FEED_PATH = /^\/([a-z][a-z0-9-]*)\/(?:(appcast\.xml)|download\/update\/([^/]+))$/

export function feedWorker(feeds: Record<string, Feed>) {
  return {
    async fetch(request: Request, env: Env): Promise<Response> {
      const match = FEED_PATH.exec(new URL(request.url).pathname)
      const feed = match && Object.hasOwn(feeds, match[1]) ? feeds[match[1]] : null
      if (!match || !feed || request.method !== "GET") return new Response("Not found", { status: 404 })

      const slug = match[1]
      const releaseEnv = { CODUO_RELEASE_READ_TOKEN: env.CODUO_RELEASE_READ_TOKEN, RELEASE_REPOSITORY: feed.repository }
      if (match[2]) {
        const enclosureUrl = (version: string) => `${SITE}/${slug}/download/update/${encodeURIComponent(version)}`
        return withReader((releases) => handleAppcast(onlyTagged(releases, feed.tagPrefix), enclosureUrl), releaseEnv, SOURCE)
      }
      return withReader((releases) => handleDownload(onlyTagged(releases, feed.tagPrefix), decodeURIComponent(match[3])), releaseEnv, SOURCE)
    },
  }
}

export default feedWorker(FEEDS)
