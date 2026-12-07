#!/usr/bin/env bash
# Gives the iOS build the version of an Android release before you archive it
# in Xcode (ADR-0009), so both stores show the same number. Without an
# argument it takes the latest release tag; or pass one, e.g. v1.0.23.
#
#   scripts/ios-version.sh          # latest release
#   scripts/ios-version.sh v1.0.23
#
# Run it right before archiving in Xcode (Product › Archive): other flutter
# commands write pubspec's 1.0.0+1 back.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"

tag="${1:-}"
if [ -z "$tag" ]; then
  git fetch --quiet --tags origin
  tag="$(git tag --list 'v*' --sort=-v:refname | head -1)"
fi
if [[ ! "$tag" =~ ^v?([0-9]+)\.([0-9]+)\.([0-9]+)$ ]]; then
  echo "Not a release tag: '$tag' (expected e.g. v1.0.23)" >&2
  exit 1
fi
name="${BASH_REMATCH[1]}.${BASH_REMATCH[2]}.${BASH_REMATCH[3]}"
# The Android versionCode is the CI run number, which is the patch number.
number="${BASH_REMATCH[3]}"

echo "iOS version $name ($number), from ${tag}"
cd app
flutter build ios --config-only --build-name "$name" --build-number "$number"

notes="$root/docs/release-notes/$name.txt"
if [ -f "$notes" ]; then
  echo "What's New: docs/release-notes/$name.txt"
else
  echo "No docs/release-notes/$name.txt yet: write one for What's New." >&2
fi
