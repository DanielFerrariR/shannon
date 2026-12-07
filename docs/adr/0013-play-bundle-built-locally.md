# ADR-0013: The Play bundle is built locally

- **Status:** Accepted
- **Date:** 2026-12-07

## Context

ADR-0010 had CI build the Play app bundle on each version bump and keep it
as a workflow artifact, which then had to be downloaded and uploaded to
Play Console by hand anyway. Liquify builds its bundle locally instead.

## Decision

- `pnpm release:android` builds the release-signed bundle for the version
  in `app/pubspec.yaml` into `dist/aab/shannon-v<version>.aab`, and prints
  the release notes file to paste. It stops if
  `app/android/key.properties` is missing, so a bundle is never
  debug-signed. It uploads nothing: the bundle goes to Play by hand.
- CI no longer builds the bundle. It still runs the checks on every push and
  builds and publishes the signed APK on a version bump (ADR-0010).

This replaces the bundle part of ADR-0010; the rest stands.

## Consequences

- Releasing for Play: bump the version and push; then `pnpm
  release:android` and upload the bundle.
- The bundle is built with the signing key on the Mac, as iOS is archived
  there (ADR-0009).
- CI release runs are shorter.
