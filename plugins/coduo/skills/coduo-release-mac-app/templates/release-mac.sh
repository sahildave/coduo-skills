#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
ref="$(jq -r .skill_ref release/mac.json)"
installed="$(jq -r --arg ref "$ref" '.plugins["coduo@coduo-skills"][]? | select(.gitCommitSha == $ref) | .installPath' \
  "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/plugins/installed_plugins.json" 2>/dev/null | head -1 || true)"
script="${CODUO_RELEASE_MAC:-$installed/skills/coduo-release-mac-app/scripts/release-mac}"
if [ -z "$installed" ] && [ -z "${CODUO_RELEASE_MAC:-}" ]; then
  cache="$HOME/.cache/coduo-release/$ref"
  if [ ! -d "$cache" ]; then
    rm -rf "$cache.tmp" && git init -q "$cache.tmp"
    git -C "$cache.tmp" fetch -q --depth 1 "$(jq -r .skill_repo release/mac.json)" "$ref"
    git -C "$cache.tmp" checkout -q FETCH_HEAD && mv "$cache.tmp" "$cache"
  fi
  script="$cache/plugins/coduo/skills/coduo-release-mac-app/scripts/release-mac"
fi
exec "$script" "$@"
