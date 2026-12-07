# ADR-0010: A release is a version bump in pubspec

- **Status:** Accepted; the app bundle part is superseded by ADR-0013
- **Date:** 2026-12-07

## Context

ADR-0006 released on every push to `main`, versioned
`<major.minor>.<CI run number>`. That put a new APK on GitHub for every fix,
but store versions skipped numbers (Play went from 1.0.20 to 1.0.23), the
release notes kept per store version had no fixed version to belong to,
and iOS, archived by hand (ADR-0009), had to borrow the latest Android
release's number before each archive.

## Decision

- `version:` in `app/pubspec.yaml` (`1.0.24+24`) is the version of every
  build: the name, and after `+` the Android versionCode and iOS build
  number. It's bumped by hand to release, and the build number always goes
  up.
- Every push to `main` runs the checks. `.github/workflows/release.yml`
  builds the APK and app bundle and publishes the `v<version>` GitHub
  release only when that tag doesn't exist yet.
- Each version has its store notes in `docs/release-notes/<version>.txt`;
  `scripts/check.sh` and CI fail without one. The GitHub release shows them
  above the commits.
- iOS takes the same version: `scripts/sync-ios-version.sh` writes it for
  Xcode before archiving, with nothing to look up.

This replaces "every push releases" in ADR-0006; the Homebrew part stands.

## Consequences

- A fix reaches the GitHub APK and the stores only with a version bump.
  Forgetting it ships nothing, and breaks nothing.
- Releasing is: bump `version:`, write the notes file, run
  `scripts/check.sh`, push.
- A release that changes `bridge/` still needs the tap formula bumped to the
  new tag.
- Rejected: keeping run-number versions with a script to copy the latest
  release's number to iOS (versions that skip, and a number to look up).
