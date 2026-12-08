---
name: coduo-release-mac-app
description: "Release a Mac app that is sold from its own site: bump the version, build, sign, notarize, publish to a private GitHub Release and verify the update feed, from one local command. Use when asked to cut, ship or retry a Mac release, to set up a repo's release script, to fix a failed notarization or a missing update, or to give a site's download route and update feed their release-read token."
disable-model-invocation: false
---

# Release a Mac app, fast and repeatable

A release is cut **locally**, by one script, from a pushed commit. A private GitHub Release is the artifact store; the product's site serves the download and the update feed from it with a read-only token. No CI release workflow: a macOS runner costs more than the Mac in front of you, and the signing identity already lives in its keychain.

Read the project's release script and `AGENTS.md` first; they bind every `<name>` below. Everything project-specific (repo, tag format, signing identity name, notary profile, secret names) sits in that script's header or in one small `release.env.example`. Never hard-code a team id, token or path into this skill's output.

## Steps

1. **Preflight, on a clean pushed tree.** Done when all hold: `git status` is empty, HEAD is on `origin/<branch>`, every version-carrying file shows the same version, and the tag, if it exists, points at HEAD. A script that cannot say these four things is the first thing to fix.
2. **Secrets from the secret store, names only.** Pin the production environment in the script (`INFISICAL_ENV=prod` or the project's equivalent); a build that falls back to a dev environment ships dev keys and nothing says so. Read the signing-key pin, the analytics key and the update-signing key from the store at build time. Print names and short hashes, never values. Done when the script prints which environment it pinned.
3. **Bump the version.** One command edits every version file together (the project's `release:prepare` or equivalent), commits, and pushes. The tag must equal the version files; a mismatch makes the updater offer one version and install another.
4. **Build and sign.** Archive Release for the Developer ID identity, pinned by SHA-1 from the secret store and matched against the keychain, never the keychain's own first hit. Done when `codesign -dvv` on the exported app shows the Developer ID authority and a secure `Timestamp=`.
5. **Notarize and staple the DMG.** `notarytool submit --wait --output-format json`, then read the JSON `status`; the exit code lies. Anything but `Accepted` is fatal. Then `stapler staple` and `stapler validate` the DMG (the bundler only staples the app).
6. **Update signature after stapling.** Sign the stapled DMG (Sparkle's `generate_appcast` / `sign_update`, or the Tauri minisign `.sig`). Stapling changes the bytes, so an earlier signature never verifies. Pipe the product's private key from the secret store (`<store get> SPARKLE_ED_PRIVATE_KEY | generate_appcast --ed-key-file - …`), never a keychain account: no Mac then needs the key, and no default account can hand over another product's key.
7. **Assert the artifact, not the build.** `spctl -a -vvv -t install` must say `Notarized Developer ID`; the update-signing public key in the app must not be empty or a placeholder; no debug-only package or asset may ship (grep symbols and `Assets.car`). Done when every check prints its result.
8. **Publish as a draft.** Name assets exactly as the site's download route and feed look them up (a name carrying version and arch, e.g. `<App>_<version>_universal.dmg` plus its `.sig`). `gh release create --draft`; on retry `gh release upload --clobber`, and refuse when the release is already published, since a clobber swaps bytes under installed apps.
9. **Verify the draft, then publish.** Download the DMG on a Mac that never saw the app and open it: Gatekeeper's verdict on a quarantined copy is the one that counts. Confirm the DMG and `.sig` are attached, then `gh release edit <tag> --draft=false`.
10. **Verify the published feed.** From the site, the download route answers a 302 to a `.dmg`, and the update feed called with an older version returns the new one with its signature (`curl -sS -o /dev/null -w '%{http_code} %{redirect_url}'`, print the status and file name, never the signed query). Done when both answer and a build one version behind sees the update.

## Sparkle on a coduo.co site

- **`SPARKLE_BIN`** points the release script at the folder holding `generate_appcast` and `sign_update` when they are not on `PATH` (Mico's `scripts/release-mac.sh`; Sparkle's SPM checkout keeps them under `SourcePackages/artifacts/sparkle/Sparkle/bin`). The script dies naming the variable, not after notarizing.
- **The feed URL in the app is on www**: `SUFeedURL` = `https://www.coduo.co/<slug>/appcast.xml`. Bare `coduo.co` answers a 308, and a feed fetch that follows it is one more hop that can fail.
- **Never remove a feed route an installed app reads.** The URL baked into shipped builds is the update channel; delete or rename the route (a product renamed, a site moved from Vercel to a Worker) and every installed copy stops seeing updates, silently. Keep the old path answering, or redirect it to the new feed, for as long as any shipped build carries it.
- **Watch the feed URL.** On a product's first release, add `https://www.coduo.co/<slug>/appcast.xml` to a free uptime monitor with email alerts. That one URL exercises Vercel, the release-read token and GitHub, and a broken feed fails silently.
- **A fix for a broken build ships as a critical update.** Mark it in the appcast item with `<sparkle:criticalUpdate/>` so Sparkle won't let users skip it, and set `sparkle:minimumAutoupdateVersion` only when older builds cannot update straight to the new one.

## Signing from a second account

An account whose login keychain is locked to agents signs from a build keychain, `~/Library/Keychains/coduo-build.keychain-db`, with its password in `~/Library/Keychains/coduo-build.pass` (mode 600). One build keychain serves every product on that account.

- **The release script unlocks it.** When both files exist, `security unlock-keychain -p "$(cat <pass>)" <keychain>` runs before any signing step, and the script dies naming `scripts/release-keychain` if it fails.
- **`scripts/release-keychain [<identity.p12>]` sets it up, once per account, in that account's own Terminal.** It creates the keychain and pass file if absent, puts the keychain first in the user search list, imports the `.p12` unless the keychain already holds the Developer ID Application identity, sets the key partition list for `codesign`, and stores the product's notary profile there (`notarytool store-credentials <profile> --keychain <keychain>`), then checks it with `notarytool history`. It refuses a build keychain that exists without its pass file, since another project's certificates live there.
- **The `.p12` is a hand-off, not a store.** The owner exports the identity from the Mac that holds it, the second account imports it, and the file is deleted. Its password travels outside chat.

## The site's read token

The download route and feed read the private repo's Releases with `<APP>_RELEASE_READ_TOKEN` (a fine-grained token, `contents: read` on that one repo, nothing else) and `<APP>_RELEASE_REPOSITORY` (`owner/repo`). Both live in the secret store and reach the Worker or site through the deploy's env compose step, never a provider dashboard. A preview or staging deploy may hold the same read-only value as production. Missing, the route answers 503 (or 500) naming the missing key: set both in the store for every environment that serves downloads, redeploy that environment, repeat step 10.

A token cannot be minted by an agent. The owner creates it once and pipes it into the store.

## When a step fails

| Step | Failure | Do |
|---|---|---|
| 1 | tag already on another commit | move to a new version; never move a tag |
| 4 | identity not in keychain | list `security find-identity -v -p codesigning`, compare with the pinned SHA-1; on a second account, run `scripts/release-keychain` |
| 5 | notary `Invalid` | `notarytool log <id>`; fix the named binary (usually a nested helper without hardened runtime) and rebuild |
| 5 | notary hangs | Apple has no SLA; wait, then resubmit once |
| 6 | no signature in output | the key is missing or wrong at the product's secret-store path; fix before upload, a missing `.sig` breaks every installed app silently |
| 8 | several candidate files match a glob | delete leftovers from earlier builds; never take the first match |
| 8 | release already published | cut a new version instead |
| 10 | 503 from the route | the read token or repo is missing in that environment (above) |
| 10 | 204 or no update | asset name lacks the version/arch token the feed matches |

Every failure ends in a lesson: add the check to the script so the next release stops there, not after notarizing.

## Make it one command

If the project has no single script, write one that is steps 1 to 8 in order, takes the version as its only argument, has a `--dry-run` that stops before step 8, and dies on the first failed assertion with the fix in the message. Keep it one file. Repeat releases then cost one command plus steps 9 and 10.
