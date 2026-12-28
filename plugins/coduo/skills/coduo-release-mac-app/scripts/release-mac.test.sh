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
if [ "$1" = api ] && [[ "$2" == */commits/* ]]; then
  case "${GH_COMMIT:-present}" in
    missing) echo "gh: No commit found for SHA: ${2##*/} (HTTP 422)" >&2; exit 1 ;;
    error) echo "gh: Bad credentials (HTTP 401)" >&2; exit 1 ;;
  esac
elif [ "$1" = api ] && [[ "$2" == */git/ref/tags/* ]]; then
  case "${GH_TAG:-missing}" in
    missing) echo "gh: Not Found (HTTP 404)" >&2; exit 1 ;;
    error) echo "gh: Bad credentials (HTTP 401)" >&2; exit 1 ;;
  esac
  echo "refs/tags/${2##*/}"
elif [ "$1" = api ] && [ "$4" = .default_branch ]; then
  [ "${GH_REPO:-present}" = missing ] && { echo "gh: Not Found (HTTP 404)" >&2; exit 1; }
  echo trunk
elif [ "$1" = api ]; then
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
find_source() {
  RUN_PATH="$1"
  DRY_RUN="$2"
  find_source_repository
  [ "$SOURCE_IS_ELSEWHERE $NOTES_MODE" = "$3" ] || die "chose $SOURCE_IS_ELSEWHERE $NOTES_MODE, not $3"
}
check "a commit the release repository has is released as before" pass find_source local 0 "0 generated"
GH_COMMIT=missing check "a commit it lacks is released from another repository, with written notes" pass find_source local 0 "1 file"
GH_COMMIT=missing check "a dry run of it needs no written notes" pass find_source local 1 "1 generated"
GH_COMMIT=missing check "a cloud build of it is refused" die find_source depot 0 "1 file"
GH_COMMIT=missing GH_REPO=missing check "a release repository gh cannot read is refused" die find_source local 0 "1 file"
GH_COMMIT=error check "a failed commit lookup is refused" die find_source local 0 "0 generated"
grep -q 'could not read commit' "$TMP/check.out" || fail "a failed commit lookup was reported as a missing commit"

mkdir -p "$TMP/work/apps/thing"
from_folder() {
  ROOT="$TMP/work/apps/thing"
  SOURCE_IS_ELSEWHERE=1
  RELEASE_BRANCH=trunk
  NOTES_MODE=file
  "$@"
}
origin_tag() { git -C "$TMP/work" ls-remote --tags origin "refs/tags/$1" | cut -f1; }
git -C "$TMP/work" push -q origin HEAD 2>/dev/null
GH_TAG=present check "a version the release repository has a tag for is refused" die from_folder require_unused_version 1.0.0
GH_TAG=error check "a failed tag lookup is refused" die from_folder require_unused_version 1.0.0
check "a tag of the same version in the source repository is another app's" pass from_folder require_unused_version 1.0.0
: >"$GH_LOG"
GH_DRAFT=true check "a draft with no source tag is refused" die from_folder publish_draft v1.0.0 a.dmg a.sig
grep -q 'release upload\|release create' "$GH_LOG" && fail "a draft with no source tag was touched"
GH_DRAFT=missing check "a release from another repository creates a draft" pass from_folder publish_draft v1.0.0 a.dmg a.sig
grep -q 'release create v1.0.0 .*--draft --target trunk .*--notes-file .*/apps/thing/release-notes/1.0.0.md' "$GH_LOG" || fail "the draft does not point at the release repository's own branch with written notes"
[ "$(origin_tag thing/v1.0.0)" = "$GH_TARGET" ] || fail "the source commit has no tag thing/v1.0.0"
: >"$GH_LOG"
GH_DRAFT=true check "a retry from the tagged commit uploads into the draft" pass from_folder publish_draft v1.0.0 a.dmg a.sig
grep -q 'release upload .*--clobber' "$GH_LOG" || fail "no clobber upload from the tagged commit"
git -C "$TMP/work" -c user.name=t -c user.email=t@t commit -q --allow-empty -m three
check "a version tagged on another source commit is refused" die from_folder require_unused_version 1.0.0
: >"$GH_LOG"
GH_DRAFT=true check "a retry from another source commit is refused" die from_folder publish_draft v1.0.0 a.dmg a.sig
grep -q 'release upload\|release create' "$GH_LOG" && fail "another source commit's draft was touched"

export TOOL_LOG="$TMP/tools.log"
printf '#!/usr/bin/env bash\necho "xcodegen $*" >>"$TOOL_LOG"\n' >"$TMP/bin/xcodegen"
cat >"$TMP/bin/asc" <<'STUB'
#!/usr/bin/env bash
echo "asc $*" >>"$TOOL_LOG"
STUB
cat >"$TMP/bin/python3" <<'STUB'
#!/usr/bin/env bash
[ "$1 $2" = "-m venv" ] || exit 1
mkdir -p "$3/bin"
printf '#!/usr/bin/env bash\necho "pip $*" >>"$TOOL_LOG"\n' >"$3/bin/pip"
printf '#!/usr/bin/env bash\necho "dmgbuild $*" >>"$TOOL_LOG"\ntouch "${@: -1}"\n' >"$3/bin/dmgbuild"
chmod +x "$3/bin/pip" "$3/bin/dmgbuild"
STUB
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
if [ "$1" = run ]; then name="${*: -1}"; else name="$3"; fi
case " ${STUB_MISSING:-} " in *" $name "*) exit 1 ;; esac
case "$name" in
  DEVELOPER_ID_G2_SHA1) echo "${STUB_PIN:-95383869aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa}" ;;
  SPARKLE_ED_PRIVATE_KEY) echo stub-ed-key ;;
  NEXT_PUBLIC_POSTHOG_KEY) case "$*" in *--path=/products/other*) echo 'phc_stub_secret//tail' ;; *) exit 1 ;; esac ;;
  ASC_KEY_P8) printf -- '-----BEGIN PRIVATE KEY-----\nstub\n-----END PRIVATE KEY-----\n' ;;
  ASC_KEY_ID) echo STUBKEYID ;;
  ASC_ISSUER_ID) echo stub-issuer ;;
  DEVELOPER_ID_G2_P12_B64) echo cDEy ;;
  DEVELOPER_ID_G2_P12_PASSWORD) echo stub-pw ;;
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
  unlock-keychain) [ "\${STUB_UNLOCK_FAILS:-0}" = 1 ] && [ -s "\${@: -1}" ] && exit 51 ;;
  list-keychains) [ "\$*" = "list-keychains -d user" ] && echo '    "/Library/Keychains/Other.keychain-db"' ;;
