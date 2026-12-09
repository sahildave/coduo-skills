# Porting an app to the shared release script

One lane per app. When the port is done, the app repo holds `release/mac.json` and a shim at `scripts/release-mac.sh`, and nothing else of the release. Stickies is the reference port: read its `release/mac.json`, `scripts/release-mac.sh` and `docs/release.md` before you start.

## 1. Read the old script

Open the app's `scripts/release-mac.sh` and note each value below. Every port so far differs from Stickies only in these.

| Old script | Config field |
|---|---|
| `SCHEME=` | `scheme` |
| `APP="$EXPORT/<name>.app"` | `name` |
| `REPO=` | `repo` |
| the `provisioningProfiles` entry in ExportOptions, if any | `bundle_id`, `profile` |
| `--path=/products/<x>` on `DEVELOPER_ID_G2_SHA1` | `infisical.product_path` |
| `--generate-notes` / `clean_notes` / `release-notes/<version>.md` | `notes`: `generated` / `bullets` / `file` |
| extra `KEY=value` after `CODE_SIGN_STYLE=Manual` | `build_settings`, or `build_secrets` when the value comes from Infisical (`<path>/<SECRET>`) |
| `nm … grep -i <x>`, `dialkit-release-check.sh` | `forbidden_symbols` |
| `assetutil … grep <x>` | `forbidden_assets` |
| `generate_appcast --account <x>` | nothing: the key moves to Infisical (step 3) |

When `profile` is absent, still set `bundle_id` from `project.yml` (the Release `PRODUCT_BUNDLE_IDENTIFIER`).

What the old scripts had that the shared one drops on purpose: a notary keychain profile (the App Store Connect API key replaces it), `scripts/release-keychain` (the script makes the build keychain itself), and Shareling's `staging` argument (only `--dry-run` and `--local` are accepted).

## 2. Write `release/mac.json`

Copy `skill_ref`, `skill_repo`, `infisical.domain`, `infisical.project_id` and the whole `signing` block from Stickies' `release/mac.json` unchanged. Fill the rest from step 1. The schema is [config.md](config.md).

Known values from the old scripts:

| App | `name` | `scheme` | `bundle_id` | `profile` | `notes` | `product_path` | Extra fields |
|---|---|---|---|---|---|---|---|
| Mac Notes | Mac Notes | MacNotes | co.coduo.mac-notes | Mac Notes Developer ID | generated | /products/mac-notes | none |
| Mico | Mico | StageManager | co.coduo.mico | none | bullets | /products/stage-manager | `build_settings` `STAGE_MANAGER_POSTHOG_HOST: https://eu.i.posthog.com`; `build_secrets` `STAGE_MANAGER_POSTHOG_KEY: /products/mico/NEXT_PUBLIC_POSTHOG_KEY` |
| Walkie Talkie | Walkie Talkie | WalkieTalkie | co.coduo.walkie-talkie | none | generated | /products/walkie-talkie | `forbidden_symbols: ["dialkit"]` |
| Shareling | Shareling | Shareling | co.coduo.shareling | Shareling Developer ID | file | /products/shareling | `build_settings` `SHARELING_POSTHOG_HOST: https://eu.i.posthog.com`; `build_secrets` `SHARELING_POSTHOG_KEY: /products/shareling/NEXT_PUBLIC_POSTHOG_KEY`; `forbidden_symbols: ["dialkit"]`; `forbidden_assets: ["DemoPreview"]` |

Gitsu is a Tauri app, not an XcodeGen one, and this script does not build it. Its lane ports only the signing: call `scripts/build-keychain <SHA-1> DEVELOPER_ID_G2_P12_B64 DEVELOPER_ID_G2_P12_PASSWORD <infisical flags for the admin path>` before its own build, and notarize with the API key. Everything else stays in its own release script.

## 3. Check the secrets, names only

List the names at the product path and at the admin path. Never print a value.

```bash
infisical export --domain <domain> --projectId <project_id> --env=prod --path=<product_path> --format=json | jq -r '.[].key'
```

The product path needs `DEVELOPER_ID_G2_SHA1` and `SPARKLE_ED_PRIVATE_KEY`, plus every secret named in `build_secrets`. If `SPARKLE_ED_PRIVATE_KEY` is missing, stop and hand the owner these steps, to run in their own Terminal on the Mac whose login keychain holds the key:

1. Run `generate_keys --account <the old script's --account value> -x sparkle.key`.
2. Run `infisical secrets set SPARKLE_ED_PRIVATE_KEY=@sparkle.key --domain <domain> --projectId <project_id> --env=prod --path=<product_path>`.
3. Run `rm sparkle.key`.

## 4. Replace the script with the shim

Copy `templates/release-mac.sh` from this skill over the app's `scripts/release-mac.sh`, byte for byte, and keep it executable. It refuses a `skill_ref` that is not a 40-hex SHA, shallow-fetches that commit into `~/.cache/coduo-release/<ref>`, and runs the script there once the copy's HEAD matches. `CODUO_RELEASE_MAC=<path to release-mac>` runs another copy instead and says so in one line.

## 5. Delete what the skill now covers

- `scripts/release-mac-guards.test.sh`, and Shareling's `scripts/release-mac-step5.test.sh`: the skill's `scripts/release-mac.test.sh` covers every case they did.
- `scripts/release-keychain`, where it exists.
- `scripts/dialkit-release-check.sh` only if `grep -rn dialkit-release-check` finds no other caller (a check list in `.afk-setup/config.yaml`, `project.yml`, a CI file).
- Every reference to the deleted files: `.afk-setup/config.yaml`, `AGENTS.md`, `README.md`, `docs/`.

Keep `build/` in `.gitignore`; the script writes `build/release` and `build/spm`.

## 6. Rewrite the app's release doc

Take Stickies' `docs/release.md` and change the app name, the repo and the secret paths. Setup per account is `infisical login`, `gh auth login`, and `brew install create-dmg xcodegen gh infisical jq`; nothing else.

## 7. Verify, and paste the output

1. Run the skill's test: `bash <skill>/scripts/release-mac.test.sh`. It ends `all guards hold`.
2. Run the app's `defaultChecks` from `.afk-setup/config.yaml`.
3. Commit and push the branch, then run `scripts/release-mac.sh --local --dry-run` from a clean tree. It builds, notarizes and signs the feed, then stops with `--dry-run: nothing published`. It never creates a release.

## 8. Opt into the cloud

The repo must be under the `Coduo-Studio` org, where Depot and the Infisical OIDC identity are set up.

1. Add `"cloud": {}` to `release/mac.json`.
2. Copy `templates/release-mac.yml` to `.github/workflows/release-mac.yml`.

Then hand the owner these one-time steps; an agent cannot do them:

1. Install Depot's GitHub app on the repo (Depot dashboard > GitHub > repository access).
2. In Infisical, let the OIDC machine identity trust the repo's release tags only: subject `repo:Coduo-Studio@310535505/<repo>@<repo id>:ref:refs/tags/release-mac/depot/*`, where `<repo id>` is `gh api repos/Coduo-Studio/<repo> --jq .id`. GitHub sends the owner and repo with their numeric ids, so a subject without them never matches. A wider subject lets any branch's workflow read the signing secrets. Set the repo variable `INFISICAL_IDENTITY_ID` to that identity: the workflow passes it to `infisical login`, and an unset one fails with `please provide machine-identity-id flag`.

Check with `scripts/release-mac.sh --dry-run`. It ends `--dry-run: nothing published` after the Depot run.
