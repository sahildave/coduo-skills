#!/usr/bin/env bash
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$HERE/release-mac"
SHIM="$HERE/../templates/release-mac.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
FAILS=0
G2=95383869AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
OLD=11111111BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB

fail() {
  echo "FAIL $*"
  FAILS=$((FAILS + 1))
}

check() {
  local name="$1" want="$2"
  shift 2
  local got
  (
    set -euo pipefail
    die() {
      echo "die: $*" >&2
      exit 1
    }
    export ROOT="$TMP/work" REPO="o/app" NAME="App" NOTES_MODE="${NOTES_MODE:-generated}"
    export PATH="$TMP/bin:$PATH"
    source "$SCRIPT"
    "$@"
  ) >"$TMP/check.out" 2>&1 && got=pass || got=die
  if [ "$got" = "$want" ]; then echo "ok   $name ($got)"; else fail "$name: wanted $want, got $got: $(tail -1 "$TMP/check.out")"; fi
}

mkdir "$TMP/bin"
cat >"$TMP/bin/gh" <<'STUB'
#!/usr/bin/env bash
echo "gh $*" >>"$GH_LOG"
if [ "$1 $2" = "release view" ]; then
  [ "$GH_DRAFT" = missing ] && { echo "release not found" >&2; exit 1; }
  [ "$GH_DRAFT" = error ] && { echo "non-200 OK status code: 401 Unauthorized" >&2; exit 1; }
  echo "$GH_DRAFT $GH_TARGET"
fi
[ "$1 $2" = "release list" ] && echo v0.9.0
if [ "$1" = api ]; then
  printf '%s\n' "## What's Changed" '### Improved' '* Faster switching by @a in https://github.com/o/r/pull/1' '' '**Full Changelog**: https://x'
fi
exit 0
STUB
chmod +x "$TMP/bin/gh"
export GH_LOG="$TMP/gh.log"

git init -q --bare "$TMP/origin.git"
git clone -q "$TMP/origin.git" "$TMP/work" 2>/dev/null
git -C "$TMP/work" -c user.name=t -c user.email=t@t commit -q --allow-empty -m one
git -C "$TMP/work" push -q origin HEAD 2>/dev/null

check "clean pushed tree passes" pass require_clean_pushed_tree
echo x >"$TMP/work/dirty.txt"
check "dirty tree is refused" die require_clean_pushed_tree
rm "$TMP/work/dirty.txt"
git -C "$TMP/work" -c user.name=t -c user.email=t@t commit -q --allow-empty -m unpushed
check "unpushed HEAD is refused" die require_clean_pushed_tree

git -C "$TMP/work" tag v1.0.0
git -C "$TMP/work" -c user.name=t -c user.email=t@t tag -a v1.0.1 -m annotated
git -C "$TMP/work" push -q origin v1.0.0 v1.0.1
check "tag at HEAD passes" pass require_tag_at_head v1.0.0
check "annotated tag at HEAD passes" pass require_tag_at_head v1.0.1
check "absent tag passes" pass require_tag_at_head v9.9.9
git -C "$TMP/work" -c user.name=t -c user.email=t@t commit -q --allow-empty -m two
check "tag on another commit is refused" die require_tag_at_head v1.0.0
git -C "$TMP/work" tag v2.0.0
git -C "$TMP/origin.git" tag v2.0.0 v1.0.0
git -C "$TMP/work" fetch origin --quiet
check "tag moved on origin is refused" die require_tag_at_head v2.0.0

