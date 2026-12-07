---
name: coduo-testflight
description: |
  The one TestFlight path for Coduo's iOS apps and games (Flutter and SwiftUI). Builds
  and uploads in the cloud with no Mac needed to start it: Xcode Cloud first (the
  membership's 25 free compute hours a month), Depot's macOS runner past 23 of them,
  one build number sequence from the repo's version file. Also gives every app the
  same TestFlight groups and encryption answer. Use for "send <app> to TestFlight",
  "upload a build", setting up a new app or repo for cloud TestFlight builds, a failed
  Xcode Cloud or Depot TestFlight run, a renumbered build, a build stuck at "Missing
  Compliance", or a team member who can't see a build. Not for App Review submission.
---

# Coduo TestFlight

## Send a build

One command in the product repo sends a pushed commit to TestFlight:

```bash
scripts/testflight <app>            # Xcode Cloud, or Depot past 23 free hours
scripts/testflight <app> --depot    # force Depot's macOS runner
scripts/testflight <app> --local    # build on this Mac, with the full local check
```

It prints which path it took and why, then waits until App Store Connect has processed
the build. It runs from Linux too (a cloud agent session): the paths that start a cloud
build use only `git`, `asc`, `curl` and `jq`.

1. It refuses a dirty tree, a commit not on the remote, and a version already on
   TestFlight.
2. It adds up this month's Xcode Cloud minutes across every product on the team
   (`asc xcode-cloud products list`, then each product's build runs, finished minus
   started). The API has no usage figure, and the 25 hours are shared by every app on
   the team.
3. Under 23 hours (1,380 minutes): it pushes the tag `testflight/<app>/<version>` at the
   commit it checked, and runs the app's Xcode Cloud workflow `TestFlight` on that tag
   with `asc xcode-cloud run ... --wait`.
4. Over 23 hours, or `--depot`: it pushes `testflight/depot/<app>/<version>`, which
   starts `.github/workflows/testflight.yml` on `runs-on: depot-macos-26`. It finds the
   run by tag and commit sha, never by workflow file (GitHub resolves a workflow file
   only once it is on the default branch) and never by tag alone (a re-pushed tag still
   lists the old run).
5. Both cloud paths end in `scripts/testflight-ci`, which signs, exports and uploads.
   They skip the repo's full check, because the Linux CI job already ran on the commit.

## One build number sequence

Every upload, from any path, carries the build number from the repo's version source:
`version: x.y.z+N` in `pubspec.yaml` for Flutter, `CURRENT_PROJECT_VERSION` for SwiftUI.
Bump it in the commit that ships.

Xcode Cloud's own TestFlight distribution renumbers each build from its run counter, and
its "next build number" is set only by hand in App Store Connect. So:

- The Xcode Cloud workflow only archives. It has no distribution step.
- `ci_post_xcodebuild.sh` runs `scripts/testflight-ci <app> "$CI_ARCHIVE_PATH"`.
- `testflight-ci` refuses an archive whose `CFBundleVersion` differs from the version
  source, then exports with `manageAppVersionAndBuildNumber` false and uploads with `asc`.

## Files a repo carries

| File | Job |
|---|---|
| `scripts/testflight` | Picks the path, pushes the tag, waits for processing |
| `scripts/testflight-ci` | On a CI Mac: throwaway keychain with the distribution certificate, archive if none was given, check the build number, export, upload |
| `scripts/xcode-cloud` | Xcode Cloud hooks. Post-clone installs the toolchain (Flutter: clone the pinned version, `flutter build ios --config-only --release`). Post-xcodebuild logs in to the secrets store and calls `testflight-ci` |
| `factory/xcode_cloud/ci_scripts/` | The two one-line hooks. Each app copies the folder as its `ci_scripts` beside the Xcode project. They name the app from their own folder, so a new app needs no edits. A repo check fails when a copy differs |
| `.github/workflows/testflight.yml` | The Depot job: checkout, select the newest non-beta Xcode, toolchain, secrets login by OIDC, `testflight-ci` |

Keep the shared hook folder outside any path pattern the repo uses to find apps (`*/ios`
would count it as an app).

## Set up a new repo

The reference implementation is `Coduo-Studio/coduo-games` (Flutter). Copy these files
from it and change only what the table says:

| Copy | Change per repo |
|---|---|
| `scripts/testflight` | How it finds an app (`<app>/pubspec.yaml`, `<app>/stores.env` with `ASC_APP_ID`), the version source, and the Actions URL it prints without `gh` |
| `scripts/testflight-ci` | The version source, and the workspace and scheme (`<app>/ios/Runner.xcworkspace`, `Runner`) |
| `scripts/xcode-cloud` | The post-clone toolchain steps (SwiftUI needs none beyond resolving packages) |
| `scripts/xcodebuild-signed`, `scripts/infisical-login`, `scripts/asc` | The Infisical domain, and the path that holds the API key and certificate (`/admin`) |
| `factory/xcode_cloud/ci_scripts/` | Nothing. Copy it to each app's `ci_scripts` beside the Xcode project, and add a repo check that each copy matches |
| `.github/workflows/testflight.yml` | The toolchain step, and the repo variable `INFISICAL_IDENTITY_ID` |

Then follow "Set up a team" below for anything the team does not have yet.

## Set up a new app

1. Open the app's workspace in Xcode once: Integrate > Create Workflow, accept the
   defaults, and close the sheet without starting a build. The API cannot create an
   Xcode Cloud product.
2. Run `scripts/testflight <app>`. On the first run it turns the workflow Xcode made into
   `TestFlight` in place: enabled, archive only, no distribution, manual start on a branch
   or tag, no start condition on `main` (or every merge burns free hours), Xcode "Latest
   Release". Editing in place keeps environment variables; recreating the workflow loses
   them.
3. In App Store Connect, open the app > Xcode Cloud > Manage Workflows > TestFlight >
   Environment. Add the secrets-store client ID, then the client secret with Secret
   ticked. The API does not expose workflow environment variables.
4. Give the app the standard TestFlight setup (next section).

## The TestFlight standard

`scripts/testflight-setup` (next to this file) applies it to one app. It only adds what is
missing, so it is safe to run again after every upload.

- One internal group per app, named `Internal`, with access to all builds and feedback on.
  TestFlight groups belong to one app: a new app needs its own.
- Every App Store Connect user is a tester in that group. Internal testers get each build
  as soon as it finishes processing, with no Beta App Review.
- No external groups or public links unless the owner asks for one.
- Every app declares no non-exempt encryption (it uses HTTPS only): the iOS and macOS
  `Info.plist` set `ITSAppUsesNonExemptEncryption` to `<false/>`. Without it each build waits
  at "Missing Compliance" until someone answers by hand. The script answers it for any build
  already stuck there.

```bash
~/.agents/skills/coduo-testflight/scripts/testflight-setup <app id>
ASC=scripts/asc ~/.agents/skills/coduo-testflight/scripts/testflight-setup <app id>
```

The app id is the number in the App Store Connect URL (`asc apps list` prints it). `asc`
must already be signed in; pass a signing-in wrapper as `ASC`. A new team member: add them
as an App Store Connect user first, then run the script for each app.

## Set up a team (once)

- **No secrets in GitHub or Depot.** The Depot job logs in to Infisical with GitHub's OIDC
  token (`permissions: id-token: write`, audience = the Infisical domain) as a machine
  identity whose id sits in a repo variable. GitHub may issue the immutable subject
  format, `repo:<Owner>@<owner-id>/<repo>@<repo-id>:...`: read the repo's OIDC
  customization from the API and write the identity's subject pattern to match it.
- **Xcode Cloud has no OIDC,** so each workflow holds a universal-auth client of a
  read-only identity and fetches everything else at run time: the App Store Connect API
  key, and the distribution certificate as a base64 p12 with its password.
- **Depot's GitHub Actions runners** are a separate integration from Depot CI. Install
  Depot's GitHub App on the org and turn macOS on, or `depot-macos-26` jobs stay queued
  with no error.

## Costs (as of 2026-12-07)

- Xcode Cloud: 25 compute hours a month per team, no rollover. A Flutter archive takes
  about 8 minutes.
- Depot `depot-macos-26`: $0.08 a minute, about 5 minutes a build. Depot reports each
  macOS second as 20 billable seconds. Read real use with an organization token:
  `depot usage breakdown --product github-actions --group-by job --start <t> --end <t>`.

## Known failures (as of 2026-12-07)

| Symptom | Cause | Fix |
|---|---|---|
| A CI step exits 1 with no message | `read -r -a x < <(cmd)` returns 1 at end of input without a newline, and `set -e` exits | Add `\|\| (( ${#x[@]} ))` after the read, and `trap 'echo "line $LINENO failed: $BASH_COMMAND" >&2' ERR` to CI scripts |
| "Runner has conflicting provisioning settings" | `CODE_SIGN_IDENTITY="Apple Distribution"` on an automatically signed archive | Archive with automatic signing, `-allowProvisioningUpdates` and the API key; the export signs for distribution |
| ITMS-90725 email after a Depot upload | On 2026-12-07 `depot-macos-26` stopped at Xcode 26.6, which ships the iOS 26.5 SDK | Accepted until April 2027, and the job warns. Xcode Cloud builds with Latest Release (27.2 on that date) |
| The TestFlight build number is the Xcode Cloud run count | The workflow has a TestFlight distribution step | Remove it; upload from `ci_post_xcodebuild.sh` |
| The script says no Depot run started, but one did | HEAD moved between the check and the tag push | Tag the sha the script checked, never `HEAD` at push time |
