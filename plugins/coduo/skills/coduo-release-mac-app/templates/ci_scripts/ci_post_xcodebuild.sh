#!/bin/sh
set -e
[ "$CI_XCODEBUILD_ACTION" = archive ] || exit 0
cd "$CI_PRIMARY_REPOSITORY_PATH"
case "${CI_TAG:-}" in
  *-dry-run) exec scripts/release-mac.sh --ci --archive "$CI_ARCHIVE_PATH" --dry-run ;;
  *) exec scripts/release-mac.sh --ci --archive "$CI_ARCHIVE_PATH" ;;
esac
