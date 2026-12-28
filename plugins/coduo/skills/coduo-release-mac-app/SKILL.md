---
name: coduo-release-mac-app
description: "Release a Mac app sold from its own site: build, sign, notarize, draft a private GitHub Release and verify the update feed with one command. Use when asked to cut, ship or retry a Mac release, to set up a repo's release script, to fix a failed notarization or a missing update, or to give a site's download route and update feed their release-read token."
disable-model-invocation: false
---

# Release a Mac app

A private GitHub Release is the artifact store; the product's site serves the download and the update feed from it with a read-only token. An app with a `cloud` section in its config builds on Depot's `depot-macos-26` runner; without one, or with `--local`, it builds on the Mac it runs on. Every path ends the same: DMG signed with G2 and notarized with the API key, appcast signed, GitHub Release drafted.

One shared script, `scripts/release-mac` in this skill, does steps 1 and 3 to 6 for every Coduo Mac app. The app repo holds only `release/mac.json` ([docs/config.md](docs/config.md)) and a shim at `scripts/release-mac.sh` ([templates/release-mac.sh](templates/release-mac.sh)) that runs the script at the commit pinned in the config. Read the app's `release/mac.json` and `AGENTS.md` first; they bind every `<name>` below. Never hard-code a team id, token or path into this skill's output. An app still on its own copy of the script is ported with [docs/porting.md](docs/porting.md).

```bash
scripts/release-mac.sh --dry-run   # build, sign, notarize, sign the feed; publish nothing
scripts/release-mac.sh             # the same, then draft the GitHub Release
scripts/release-mac.sh --local     # build on this Mac even when the app has a cloud section
```

## The cloud path

The script checks the tree, the Info.plist, the tag and any draft locally first, then pushes `release-mac/depot/v<version>` at HEAD and waits for the run. The tag starts `.github/workflows/release-mac.yml`, which logs in to Infisical with GitHub's OIDC token and runs `--ci`: the whole local build from a throwaway keychain with the job's own GitHub token. `--ci` refuses to run unless `CI`, `INFISICAL_TOKEN` and `GH_TOKEN` are set, since it puts its own keychain first in the search list. A dry run tags `…-dry-run` and stops before the draft. Mac apps have no App Store Connect record, so Xcode Cloud is not a path for them.

## Steps