GH_TARGET="$(git -C "$TMP/work" rev-parse HEAD)"
export GH_TARGET
: >"$GH_LOG"
GH_DRAFT=missing check "first run creates a draft" pass publish_draft v1.0.0 a.dmg a.sig
grep -q 'release create .*--draft .*--generate-notes --notes-start-tag v0.9.0' "$GH_LOG" || fail "no draft create call with generated notes"
: >"$GH_LOG"
GH_DRAFT=missing NOTES_MODE=bullets check "bullets notes draft" pass publish_draft v1.0.0 a.dmg a.sig
grep -q -- '--notes ## Improved' "$GH_LOG" && grep -q -- '- Faster switching$' "$GH_LOG" || fail "bullets notes are not one bare bullet per PR title"
: >"$GH_LOG"
GH_DRAFT=missing NOTES_MODE=file check "file notes draft" pass publish_draft v1.0.0 a.dmg a.sig
grep -q -- '--notes-file .*/release-notes/1.0.0.md' "$GH_LOG" || fail "file notes are not release-notes/<version>.md"
: >"$GH_LOG"
GH_DRAFT=true check "retry uploads into the draft" pass publish_draft v1.0.0 a.dmg a.sig
grep -q 'release upload .*--clobber' "$GH_LOG" || fail "no clobber upload"
: >"$GH_LOG"
GH_DRAFT=false check "published release is refused" die publish_draft v1.0.0 a.dmg a.sig
grep -q 'release upload\|release create' "$GH_LOG" && fail "published release was touched"
: >"$GH_LOG"
GH_DRAFT=true GH_TARGET=0000000 check "retry from another commit is refused" die publish_draft v1.0.0 a.dmg a.sig
grep -q 'release upload\|release create' "$GH_LOG" && fail "another commit's draft was touched"
: >"$GH_LOG"
GH_DRAFT=error check "gh failure stops" die publish_draft v1.0.0 a.dmg a.sig
grep -q 'release upload\|release create' "$GH_LOG" && fail "gh failure went on to write a release"

export TOOL_LOG="$TMP/tools.log"
printf '#!/usr/bin/env bash\n' >"$TMP/bin/xcodegen"
cat >"$TMP/bin/asc" <<'STUB'
#!/usr/bin/env bash
echo "asc $*" >>"$TOOL_LOG"
case "$1 $2 $3" in
  "xcode-cloud products list") echo '{"data":[{"id":"p1"},{"id":"p2"}]}' ;;
  "xcode-cloud products build-runs")
    start="$(date -u +%Y-%m-01T01:00:00Z)"
    end="$(date -u -j -v+"${ASC_MINUTES:-0}"M -f %Y-%m-%dT%H:%M:%SZ "$start" +%Y-%m-%dT%H:%M:%S.000Z)"
    printf '{"data":[{"attributes":{"startedDate":"%s","finishedDate":"%s"}},{"attributes":{"startedDate":"2000-01-01T00:00:00Z","finishedDate":"2000-01-09T00:00:00Z"}}]}\n' "$start" "$end" ;;
esac
STUB
printf '#!/usr/bin/env bash\ntouch "${@: -2:1}"\n' >"$TMP/bin/create-dmg"
printf '#!/usr/bin/env bash\nyes "0000 T _other_symbol" | head -n 100000\necho "${NM_SYMBOLS:-}"\n' >"$TMP/bin/nm"
cat >"$TMP/bin/xcrun" <<'STUB'
#!/usr/bin/env bash
echo "xcrun $*" >>"$TOOL_LOG"
case "$1 $2" in
  "notarytool submit")
    while [ $# -gt 0 ]; do
      [ "$1" = --key ] && { grep -q "PRIVATE KEY" "$2" && [ "$(stat -f %Lp "$2")" = 600 ] && echo "key file private: $2" >>"$TOOL_LOG"; }
      shift
    done
    echo "{\"id\":\"stub-id\",\"status\":\"${NOTARY_STATUS:-Accepted}\"}" ;;
  "assetutil --info") yes "Name: AppIcon" | head -n 100000; echo "${ASSETS:-}" ;;
esac
exit 0
STUB
cat >"$TMP/bin/infisical" <<'STUB'
#!/usr/bin/env bash
echo "infisical $*" >>"$TOOL_LOG"
[ "$1" = login ] && { echo stub-machine-token; exit 0; }
if [ "$1" = run ]; then name="${*: -1}"; else name="$3"; fi
case " ${STUB_MISSING:-} " in *" $name "*) exit 1 ;; esac
case "$name" in
  DEVELOPER_ID_G2_SHA1) echo "${STUB_PIN:-95383869aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa}" ;;
  SPARKLE_ED_PRIVATE_KEY) echo stub-ed-key ;;
  NEXT_PUBLIC_POSTHOG_KEY) case "$*" in *--path=/products/other*) echo phc_stub ;; *) exit 1 ;; esac ;;
  ASC_KEY_P8) printf -- '-----BEGIN PRIVATE KEY-----\nstub\n-----END PRIVATE KEY-----\n' ;;
  ASC_KEY_ID) echo STUBKEYID ;;
  ASC_ISSUER_ID) echo stub-issuer ;;
  DEVELOPER_ID_G2_P12_B64) echo cDEy ;;
  DEVELOPER_ID_G2_P12_PASSWORD) echo stub-pw ;;
  MAC_RELEASE_GITHUB_TOKEN) echo stub-gh-token ;;
  *) exit 1 ;;