esac
exit 0
STUB
cat >"$TMP/bin/codesign" <<'STUB'
#!/usr/bin/env bash
echo "codesign $*" >>"$TOOL_LOG"
for a in "$@"; do case "$a" in --extract-certificates=*) touch "${a#*=}0" ;; esac; done
STUB
cat >"$TMP/bin/openssl" <<'STUB'
#!/usr/bin/env bash
case "$1" in
  rand) echo stub-keychain-pass ;;
  pkcs12) [ "$(cat "$3")" = p12 ] && echo stub-cert ;;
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
[ -z "${INFISICAL_TOKEN+x}${GH_TOKEN+x}" ] && echo "xcodebuild ran with no tokens" >>"$TOOL_LOG"
[ "$XCODEBUILD_FAIL" = "$1" ] && exit 65
prev=""
for a in "$@"; do
  [ "$prev" = -xcconfig ] && { cp "$a" "$TMP_XCCONFIG"; echo "xcconfig mode $(stat -f %Lp "$a")" >>"$TOOL_LOG"; }
  prev="$a"
done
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
export XCODE_ACCOUNTS DEFAULTS_STORE="$TMP/xcode-accounts" TMP_EXPORT_OPTIONS="$TMP/ExportOptions.plist" TMP_XCCONFIG="$TMP/secrets.xcconfig"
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
  "skill_ref": "0000000000000000000000000000000000000000",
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
  out="$(cd "${RUN_IN:-$TMP/rel}" && HOME="$home" TMPDIR="$TMP/secrets" PATH="$TMP/bin:$PATH" bash "$SCRIPT" ${DRY_ARGS:-} ${DRY_FLAG---dry-run} 2>&1)"
  code=$?
  printf '%s\n' "$out" >"$TMP/last-run.out"
  if [ "$code" = "$2" ] && grep -qF -- "$3" <<<"$out"; then
    echo "ok   $1 (exit $code)"
  else
    fail "$1: wanted exit $2 and '$3', got exit $code: $(tail -1 <<<"$out")"
  fi
  [ -n "${WANT_RELEASE:-}" ] || ! grep -q 'release upload\|release create' "$GH_LOG" || fail "$1 wrote a release"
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
logged "the build keychain never locks on its own" 'security set-keychain-settings [^ ]*/coduo-build\.keychain-db$'
logged "notarytool got the API key" 'xcrun notarytool submit .*/WalkieTalkie_1\.2\.3_universal\.dmg --key [^ ]+ --key-id STUBKEYID --issuer stub-issuer --wait'
logged "the .p8 was private while notarytool read it" 'key file private: '
grep -qx 'release-mac: notarytool: Accepted, submission stub-id' "$TMP/last-run.out" || fail "the run did not print notarytool's verdict"
logged "the DMG was stapled" 'xcrun stapler staple .*_universal\.dmg'
logged "the DMG is laid out by the shared template" "dmgbuild -s [^ ]+/dmg-layout\\.py -D app=[^ ]+/Walkie Talkie\\.app"
logged "dmgbuild is pinned" 'pip install .*dmgbuild==[0-9.]+'
logged "the DMG is signed by the pinned identity" "codesign --sign $G2 --timestamp .*_universal\\.dmg"
grep -q 'create-dmg' "$TOOL_LOG" && fail "a local run still used create-dmg"
logged "archive got the API key" 'xcodebuild archive -allowProvisioningUpdates -authenticationKeyPath [^ ]+ -authenticationKeyID STUBKEYID -authenticationKeyIssuerID stub-issuer'
logged "archive signs with the pinned SHA-1" "xcodebuild archive .*CODE_SIGN_IDENTITY=$G2 CODE_SIGN_STYLE=Manual"
logged "archive got the literal build settings" 'xcodebuild archive .*WALKIE_POSTHOG_HOST=https://eu.i.posthog.com'
logged "archive read the build secrets from an xcconfig" 'xcodebuild archive .*-xcconfig [^ ]+\.xcconfig'
logged "the build secrets xcconfig was private while xcodebuild read it" '^xcconfig mode 600$'
grep -q 'phc_stub_secret' "$TOOL_LOG" && fail "a build secret reached the xcodebuild command line"
grep -q 'add-mask' "$TMP/last-run.out" && fail "a local run printed a build secret to mask"
grep -qxF 'WALKIE_POSTHOG_KEY = phc_stub_secret/$()/tail' "$TMP_XCCONFIG" 2>/dev/null \
  || fail "the xcconfig lacks the secret from its own path, // kept from starting a comment"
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
keychain_run() {
  local home out code
  home="${STUB_HOME:-$(mktemp -d "$TMP/home.XXXX")}"
  mkdir -p "$home/Library/Keychains"
  : >"$TOOL_LOG"
  out="$(HOME="$home" TMPDIR="$TMP/secrets" PATH="$TMP/bin:$PATH" bash "$HERE/build-keychain" DEVELOPER_ID_G2_P12_B64 DEVELOPER_ID_G2_P12_PASSWORD --env=prod 2>&1)"
  code=$?
  if [ "$code" = "$2" ] && grep -qF -- "$3" <<<"$out"; then echo "ok   $1 (exit $code)"; else fail "$1: wanted exit $2 and '$3', got exit $code: $out"; fi
}
STUB_HAS_ID=0 keychain_run "with no SHA-1, the .p12's own fingerprint picks the identity" 0 ""
logged "with no SHA-1, a new account imports the .p12" 'security import .*/identity\.p12 -k .*/coduo-build\.keychain-db -P stub-pw'
no_secrets_left
keychain_run "with no SHA-1, an identity already there is not imported again" 0 ""
grep -q 'security import' "$TOOL_LOG" && fail "an identity already in the build keychain was imported again"
STALE="$TMP/stale" && mkdir -p "$STALE/Library/Keychains"
echo old-keychain >"$STALE/Library/Keychains/coduo-build.keychain-db"
echo old-pass >"$STALE/Library/Keychains/coduo-build.pass"
STUB_HOME="$STALE" STUB_HAS_ID=0 STUB_UNLOCK_FAILS=1 keychain_run "a build keychain its .pass no longer opens is set aside and rebuilt" 0 "set aside"
[ "$(cat "$STALE"/Library/Keychains/coduo-build.keychain-db.bak-* 2>/dev/null)" = old-keychain ] || fail "the old build keychain was not kept as a .bak"
[ "$(cat "$STALE"/Library/Keychains/coduo-build.pass.bak-* 2>/dev/null)" = old-pass ] || fail "the old .pass was not kept as a .bak"
logged "the stale build keychain is replaced by a new one" 'security create-keychain -p [^ ]+ .*/coduo-build\.keychain-db'
[ "$(cat "$STALE/Library/Keychains/coduo-build.pass" 2>/dev/null)" = stub-keychain-pass ] || fail "the new build keychain has no fresh .pass"
logged "the new build keychain gets the identity" 'security import .*/identity\.p12 -k .*/coduo-build\.keychain-db -P stub-pw'
grep -q 'security delete-keychain' "$TOOL_LOG" && fail "build-keychain deleted a keychain"
AGENT="$STALE/Library/LaunchAgents/co.coduo.unlock-build-keychain.plist"
grep -q 'unlock-keychain' "$AGENT" 2>/dev/null || fail "no login agent unlocks the build keychain"
grep -q 'stub-keychain-pass' "$AGENT" 2>/dev/null && fail "the login agent holds the keychain password"
ls "$STALE/Library/Keychains" | grep -q '^\.coduo-build' && fail "a temp pass file was left behind"
STUB_HAS_ID=0 STUB_SIGNER=22222222CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC keychain_run "with no SHA-1, a .p12 whose identity never shows up stops" 1 "holds no identity with SHA-1 22222222"
GH_DRAFT=missing XCODEBUILD_FAIL=archive dry_run "a failing archive puts the Xcode accounts back" 65 ""
GH_DRAFT=missing XCODEBUILD_FAIL=-exportArchive dry_run "a failing export puts the Xcode accounts back" 65 ""
GH_DRAFT=missing XCODEBUILD_FAIL=-project dry_run "a scheme xcodebuild cannot read stops with a message" 1 "could not read scheme WalkieTalkie"
GH_DRAFT=false dry_run "dry run refuses a published release" 1 "already published"
GH_DRAFT=missing NM_SYMBOLS="0000 T _DialKitPanel" dry_run "a DialKit symbol stops the release" 1 "carries dialkit symbols"
GH_DRAFT=missing ASSETS="Name: DemoPreview" dry_run "a DemoPreview asset stops the release" 1 "carries a DemoPreview asset"
GH_DRAFT=missing NOTARY_STATUS=Invalid dry_run "a notary verdict other than Accepted stops" 1 "notarytool answered 'Invalid'"
GH_DRAFT=missing SPCTL=sigpipe dry_run "spctl hitting a closed pipe is no false stop" 0 "nothing published"
GH_DRAFT=missing SPCTL=rejected dry_run "Gatekeeper rejection still stops" 1 "Gatekeeper"
git -C "$TMP/rel" tag v1.2.3 "$(git -C "$TMP/rel" -c user.name=t -c user.email=t@t commit-tree "HEAD^{tree}" -m other)" && git -C "$TMP/rel" push -q origin v1.2.3 2>/dev/null
GH_DRAFT=missing dry_run "a version already tagged elsewhere stops" 1 "exists on another commit"
grep -q 'xcodebuild archive' "$TOOL_LOG" && fail "the tag check ran only after the archive"
git -C "$TMP/rel" push -q origin --delete v1.2.3 2>/dev/null && git -C "$TMP/rel" tag -d v1.2.3 >/dev/null

