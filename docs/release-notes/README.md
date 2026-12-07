# Release notes

What's new in each version uploaded to a store, one file per version:
[`{version}.txt`](./), e.g. `1.0.23.txt`. Every push to `main` releases a
version (ADR-0006), so only the versions sent to Google Play or the App Store
get a file, and each covers everything since the previous file.

## Format

The tagged block Play Console accepts when pasting release notes. The App
Store's "What's New" takes the text inside it.

```text
<en-US>
• Short bullet about this release.
</en-US>
```

English (US) only. Play allows 500 characters, the App Store 4000: keep to
500. `scripts/check.sh` checks the files.
