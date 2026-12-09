#!/bin/sh
set -e
cd "$CI_PRIMARY_REPOSITORY_PATH"
HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 brew install -q xcodegen create-dmg gh infisical asc
exec scripts/release-mac.sh --ci --prepare
