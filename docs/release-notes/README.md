# Release notes

What's new in each version, one file per version: [`{version}.txt`](./),
e.g. `1.0.23.txt`, matching `version:` in `app/pubspec.yaml` (before the
`+`). A release is a bump of that version (ADR-0010), and it needs its file:
`scripts/check.sh` and CI fail without one. The GitHub release shows it
too. Before that, every push released (ADR-0006): of those versions, only
the ones sent to Play, 1.0.20 and 1.0.23, have notes.

## Format

The tagged block Play Console accepts when pasting release notes. The App
Store's "What's New" takes the text inside it.

```text
<en-US>
• Short bullet about this release.
</en-US>
```

English (US) only. Play allows 500 characters, the App Store 4000: keep to
500.