MONO="$TMP/mono"
git init -q --bare "$TMP/mono-origin.git"
git clone -q "$TMP/mono-origin.git" "$MONO" 2>/dev/null
for app in walkie other; do
  mkdir -p "$MONO/apps/$app/release"
  cp "$TMP/rel/Info.plist" "$MONO/apps/$app/"
  cp "$TMP/rel/release/mac.json" "$MONO/apps/$app/release/"
done
jq '.scheme = "Other"' "$TMP/rel/release/mac.json" >"$MONO/apps/other/release/mac.json"
printf 'build\n' >"$MONO/.gitignore"
git -C "$MONO" add -A
git -C "$MONO" -c user.name=t -c user.email=t@t commit -q -m mono
git -C "$MONO" push -q origin HEAD 2>/dev/null
MONO="$(cd "$MONO" && pwd -P)"
RUN_IN="$MONO/apps/walkie" GH_DRAFT=missing dry_run "an app in a repository with several apps runs from its own folder" 0 "nothing published"
logged "the project is generated in the app's folder" "xcodegen generate --spec $MONO/apps/walkie/project\\.yml --project $MONO/apps/walkie\$"
logged "the archive builds the app's own project" "xcodebuild archive .*-project $MONO/apps/walkie/WalkieTalkie\\.xcodeproj .*-clonedSourcePackagesDirPath $MONO/apps/walkie/build/spm"
[ -f "$MONO/apps/walkie/build/release/dmg/WalkieTalkie_1.2.3_universal.dmg.sig" ] && [ ! -e "$MONO/build" ] \
  || fail "the build is not in the app's own folder"
