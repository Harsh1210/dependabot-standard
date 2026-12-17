#!/usr/bin/env bash
# Self-check for scripts/apply.sh: applies the templates to throwaway repos and asserts the results.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
fail() { echo "FAIL: $*"; exit 1; }
parse() { if command -v ruby >/dev/null; then ruby -ryaml -e "YAML.load_file(ARGV[0])" "$1"; else python3 -c 'import sys,yaml; yaml.safe_load(open(sys.argv[1]))' "$1"; fi; }
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT

# 1. Everything on: npm + pip, docker/terraform left off, every optional file.
t="$work/full"; git init -q "$t"
"$here/apply.sh" --target "$t" --base-branch release/next --default-branch main \
  --npm-dirs '["/", "/web"]' --pip-dirs '["/api"]' \
  --with-automerge --with-dependency-review --codeql-languages '["javascript-typescript", "python"]' \
  --codeowners '@example-org/platform' --security-contact 'security@example.com' \
  --supported-versions 'v2.x & later' --with-ci-example >/dev/null
for f in .github/dependabot.yml .github/workflows/dependabot-automerge.yml .github/workflows/dependency-review.yml \
         .github/workflows/codeql.yml .github/CODEOWNERS .github/SECURITY.md .github/workflows/ci.example.yml; do
  [ -f "$t/$f" ] || fail "$f not written"
  ! grep -vE '^[[:space:]]*#' "$t/$f" | grep -q '__[A-Z_]*__' || fail "placeholder left in $f"
done
d="$t/.github/dependabot.yml"; parse "$d"
grep -q 'target-branch: release/next' "$d" || fail "base branch"
grep -q 'directories: \["/", "/web"\]' "$d" || fail "npm directories"
grep -qE '^  - package-ecosystem: pip$' "$d" || fail "pip block not switched on"
grep -q 'directories: \["/api"\]' "$d" || fail "pip directories"
grep -qE '^  #~ - package-ecosystem: docker$' "$d" || fail "docker block should stay off"
grep -q '#~   directories: __DOCKER_DIRECTORIES__' "$d" || fail "switched-off block lost its placeholder"
[ "$(grep -cE '^  - package-ecosystem: ' "$d")" = 3 ] || fail "expected npm, pip, github-actions"
grep -q "github.base_ref == 'release/next'" "$t/.github/workflows/dependabot-automerge.yml" || fail "automerge branch"
grep -q 'language: \["javascript-typescript", "python"\]' "$t/.github/workflows/codeql.yml" || fail "codeql languages"
grep -q 'branches: \[main, release/next\]' "$t/.github/workflows/dependency-review.yml" || fail "dependency-review branches"
grep -q '^/.github/ *@example-org/platform$' "$t/.github/CODEOWNERS" || fail "codeowners"
grep -q 'v2.x & later' "$t/.github/SECURITY.md" || fail "sed-special characters in values"
for f in "$t"/.github/workflows/*.yml; do parse "$f"; done

# 2. No npm: the npm block disappears and the file still parses; optional files aren't written.
t="$work/none"; git init -q "$t"
"$here/apply.sh" --target "$t" --base-branch main --default-branch main --docker-dirs '["/"]' >/dev/null 2>&1
d="$t/.github/dependabot.yml"; parse "$d"
! grep -q 'package-ecosystem: npm' "$d" || fail "npm block not removed"
grep -qE '^  - package-ecosystem: docker$' "$d" || fail "docker block not switched on"
[ ! -e "$t/.github/workflows/dependabot-automerge.yml" ] || fail "automerge written without --with-automerge"
[ ! -e "$t/.github/CODEOWNERS" ] || fail "CODEOWNERS written without --codeowners"

# 3. Refusals.
"$here/apply.sh" --target "$work/full" --base-branch x --default-branch main --npm-dirs '["/"]' >/dev/null 2>&1 \
  && fail "overwrote existing files without --force"
"$here/apply.sh" --target "$work/none" --base-branch x --default-branch main --npm-dirs '/' --force >/dev/null 2>&1 \
  && fail "accepted a non-list --npm-dirs"
echo "selftest: OK"
