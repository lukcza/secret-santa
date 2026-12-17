#!/usr/bin/env bash
# Every change under lib/ needs a line in CHANGELOG.md (under "Unreleased"),
# and the line must end with the GitHub id of this pull request as "(pr-<id>)".
set -euo pipefail
base="${1:-main}"
pr="${2:-}"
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
if [ -n "$pr" ]; then
  added="$(git diff "origin/${base}...HEAD" -- CHANGELOG.md | grep -E '^\+[^+]' || true)"
  if ! grep -qF -- "(pr-${pr})" <<<"$added"; then
    echo "ERROR: the CHANGELOG.md entry does not carry this pull request id."
    echo "End the line you added with (pr-${pr})."
    exit 1
  fi
fi
echo "Changelog updated."