RUN_IN="$MONO/apps/other" GH_DRAFT=missing dry_run "the app next to it reads its own release file" 0 "nothing published"
logged "the app next to it builds its own project" "xcodebuild archive .*-project $MONO/apps/other/Other\\.xcodeproj"
RUN_IN="$MONO" dry_run "the root of a repository with several apps stops" 1 "no release/mac.json in $MONO;"
GH_COMMIT=missing RUN_IN="$MONO/apps/walkie" GH_DRAFT=missing dry_run "a dry run works when the release repository lacks the commit" 0 "nothing published"
grep -qxF "release-mac: the code is in $TMP/mono-origin.git; the draft goes to o/walkie-talkie" "$TMP/last-run.out" || fail "the run did not say where the code is and where the draft goes"
DRY_FLAG= GH_COMMIT=missing RUN_IN="$MONO/apps/walkie" GH_DRAFT=missing dry_run "a real run without written notes stops" 1 "write the user-facing notes first: release-notes/1.2.3.md"
grep -q 'xcodebuild archive' "$TOOL_LOG" && fail "the real run started to build before it looked for the notes"
GH_COMMIT=missing GH_TAG=present RUN_IN="$MONO/apps/walkie" GH_DRAFT=missing dry_run "a version the release repository already has stops" 1 "already has tag v1.2.3"
grep -q 'xcodebuild archive' "$TOOL_LOG" && fail "the run started to build a version the release repository already has"
[ -z "$(git -C "$MONO" ls-remote --tags origin)" ] || fail "a run that published nothing pushed a tag"
mkdir "$MONO/apps/walkie/release-notes" && echo '## New' >"$MONO/apps/walkie/release-notes/1.2.3.md"
git -C "$MONO" add -A
git -C "$MONO" -c user.name=t -c user.email=t@t commit -q -m notes
git -C "$MONO" push -q origin HEAD 2>/dev/null
WANT_RELEASE=1 DRY_FLAG= GH_COMMIT=missing RUN_IN="$MONO/apps/walkie" GH_DRAFT=missing dry_run "a real run drafts in the release repository" 0 "Drafted v1.2.3 on o/walkie-talkie"
[ "$(git -C "$MONO" ls-remote --tags origin | tr '\t' ' ')" = "$(git -C "$MONO" rev-parse HEAD) refs/tags/walkie/v1.2.3" ] \
  || fail "the source repository has no tag walkie/v1.2.3 on the released commit"