1. **Bump the version, by hand.** `CFBundleShortVersionString` and `CFBundleVersion` in the app's Info.plist, equal to each other; commit and push. The tag is `v<version>`; a mismatch makes the updater offer one version and install another. When the code is not in the config's `repo`, write `release-notes/<version>.md` too ([docs/config.md](docs/config.md#code-in-another-repository)).
2. **Preflight (script).** Refuses unless the tree is clean, HEAD is on `origin/<branch>`, the version files agree, and an existing tag points at HEAD.
3. **Secrets (script).** Reads the signing-key pin, `build_secrets` and the update-signing key from Infisical `prod` at build time, pinned so a build never falls back to dev keys. Prints names and short hashes, never values.
4. **Build, sign, notarize (script).** Archives Release for the Developer ID identity pinned by SHA-1, never the keychain's first hit. The DMG window (app left, Applications right) comes from `scripts/dmg-layout.py` through a pinned `dmgbuild`. Notarization reads `notarytool`'s JSON `status`, because the exit code lies; anything but `Accepted` is fatal. Then staples and validates the DMG.
5. **Sign the update after stapling (script).** Stapling changes the bytes, so only a signature made afterwards verifies. The private key is piped from Infisical (`--ed-key-file -`), never a keychain account, so no Mac needs the key and no default account hands over another product's key.
6. **Assert the artifact and draft (script).** `spctl -a -vvv -t install` must say `Notarized Developer ID`; `SUPublicEDKey` must not be empty or a placeholder; `forbidden_symbols` and `forbidden_assets` must be absent. Assets are named as the site's routes look them up (`<App>_<version>_universal.dmg` plus its `.sig`). `gh release create --draft`; a retry uses `upload --clobber` and refuses a published release, since a clobber swaps bytes under installed apps.
7. **Verify the draft, then publish.** Download the DMG on a Mac that never saw the app and open it: Gatekeeper's verdict on a quarantined copy is the one that counts. Confirm the DMG and `.sig` are attached, then `gh release edit <tag> --repo <repo> --draft=false`.
8. **Verify the published feed.** The download route answers a 302 to a `.dmg`, and the update feed called with an older version returns the new one with its signature (`curl -sS -o /dev/null -w '%{http_code} %{redirect_url}'`; print the status and file name, never the signed query). Done when both answer and a build one version behind sees the update.

## Sparkle on a coduo.co site

- **`generate_appcast` comes from the build.** The archive clones packages into `build/spm`, and the script takes `generate_appcast` from Sparkle's artifact there. `SPARKLE_BIN` or `PATH` overrides it.
- **The feed URL in the app is on www**: `SUFeedURL` = `https://www.coduo.co/<slug>/appcast.xml`. Bare `coduo.co` answers a 308, and a feed fetch that follows it is one more hop that can fail.
- **Never remove a feed route an installed app reads.** The URL baked into shipped builds is the update channel; renaming or deleting it silently stops updates for every installed copy. Keep the old path answering or redirecting for as long as any shipped build carries it.
- **Watch the feed URL.** On a product's first release, add `https://www.coduo.co/<slug>/appcast.xml` to a free uptime monitor with email alerts, because a broken feed fails silently.
- **Beta channel, same feed URL.** The feed also lists the newest non-draft prerelease above the latest release, tagged `<sparkle:channel>beta</sparkle:channel>`, and `download/update/<version>` serves it. To cut a beta, run the release script as usual and, at step 7, publish the draft as a prerelease: `gh release edit v<version> --repo <repo> --draft=false --prerelease`. A tester opts in with `defaults write <bundle id> BetaUpdates -bool true` and relaunches. That works only if the app's Sparkle updater delegate returns the beta channel from that key:

  ```swift
  func allowedChannels(for _: SPUUpdater) -> Set<String> {
      UserDefaults.standard.bool(forKey: "BetaUpdates") ? ["beta"] : []
  }
  ```
- **`coduo-mac-feeds` serves the feed for every slug it lists.** [feed-worker/](feed-worker/) is one Cloudflare Worker for every slug in `src/feeds.ts`, on routes `www.coduo.co/<slug>/appcast.xml` and `www.coduo.co/<slug>/download/update/*`, reading with `CODUO_RELEASE_READ_TOKEN` (Infisical `/products/mac-feeds`). It runs the site template's feed code, `src/sparkle-feed.ts`, so the two must stay byte-identical. To add a slug, add it to `src/feeds.ts` and `wrangler.jsonc`, `pnpm test`, `npx wrangler@latest deploy`. The Worker's exact routes outrank the site's `/<slug>/*` on purpose. Move a slug only once the product's site has its release token and serves the beta channel: deploy the site, then remove the slug from `src/feeds.ts` and its two routes from `wrangler.jsonc`, and redeploy `coduo-mac-feeds`.
- **A fix for a broken build ships as a critical update.** Mark it in the appcast item with `<sparkle:criticalUpdate/>` so Sparkle won't let users skip it, and set `sparkle:minimumAutoupdateVersion` only when older builds cannot update straight to the new one.

## Signing on any account

Any macOS account releases after `infisical login`, `gh auth login` and `brew install xcodegen gh infisical jq`. Nothing else is set up by hand.

- **Build keychain.** `scripts/build-keychain [<SHA-1>] <p12 secret> <password secret> <infisical flags>` creates `~/Library/Keychains/coduo-build.keychain-db` and its pass file (mode 600) on first run, unlocks it, puts it first in the user search list (login and others kept), and imports the identity from Infisical when the keychain lacks that SHA-1. It matches by SHA-1 only, because an older Developer ID certificate carries the same name. The keychain never auto-locks, and `~/Library/LaunchAgents/co.coduo.unlock-build-keychain.plist` unlocks it at login, so a build never raises a password dialog. A keychain its pass file no longer opens is moved aside as `*.bak-<timestamp>` and rebuilt; one that exists without its pass file is refused, since another project's certificates live there. With no SHA-1 it reads the fingerprint from the `.p12`: an iOS script passes only `APPLE_DISTRIBUTION_P12_B64 APPLE_DISTRIBUTION_P12_PASSWORD`.
- **App Store Connect API key, no Apple ID.** `ASC_KEY_ID`, `ASC_ISSUER_ID` and `ASC_KEY_P8` from the admin path sign xcodebuild's provisioning calls and `notarytool --key/--key-id/--issuer`. The `.p8` lives in a private temp folder for the run only.
- **Manual signing, Xcode's Apple IDs hidden.** Archive and export sign manually with the pinned SHA-1. Around those two calls the script hides Xcode's Apple ID list (stashed under `~/.cache/coduo-build`, restored on any exit, one signed build at a time) so xcodebuild uses the API key. A dead build's lock is taken over (pid gone, or no pid file after 10 seconds). If a killed build left the list hidden, the next run restores it and prints the `defaults write` that does it by hand.
- **Build secrets stay off the command line and out of the Depot log.** `build_secrets` go into a mode-600 xcconfig in the run's private temp folder and reach the archive through `-xcconfig`; only `build_settings` go on the command line. xcodebuild still prints the xcconfig's values, so `--ci` masks each one with `::add-mask::` before the archive, and xcodebuild runs without `INFISICAL_TOKEN` or `GH_TOKEN` in its environment.
- **Provisioning profile.** When `profile` is set and not installed, the script downloads it with `asc profiles download` into `~/Library/Developer/Xcode/UserData/Provisioning Profiles`; without `asc`, xcodebuild fetches it with the API key.
- **The `.p12` lives in the secret store.** The owner exports the identity once and stores it base64 with its password at the admin path. No Mac hands a `.p12` to another.

## The site's read token

The download route and feed read the private repo's Releases with `<APP>_RELEASE_READ_TOKEN` (a fine-grained token, `contents: read` on that one repo, nothing else) and `<APP>_RELEASE_REPOSITORY` (`owner/repo`). Both live in the secret store and reach the Worker or site through the deploy's env compose step, never a provider dashboard. A preview or staging deploy may hold the same read-only value as production. Missing, the route answers 503 (or 500) naming the missing key: set both in the store for every environment that serves downloads, redeploy that environment, repeat step 8.

A token cannot be minted by an agent. The owner creates it once and pipes it into the store.

## When a step fails

| Step | Failure | Do |
|---|---|---|
| 2 | tag already on another commit | move to a new version; never move a tag |
| 4 | identity not in keychain | list `security find-identity -v -p codesigning`, compare with the pinned SHA-1; check the `.p12` secrets at the admin path hold that certificate |
| 4 | notary `Invalid` | `notarytool log <id>`; fix the named binary (usually a nested helper without hardened runtime) and rebuild |
| 4 | notary hangs | Apple has no SLA; wait, then resubmit once |
| 5 | no signature in output | the key is missing or wrong at the product's secret-store path; fix before upload, a missing `.sig` breaks every installed app silently |
| 6 | several candidate files match a glob | delete leftovers from earlier builds; never take the first match |
| 6 | release already published | cut a new version instead |
| 8 | 503 from the route | the read token or repo is missing in that environment (above) |
| 8 | 204 or no update | asset name lacks the version/arch token the feed matches |
| cloud | Depot run never starts | the Depot GitHub app is not on the repo, or the workflow is not on the tagged commit |
| cloud | Infisical refused the OIDC login | the identity in `INFISICAL_IDENTITY_ID` does not trust this repo's `release-mac/depot/*` tags |

Every failure ends in a lesson: add the check to the script so the next release stops there, not after notarizing.

## Change the shared script

Edit `scripts/release-mac` and run `scripts/release-mac.test.sh`, which stubs every tool and runs the guards and whole dry runs in scratch repos. A fix to one app's release is a change here plus a new `skill_ref` in each app, never a local copy.
