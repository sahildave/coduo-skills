#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [ -n "${CODUO_RELEASE_MAC:-}" ]; then
  echo "release-mac.sh: CODUO_RELEASE_MAC=$CODUO_RELEASE_MAC overrides skill_ref in release/mac.json" >&2
  exec "$CODUO_RELEASE_MAC" "$@"
fi
ref="$(jq -r .skill_ref release/mac.json)"
[[ "$ref" =~ ^[0-9a-f]{40}$ ]] || {
  echo "release-mac.sh: skill_ref in release/mac.json is not a 40-hex commit SHA: $ref" >&2
  exit 1
}
cache="$HOME/.cache/coduo-release/$ref"
if [ ! -d "$cache" ]; then
  rm -rf "$cache.tmp" && git init -q "$cache.tmp"
  git -C "$cache.tmp" fetch -q --depth 1 "$(jq -r .skill_repo release/mac.json)" "$ref"
  git -C "$cache.tmp" checkout -q FETCH_HEAD && mv "$cache.tmp" "$cache"
fi
[ "$(git -C "$cache" rev-parse HEAD)" = "$ref" ] || {
  echo "release-mac.sh: $cache is not at $ref; delete it and run again" >&2
  exit 1
}
exec "$cache/plugins/coduo/skills/coduo-release-mac-app/scripts/release-mac" "$@"