echo x >"$MONO/apps/other/dirty.txt"
RUN_IN="$MONO/apps/walkie" dry_run "a change in another app still counts as a dirty tree" 1 "the working tree is dirty"
rm "$MONO/apps/other/dirty.txt"
jq '.cloud = {}' "$TMP/rel/release/mac.json" >"$MONO/apps/walkie/release/mac.json"
git -C "$MONO" -c user.name=t -c user.email=t@t commit -q -am cloud
git -C "$MONO" push -q origin HEAD 2>/dev/null
RUN_IN="$MONO/apps/walkie" GH_DRAFT=missing dry_run "a cloud build of an app in a folder stops" 1 "run it with --local"
git -C "$MONO" ls-remote --tags origin | grep -q release-mac && fail "the refused cloud build pushed a tag"
RUN_IN="$MONO/apps/walkie" GH_DRAFT=missing DRY_ARGS=--local dry_run "--local builds that app here" 0 "nothing published"

for cfg in nocloud depot legacy; do mkdir -p "$TMP/cfg/$cfg/release"; done
jq 'del(.build_settings, .build_secrets)' "$TMP/rel/release/mac.json" >"$TMP/cfg/nocloud/release/mac.json"
jq '.cloud = {}' "$TMP/rel/release/mac.json" >"$TMP/cfg/depot/release/mac.json"
jq '.cloud = {asc_app_id: "123"}' "$TMP/cfg/nocloud/release/mac.json" >"$TMP/cfg/legacy/release/mac.json"
pick() {
  ROOT="$TMP/cfg/$1"
  load_config
  RUN_PATH="$2"
  choose_path
  [ "$RUN_PATH" = "$3" ] || die "chose ${RUN_PATH:-nothing}, not $3"
}
CI='' check "no cloud section builds here" pass pick nocloud "" local
CI='' check "a cloud section goes to Depot" pass pick depot "" depot
CI='' check "an old asc_app_id still goes to Depot" pass pick legacy "" depot
CI='' check "--local builds here with a cloud section" pass pick depot local local
CI='' check "--ci on a user account is refused" die pick depot ci ci
CI=true check "--ci on a CI Mac builds there" pass pick depot ci ci
DRY_ARGS=--depot dry_run "--depot is gone" 1 "usage"
if grep -rnE "xcode.cloud|asc_app_id|MAC_RELEASE_GITHUB_TOKEN|universal.auth|ci_scripts|--prepare|--archive" "$HERE/.." --exclude="$(basename "${BASH_SOURCE[0]}")"; then
  fail "the Xcode Cloud path is still in the skill"