esac
STUB
cat >"$TMP/bin/security" <<STUB
#!/usr/bin/env bash
echo "security \$*" >>"\$TOOL_LOG"
case "\$1" in
  find-identity)
    echo "  1) $OLD \"Developer ID Application: Studio (TEAM)\""
    if [ "\${STUB_HAS_ID:-1}" = 1 ] || [ -f "\$HOME/imported" ]; then
      echo "  2) $G2 \"Developer ID Application: Studio (TEAM)\""
    fi ;;
  import) [ "\$(cat "\$2")" = p12 ] && touch "\$HOME/imported" ;;
  create-keychain) touch "\${@: -1}" ;;
  list-keychains) [ "\$*" = "list-keychains -d user" ] && echo '    "/Library/Keychains/Other.keychain-db"' ;;
esac
exit 0
STUB
cat >"$TMP/bin/codesign" <<'STUB'
#!/usr/bin/env bash
for a in "$@"; do case "$a" in --extract-certificates=*) touch "${a#*=}0" ;; esac; done
STUB
cat >"$TMP/bin/openssl" <<'STUB'
#!/usr/bin/env bash
case "$1" in
  rand) echo stub-keychain-pass ;;
  x509) echo "sha1 Fingerprint=$(sed 's/../&:/g; s/:$//' <<<"${STUB_SIGNER:-95383869AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA}")" ;;
esac
STUB
cat >"$TMP/bin/generate_appcast" <<'STUB'
#!/usr/bin/env bash
[ "$(cat)" = stub-ed-key ] && echo '<enclosure sparkle:edSignature="sig" length="1"/>' >"$4"
exit 0
STUB
cat >"$TMP/bin/xcodebuild" <<'STUB'
#!/usr/bin/env bash
echo "xcodebuild $*" >>"$TOOL_LOG"
[ -f "$DEFAULTS_STORE" ] || echo "xcodebuild ran with the Xcode accounts hidden" >>"$TOOL_LOG"
[ "$XCODEBUILD_FAIL" = "$1" ] && exit 65
case "$*" in
  *-showBuildSettings*) echo "    INFOPLIST_FILE = Info.plist" ;;
  *-exportArchive*)
    while [ $# -gt 0 ]; do
      [ "$1" = -exportOptionsPlist ] && cp "$2" "$TMP_EXPORT_OPTIONS"
      [ "$1" = -exportPath ] && mkdir -p "$2" && cp -R "$STUB_APP" "$2/"
      shift
    done ;;
esac
STUB
XCODE_ACCOUNTS='( { identifier = stub-apple-id; } )'
export XCODE_ACCOUNTS DEFAULTS_STORE="$TMP/xcode-accounts" TMP_EXPORT_OPTIONS="$TMP/ExportOptions.plist"
cat >"$TMP/bin/defaults" <<'STUB'
#!/usr/bin/env bash
echo "defaults $*" >>"$TOOL_LOG"
[ "$2" = com.apple.dt.Xcode ] || exit 1
case "$1" in
  read) [ -f "$DEFAULTS_STORE" ] && cat "$DEFAULTS_STORE" ;;
  export) cp "$DEFAULTS_STORE" "$3" ;;
  delete) rm "$DEFAULTS_STORE" ;;
  write) printf '%s' "$4" >"$DEFAULTS_STORE" ;;
  *) exit 1 ;;
