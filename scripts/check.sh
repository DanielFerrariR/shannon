#!/usr/bin/env bash
# Runs every check CI runs before a release: the bridge (syntax, tests,
# oxlint), the JS format (oxfmt), knip, the store release notes, the app
# (format, analyze, Shannon's own lints, unused dependencies, dead code,
# tests) and the lints package's own tests. Each step is a pnpm script, so
# the pre-push hook (lefthook.yml) runs the same ones. Run it before pushing
# to main, since every push releases.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
[ -d node_modules ] || pnpm install --frozen-lockfile --silent

step() {
  echo "== $1"
  pnpm -s "$2"
}

step "Bridge" check:bridge
step "JS format (oxfmt)" check:format-js
step "knip (unused files, exports and dependencies in the JS)" knip
step "Release notes" check:release-notes
step "App analysis" analyze:app
step "App dead code" check:app-dead
step "App tests" test:app
step "Lints package" check:lints

echo "All checks passed."