else
  echo "ok   no Xcode Cloud path left in the skill"
fi
: >"$TOOL_LOG"
CI='' check "the throwaway keychain refuses a user account" die ci_keychain
grep -q 'security create-keychain' "$TOOL_LOG" && fail "a user account got a throwaway keychain"

CI=true DRY_ARGS=--ci INFISICAL_TOKEN=t GH_TOKEN=t GH_DRAFT=missing \
  dry_run "a CI dry run builds from the throwaway keychain" 0 "nothing published"
logged "CI makes a throwaway keychain" 'security create-keychain -p [^ ]+ .*/coduo-ci\.keychain-db'
logged "CI puts it first" 'security list-keychains -d user -s .*/coduo-ci\.keychain-db /Library/Keychains/Other\.keychain-db$'
grep -q 'coduo-build' "$TOOL_LOG" && fail "CI touched the build keychain"
logged "CI lays out the DMG from the same template" "dmgbuild -s [^ ]+/dmg-layout\\.py -D app="
grep -q 'create-dmg' "$TOOL_LOG" && fail "CI still used create-dmg"
grep -qxF '::add-mask::phc_stub_secret//tail' "$TMP/last-run.out" || fail "CI did not mask a build secret before xcodebuild printed its xcconfig"
grep -q 'xcodebuild ran with no tokens' "$TOOL_LOG" || fail "xcodebuild ran with INFISICAL_TOKEN or GH_TOKEN in its environment"
no_secrets_left
CI=true DRY_ARGS=--ci GH_TOKEN=t GH_DRAFT=missing dry_run "CI without an Infisical token stops" 1 "INFISICAL_TOKEN"
CI=true DRY_ARGS=--ci INFISICAL_TOKEN=t GH_DRAFT=missing dry_run "CI without a GitHub token stops" 1 "GH_TOKEN"
DRY_ARGS="--local --ci" dry_run "two paths at once are refused" 1 "usage"