esac
STUB
cat >"$TMP/bin/plutil" <<'STUB'
#!/usr/bin/env bash
[ "$1 $3" = "-extract xml1" ] && [ "$4" = -o ] && cp "$6" "$5"
STUB
cat >"$TMP/bin/spctl" <<'STUB'
#!/usr/bin/env bash
[ "$SPCTL" = rejected ] && { echo rejected; exit 3; }
echo 'source=Notarized Developer ID'
[ "$SPCTL" = sigpipe ] && sleep 0.2
echo 'origin=Developer ID Application'
STUB
chmod +x "$TMP"/bin/*

export STUB_APP="$TMP/Walkie Talkie.app" SPCTL=ok XCODEBUILD_FAIL=none
mkdir -p "$STUB_APP/Contents/MacOS" "$STUB_APP/Contents/Resources"
git init -q --bare "$TMP/rel-origin.git"
git clone -q "$TMP/rel-origin.git" "$TMP/rel" 2>/dev/null
mkdir -p "$TMP/rel/scripts" "$TMP/rel/release"
cat >"$TMP/rel/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>SUPublicEDKey</key><string>real-key</string>
<key>CFBundleShortVersionString</key><string>1.2.3</string>
<key>CFBundleVersion</key><string>1.2.3</string>
<key>CFBundleExecutable</key><string>WalkieTalkie</string>
</dict></plist>
PLIST
cp "$TMP/rel/Info.plist" "$STUB_APP/Contents/Info.plist"
cat >"$TMP/rel/release/mac.json" <<'JSON'
{
  "skill_ref": "unused",
  "name": "Walkie Talkie",
  "scheme": "WalkieTalkie",
  "repo": "o/walkie-talkie",
  "bundle_id": "co.example.walkie",
  "profile": "Walkie Developer ID",
  "infisical": { "domain": "https://eu.example", "project_id": "proj", "product_path": "/products/walkie" },
  "signing": { "team_id": "TEAM", "sha1_prefix": "95383869" },
  "build_settings": { "WALKIE_POSTHOG_HOST": "https://eu.i.posthog.com" },
  "build_secrets": { "WALKIE_POSTHOG_KEY": "/products/other/NEXT_PUBLIC_POSTHOG_KEY" },
  "forbidden_symbols": ["dialkit"],
  "forbidden_assets": ["DemoPreview"]
}
JSON
printf 'build\n' >"$TMP/rel/.gitignore"
git -C "$TMP/rel" add -A
git -C "$TMP/rel" -c user.name=t -c user.email=t@t commit -q -m rel
git -C "$TMP/rel" push -q origin HEAD 2>/dev/null

dry_run() {
  local out code home="${STUB_HOME:-$(mktemp -d "$TMP/home.XXXX")}"
  mkdir -p "$home/Library/Keychains"
  : >"$GH_LOG"
  : >"$TOOL_LOG"
  printf '%s' "$XCODE_ACCOUNTS" >"$DEFAULTS_STORE"
  out="$(cd "$TMP/rel" && HOME="$home" TMPDIR="$TMP/secrets" PATH="$TMP/bin:$PATH" bash "$SCRIPT" ${DRY_ARGS:-} --dry-run 2>&1)"
  code=$?
  if [ "$code" = "$2" ] && grep -qF -- "$3" <<<"$out"; then
    echo "ok   $1 (exit $code)"
  else
    fail "$1: wanted exit $2 and '$3', got exit $code: $(tail -1 <<<"$out")"
  fi
  grep -q 'release upload\|release create' "$GH_LOG" && fail "$1 wrote a release"
  [ "$(cat "$DEFAULTS_STORE" 2>/dev/null)" = "$XCODE_ACCOUNTS" ] && [ ! -e "$home/.cache/coduo-build/xcode-accounts.plist" ] \
    && [ ! -e "$home/.cache/coduo-build/xcode-accounts.lock" ] \
    || fail "$1 left the Xcode account list hidden or the lock held"
}
mkdir -p "$TMP/secrets"
logged() { grep -qE -- "$2" "$TOOL_LOG" || fail "$1"; }
no_secrets_left() { [ -z "$(ls -A "$TMP/secrets")" ] || fail "secrets left behind: $(ls -A "$TMP/secrets")"; }

if grep -nE -- "--keychain-""profile|--no""tarize|--ac""count" "$SCRIPT"; then
  fail "the script notarizes or signs the feed through a keychain account"
else
  echo "ok   notarizes with the API key, signs the feed from Infisical"
fi

GH_DRAFT=missing dry_run "dry run with no release finishes" 0 "nothing published"
logged "notarytool got the API key" 'xcrun notarytool submit .*/WalkieTalkie_1\.2\.3_universal\.dmg --key [^ ]+ --key-id STUBKEYID --issuer stub-issuer --wait'
logged "the .p8 was private while notarytool read it" 'key file private: '
logged "the DMG was stapled" 'xcrun stapler staple .*_universal\.dmg'
logged "archive got the API key" 'xcodebuild archive -allowProvisioningUpdates -authenticationKeyPath [^ ]+ -authenticationKeyID STUBKEYID -authenticationKeyIssuerID stub-issuer'
logged "archive signs with the pinned SHA-1" "xcodebuild archive .*CODE_SIGN_IDENTITY=$G2 CODE_SIGN_STYLE=Manual"
logged "archive got the build settings and the secret one from its own path" 'xcodebuild archive .*WALKIE_POSTHOG_HOST=https://eu.i.posthog.com WALKIE_POSTHOG_KEY=phc_stub'
logged "the signed xcodebuild ran with the Xcode accounts hidden" 'xcodebuild ran with the Xcode accounts hidden'
logged "export got the API key" 'xcodebuild -exportArchive -allowProvisioningUpdates -authenticationKeyPath [^ ]+ -authenticationKeyID STUBKEYID'
logged "a missing profile is fetched with asc" 'asc profiles download --all --name Walkie Developer ID --output-dir .*/Provisioning Profiles'
grep -q '<key>co.example.walkie</key>' "$TMP_EXPORT_OPTIONS" && grep -q '<string>Walkie Developer ID</string>' "$TMP_EXPORT_OPTIONS" \
  && grep -q "<string>$G2</string>" "$TMP_EXPORT_OPTIONS" || fail "ExportOptions lacks the profile or the pinned SHA-1"
