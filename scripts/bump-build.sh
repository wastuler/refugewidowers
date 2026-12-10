#!/usr/bin/env bash
# Bumps CURRENT_PROJECT_VERSION in Config/Version.xcconfig.
#   ./scripts/bump-build.sh                 # build + 1
#   ./scripts/bump-build.sh --git           # build = number of commits on HEAD
#   ./scripts/bump-build.sh --version 1.1   # set MARKETING_VERSION (and build + 1)
set -euo pipefail
cd "$(dirname "$0")/.."
FILE="Config/Version.xcconfig"

current_build=$(sed -n 's/^CURRENT_PROJECT_VERSION = //p' "$FILE")
new_build=$((current_build + 1))

while [[ $# -gt 0 ]]; do
  case "$1" in
    --git) new_build=$(git rev-list --count HEAD); shift ;;
    --version) sed -i '' -e "s/^MARKETING_VERSION = .*/MARKETING_VERSION = $2/" "$FILE"; shift 2 ;;
    *) echo "Unknown option: $1"; exit 1 ;;
  esac
done

sed -i '' -e "s/^CURRENT_PROJECT_VERSION = .*/CURRENT_PROJECT_VERSION = $new_build/" "$FILE"
echo "Version $(sed -n 's/^MARKETING_VERSION = //p' "$FILE") (build $new_build)"
