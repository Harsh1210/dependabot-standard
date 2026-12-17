#!/usr/bin/env bash
# Self-check for scripts/apply.sh: applies the templates to a throwaway repo and asserts the result.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT
git -C "$t" init -q

"$here/apply.sh" --target "$t" --base-branch release/next --default-branch main --npm-dirs '["/", "/web"]' --with-ci-example >/dev/null

for f in .github/dependabot.yml .github/workflows/dependabot-automerge.yml .github/workflows/ci.example.yml; do
  [ -f "$t/$f" ] || { echo "FAIL: $f not written"; exit 1; }
  ! grep -q '__[A-Z_]*__' "$t/$f" || { echo "FAIL: placeholder left in $f"; exit 1; }
done
grep -q 'target-branch: release/next' "$t/.github/dependabot.yml" || { echo "FAIL: base branch"; exit 1; }
grep -q 'directories: \["/", "/web"\]' "$t/.github/dependabot.yml" || { echo "FAIL: directories"; exit 1; }
grep -q "github.base_ref == 'release/next'" "$t/.github/workflows/dependabot-automerge.yml" || { echo "FAIL: automerge branch"; exit 1; }

# A second run must refuse to overwrite.
if "$here/apply.sh" --target "$t" --base-branch x --default-branch main --npm-dirs '["/"]' >/dev/null 2>&1; then
  echo "FAIL: overwrote existing files without --force"; exit 1
fi
# A non-list --npm-dirs must be rejected.
if "$here/apply.sh" --target "$t" --base-branch x --default-branch main --npm-dirs '/' --force >/dev/null 2>&1; then
  echo "FAIL: accepted a non-list --npm-dirs"; exit 1
fi
echo "selftest: OK"