no_secrets_left

GH_DRAFT=missing STUB_HAS_ID=0 dry_run "a new account imports the identity" 0 "nothing published"
logged "a new account gets a build keychain" 'security create-keychain -p [^ ]+ .*/coduo-build\.keychain-db'
logged "the build keychain goes first, login and the others kept" 'security list-keychains -d user -s .*/coduo-build\.keychain-db .*/login\.keychain-db /Library/Keychains/Other\.keychain-db$'
logged "an older identity with the same name does not stop the import" 'security import .*/identity\.p12 -k .*/coduo-build\.keychain-db -P stub-pw'
no_secrets_left
GH_DRAFT=missing STUB_HAS_ID=0 STUB_MISSING="DEVELOPER_ID_G2_P12_B64" dry_run "no identity and no .p12 in Infisical stops" 1 "DEVELOPER_ID_G2_P12_B64 or DEVELOPER_ID_G2_P12_PASSWORD is missing"
GH_DRAFT=missing STUB_MISSING="ASC_KEY_P8" dry_run "no API key in Infisical stops" 1 "ASC_KEY_ID, ASC_ISSUER_ID or ASC_KEY_P8 is missing"
GH_DRAFT=missing STUB_MISSING="NEXT_PUBLIC_POSTHOG_KEY" dry_run "a missing build secret stops" 1 "NEXT_PUBLIC_POSTHOG_KEY is missing from Infisical prod /products/other"
GH_DRAFT=missing STUB_PIN="$OLD" dry_run "a pin without the identity's prefix stops" 1 "not the pinned identity"
GH_DRAFT=missing STUB_SIGNER="$OLD" dry_run "an app signed by another certificate stops" 1 "not signed by the identity with SHA-1 $G2"
mkdir -p "$TMP/orphan/Library/Keychains" && touch "$TMP/orphan/Library/Keychains/coduo-build.keychain-db"
GH_DRAFT=missing STUB_HOME="$TMP/orphan" dry_run "a build keychain without its pass file is left alone" 1 "left alone"
GH_DRAFT=missing XCODEBUILD_FAIL=archive dry_run "a failing archive puts the Xcode accounts back" 65 ""
GH_DRAFT=missing XCODEBUILD_FAIL=-exportArchive dry_run "a failing export puts the Xcode accounts back" 65 ""
GH_DRAFT=false dry_run "dry run refuses a published release" 1 "already published"
GH_DRAFT=missing NM_SYMBOLS="0000 T _DialKitPanel" dry_run "a DialKit symbol stops the release" 1 "carries dialkit symbols"
GH_DRAFT=missing ASSETS="Name: DemoPreview" dry_run "a DemoPreview asset stops the release" 1 "carries a DemoPreview asset"
GH_DRAFT=missing NOTARY_STATUS=Invalid dry_run "a notary verdict other than Accepted stops" 1 "notarytool answered 'Invalid'"
GH_DRAFT=missing SPCTL=sigpipe dry_run "spctl hitting a closed pipe is no false stop" 0 "nothing published"
GH_DRAFT=missing SPCTL=rejected dry_run "Gatekeeper rejection still stops" 1 "Gatekeeper"

