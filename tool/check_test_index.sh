#!/usr/bin/env bash
# Every new test file must be registered in test/INDEX.md (one line per file).
set -euo pipefail
base="${1:-main}"
added="$(git diff --name-only --diff-filter=A "origin/${base}...HEAD" | grep -E '^test/.*_test\.dart$' || true)"
if [ -z "$added" ]; then
  echo "No new test files, index not required."
  exit 0
fi
missing=""
while IFS= read -r file; do
  if [ ! -f test/INDEX.md ] || ! grep -qF -- "$file" test/INDEX.md; then
    missing="${missing}${file}"$'\n'
  fi
done <<<"$added"
if [ -n "$missing" ]; then
  echo "ERROR: new test files are not registered in test/INDEX.md:"
  printf '%s' "$missing"
  echo "Create test/INDEX.md if it does not exist and add one line '- <path>' for each file above."
  exit 1
fi
echo "Test index is up to date."
