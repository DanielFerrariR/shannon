# ADR-0009: iOS releases are archived in Xcode by hand

- **Status:** Accepted
- **Date:** 2026-12-06

## Context

Shannon ships on iOS too. Unlike Android, there is no installable file to
publish on a GitHub release: iPhones install from the App Store or
TestFlight. CI could archive and upload every push with an App Store Connect
API key, but App Store releases are rare and reviewed by hand anyway, and the
developer already ships another app from Xcode.

## Decision

- iOS builds are archived in Xcode on the developer's Mac (Product ›
  Archive, then Distribute App › App Store Connect) and added to the App
  Store version in App Store Connect. CI does not build iOS, and there is no
  TestFlight beta step.
- An iOS build takes the version of the latest Android release, so both
  stores show the same number: run `scripts/ios-version.sh` right before
  archiving (it runs `flutter build ios --config-only` with that version).
- Signing is Xcode's automatic signing with the developer's own team.
- The app is iPhone-only for now.

## Consequences

- No App Store Connect key, certificates or profiles in the repo or in
  GitHub secrets. `*.p8`, `*.p12`, `*.cer` and `*.mobileprovision` are
  git-ignored all the same.
- iOS releases lag `main` until someone archives one. To try a build on a
  real iPhone before submitting, run it from Xcode on a cabled device.
- The app talks plain HTTP to the bridge (Tailscale encrypts it). `Info.plist`
  allows that for `*.ts.net` and local addresses only, not arbitrary loads.
- App Review can't reach a reviewer's own Mac bridge, so each submission
  needs review notes and a screen recording of the flow. A demo mode is the
  fallback if review insists; a public demo bridge is not (ADR-0003).
- Rejected: a CI job uploading every push to TestFlight (an API key with
  Admin rights in GitHub secrets, slow macOS runners, for releases that are
  rare and manual anyway). Revisit if iOS releases become frequent.