for cfg in nocloud xcode depotonly settings; do mkdir -p "$TMP/cfg/$cfg/release"; done
jq 'del(.build_settings, .build_secrets)' "$TMP/rel/release/mac.json" >"$TMP/cfg/nocloud/release/mac.json"
jq '.cloud = {asc_app_id: "123"}' "$TMP/cfg/nocloud/release/mac.json" >"$TMP/cfg/xcode/release/mac.json"
jq '.cloud = {}' "$TMP/cfg/nocloud/release/mac.json" >"$TMP/cfg/depotonly/release/mac.json"
jq '.cloud = {asc_app_id: "123"}' "$TMP/rel/release/mac.json" >"$TMP/cfg/settings/release/mac.json"
pick() {
  ROOT="$TMP/cfg/$1"
  load_config
  SECRETS="$TMP/pick-secrets"
  mkdir -p "$SECRETS"
  RUN_PATH="$2"
  choose_path
  [ "$RUN_PATH" = "$3" ] || die "chose ${RUN_PATH:-nothing}, not $3"
}
CI='' check "no cloud section builds here" pass pick nocloud "" local
CI='' check "no cloud section refuses --depot" die pick nocloud depot depot
CI='' ASC_MINUTES=600 check "under the budget goes to Xcode Cloud" pass pick xcode "" xcode-cloud
CI='' ASC_MINUTES=700 check "over the budget goes to Depot" pass pick xcode "" depot
CI='' ASC_MINUTES=0 check "--local builds here under the budget" pass pick xcode local local
CI='' ASC_MINUTES=0 check "--depot goes to Depot under the budget" pass pick xcode depot depot
CI='' check "no asc_app_id goes to Depot" pass pick depotonly "" depot
CI='' ASC_MINUTES=0 check "build settings keep Xcode Cloud out" pass pick settings "" depot
CI='' check "--ci on a user account is refused" die pick xcode ci ci
CI=true check "--ci on a CI Mac builds there" pass pick xcode ci ci
: >"$TOOL_LOG"
CI='' check "the throwaway keychain refuses a user account" die ci_keychain
grep -q 'security create-keychain' "$TOOL_LOG" && fail "a user account got a throwaway keychain"

CI=true DRY_ARGS=--ci INFISICAL_CLIENT_ID=id INFISICAL_CLIENT_SECRET=secret GH_DRAFT=missing \
  dry_run "a CI dry run builds from the throwaway keychain" 0 "nothing published"
logged "CI signs in with universal auth" 'infisical login --method=universal-auth --client-id=id'
logged "CI makes a throwaway keychain" 'security create-keychain -p [^ ]+ .*/coduo-ci\.keychain-db'
logged "CI puts it first" 'security list-keychains -d user -s .*/coduo-ci\.keychain-db /Library/Keychains/Other\.keychain-db$'
grep -q 'coduo-build' "$TOOL_LOG" && fail "CI touched the build keychain"
no_secrets_left
CI=true DRY_ARGS="--ci --archive $TMP/rel" INFISICAL_TOKEN=t GH_DRAFT=missing \
  dry_run "an outside archive with build settings is refused" 1 "lacks this app's build_settings"