lock_run() {
  local out code
  printf '%s' "$XCODE_ACCOUNTS" >"$DEFAULTS_STORE"
  out="$(PATH="$TMP/bin:$PATH" perl -e 'alarm shift; exec @ARGV' "$2" bash -c 'set -euo pipefail
    source "$1"; BUILD_STATE="$2"; ACCOUNTS_LOCK="$2/xcode-accounts.lock"; ACCOUNTS_STASH="$2/xcode-accounts.plist"
    SECRETS="$(mktemp -d "$2/s.XXXX")"; hide_xcode_accounts; release_xcode_accounts; echo "took the lock"' _ "$SCRIPT" "$TMP/lock" 2>&1)"
  code=$?
  if [ "$code" = "$3" ] && grep -qF -- "$4" <<<"$out"; then echo "ok   $1 (exit $code)"; else fail "$1: wanted exit $3 and '$4', got exit $code: $out"; fi
}
rm -rf "$TMP/lock" && mkdir -p "$TMP/lock/xcode-accounts.lock" && touch -t 202001010000 "$TMP/lock/xcode-accounts.lock"
lock_run "a lock with no pid older than 10 s is stale and removed" 8 0 "took the lock"
rm -rf "$TMP/lock" && mkdir -p "$TMP/lock/xcode-accounts.lock"
lock_run "a fresh lock with no pid yet is waited on" 3 142 "waiting for the signed build"
rm -rf "$TMP/lock" && mkdir -p "$TMP/lock" && printf '%s' "$XCODE_ACCOUNTS" >"$TMP/lock/xcode-accounts.plist"
lock_run "the putting-back message gives the manual restore command" 8 0 "defaults write com.apple.dt.Xcode DVTDeveloperAccountManagerAppleIDLists \"\$(cat $TMP/lock/xcode-accounts.plist)\""

