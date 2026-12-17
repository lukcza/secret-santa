#!/usr/bin/env bash
# Every change under lib/ needs a line in CHANGELOG.md (under "Unreleased").
set -euo pipefail
base="${1:-main}"
changed="$(git diff --name-only "origin/${base}...HEAD")"
if ! grep -q '^lib/' <<<"$changed"; then
  echo "No changes under lib/, changelog not required."
  exit 0
fi
if ! grep -qx 'CHANGELOG.md' <<<"$changed"; then
  echo "ERROR: lib/ changed but CHANGELOG.md has no new entry."
  echo "Add one line under '## Unreleased' in CHANGELOG.md describing the change."
  exit 1
fi
echo "Changelog updated."