cp "$TMP/cfg/xcode/release/mac.json" "$TMP/rel/release/mac.json"
mkdir -p "$TMP/cloud.xcarchive"
CI=true DRY_ARGS="--ci --prepare" INFISICAL_TOKEN=t GH_DRAFT=missing \
  dry_run "Xcode Cloud's post-clone readies the keychain and stops" 0 "--prepare: the CI keychain holds"
grep -q 'xcodebuild archive\|notarytool' "$TOOL_LOG" && fail "--prepare built or notarized"
CI=true DRY_ARGS="--ci --archive $TMP/cloud.xcarchive" INFISICAL_TOKEN=t GH_DRAFT=missing \
  dry_run "Xcode Cloud's archive is exported, notarized and signed" 0 "nothing published"
grep -q 'xcodebuild archive' "$TOOL_LOG" && fail "an outside archive was rebuilt"
logged "the outside archive is exported" "xcodebuild -exportArchive .*-archivePath $TMP/cloud\.xcarchive"
git -C "$TMP/rel" checkout -q release/mac.json
DRY_ARGS="--local --ci" dry_run "two paths at once are refused" 1 "usage"
DRY_ARGS="--prepare" dry_run "--prepare off CI is refused" 1 "run only with --ci"

shim_run() {
  local out
  out="$(HOME="$TMP/shim-home" CLAUDE_CONFIG_DIR="$TMP/shim-claude" bash "$TMP/app/scripts/release-mac.sh" --dry-run 2>&1)"
  if grep -qF -- "$2" <<<"$out"; then echo "ok   $1"; else fail "$1: wanted '$2', got: $out"; fi
}
mkdir -p "$TMP/skills/plugins/coduo/skills/coduo-release-mac-app/scripts" "$TMP/app/scripts" "$TMP/app/release" "$TMP/shim-claude/plugins"
printf '#!/usr/bin/env bash\necho "fetched copy ran in $PWD with $*"\n' >"$TMP/skills/plugins/coduo/skills/coduo-release-mac-app/scripts/release-mac"
chmod +x "$TMP/skills/plugins/coduo/skills/coduo-release-mac-app/scripts/release-mac"
git -C "$TMP/skills" init -q && git -C "$TMP/skills" add -A && git -C "$TMP/skills" -c user.name=t -c user.email=t@t commit -q -m skill
SKILL_SHA="$(git -C "$TMP/skills" rev-parse HEAD)"
printf '{"skill_ref":"%s","skill_repo":"file://%s"}\n' "$SKILL_SHA" "$TMP/skills" >"$TMP/app/release/mac.json"
cp "$SHIM" "$TMP/app/scripts/release-mac.sh"
APP_ROOT="$(cd "$TMP/app" && pwd)"
shim_run "the shim fetches the pinned ref when nothing is installed" "fetched copy ran in $APP_ROOT with --dry-run"
[ -d "$TMP/shim-home/.cache/coduo-release/$SKILL_SHA" ] || fail "the fetch was not cached under the pinned ref"
mkdir -p "$TMP/installed/skills/coduo-release-mac-app/scripts"
printf '#!/usr/bin/env bash\necho "installed copy ran"\n' >"$TMP/installed/skills/coduo-release-mac-app/scripts/release-mac"
chmod +x "$TMP/installed/skills/coduo-release-mac-app/scripts/release-mac"
printf '{"plugins":{"coduo@coduo-skills":[{"installPath":"%s","gitCommitSha":"%s"}]}}\n' "$TMP/installed" "$SKILL_SHA" >"$TMP/shim-claude/plugins/installed_plugins.json"
shim_run "the shim prefers an installed copy at the pinned ref" "installed copy ran"
printf '{"plugins":{"coduo@coduo-skills":[{"installPath":"%s","gitCommitSha":"other"}]}}\n' "$TMP/installed" >"$TMP/shim-claude/plugins/installed_plugins.json"
shim_run "the shim skips an installed copy at another ref" "fetched copy ran"
printf '#!/usr/bin/env bash\necho "override ran"\n' >"$TMP/override" && chmod +x "$TMP/override"
CODUO_RELEASE_MAC="$TMP/override" shim_run "CODUO_RELEASE_MAC wins" "override ran"

[ "$FAILS" -eq 0 ] && echo "all guards hold" || {
  echo "$FAILS failed"
  exit 1
}