shim_run() {
  local out
  out="$(HOME="$TMP/shim-home" bash "$TMP/app/scripts/release-mac.sh" --dry-run 2>&1)"
  if grep -qF -- "$2" <<<"$out"; then echo "ok   $1"; else fail "$1: wanted '$2', got: $out"; fi
  [ -z "${3:-}" ] || [ "$(grep -c . <<<"$out")" = "$3" ] || fail "$1: wanted $3 lines, got: $out"
}
mkdir -p "$TMP/skills/plugins/coduo/skills/coduo-release-mac-app/scripts" "$TMP/app/scripts" "$TMP/app/release"
printf '#!/usr/bin/env bash\necho "fetched copy ran in $PWD with $*"\n' >"$TMP/skills/plugins/coduo/skills/coduo-release-mac-app/scripts/release-mac"
chmod +x "$TMP/skills/plugins/coduo/skills/coduo-release-mac-app/scripts/release-mac"
git -C "$TMP/skills" init -q && git -C "$TMP/skills" add -A && git -C "$TMP/skills" -c user.name=t -c user.email=t@t commit -q -m skill
SKILL_SHA="$(git -C "$TMP/skills" rev-parse HEAD)"
pin() { printf '{"skill_ref":"%s","skill_repo":"file://%s"}\n' "$1" "$TMP/skills" >"$TMP/app/release/mac.json"; }
cp "$SHIM" "$TMP/app/scripts/release-mac.sh"
APP_ROOT="$(cd "$TMP/app" && pwd)"
pin main
shim_run "the shim refuses a skill_ref that is not a full SHA" "not a 40-hex commit SHA"
pin "${SKILL_SHA:0:12}"
shim_run "the shim refuses a short SHA" "not a 40-hex commit SHA"
pin "$SKILL_SHA"
shim_run "the shim fetches the pinned ref" "fetched copy ran in $APP_ROOT with --dry-run"
[ -d "$TMP/shim-home/.cache/coduo-release/$SKILL_SHA" ] || fail "the fetch was not cached under the pinned ref"
shim_run "the shim runs the cached copy again" "fetched copy ran"
git -C "$TMP/shim-home/.cache/coduo-release/$SKILL_SHA" -c user.name=t -c user.email=t@t commit -q --allow-empty -m drift
shim_run "the shim refuses a cache at another commit" "is not at $SKILL_SHA"
printf '#!/usr/bin/env bash\necho "override ran"\n' >"$TMP/override" && chmod +x "$TMP/override"
CODUO_RELEASE_MAC="$TMP/override" shim_run "CODUO_RELEASE_MAC wins and says so in one line" "CODUO_RELEASE_MAC=$TMP/override overrides skill_ref" 2

layout="$(/usr/bin/python3 -c '
import sys
s = {"defines": {"app": "/x/Walkie Talkie.app"}}
exec(open(sys.argv[1]).read(), s)
print(s["files"], s["symlinks"], s["icon_locations"], s["window_rect"], s["default_view"])
' "$HERE/dmg-layout.py" 2>&1)"
[ "$layout" = "['/x/Walkie Talkie.app'] {'Applications': '/Applications'} {'Walkie Talkie.app': (160, 170), 'Applications': (480, 170)} ((200, 120), (640, 400)) icon-view" ] \
  && echo "ok   one layout for every app: app left, Applications right, fixed window" \
  || fail "the DMG layout template is not the standard layout: $layout"

if grep -rn "brew install" "$HERE/.." --exclude="$(basename "${BASH_SOURCE[0]}")" | grep -v '\bjq\b'; then
  fail "a brew install line lacks jq"
else
  echo "ok   every brew install line has jq"
fi
grep -qF 'repo:Coduo-Studio@310535505/<repo>@<repo id>:ref:refs/tags/release-mac/depot/*' "$HERE/../docs/porting.md" \
  && ! grep -qF '<repo id>:*' "$HERE/../docs/porting.md" \
  && echo "ok   porting trusts only the release tags" || fail "porting's OIDC subject is not the release-mac/depot tags"

[ "$FAILS" -eq 0 ] && echo "all guards hold" || {
  echo "$FAILS failed"
  exit 1
}
