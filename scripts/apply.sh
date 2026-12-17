#!/usr/bin/env bash
# Copy the templates into a target repo and fill in the placeholders.
#
#   scripts/apply.sh --target <repo-dir> --base-branch <branch> --default-branch <branch> \
#                    --npm-dirs '["/", "/web"]' [--with-ci-example] [--force]
#
# Writes <repo-dir>/.github/dependabot.yml and .github/workflows/dependabot-automerge.yml
# (+ .github/workflows/ci.example.yml with --with-ci-example). Refuses to overwrite an existing
# file unless --force. Commits nothing: review the diff, then commit on a branch.
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
target="" base="" default="" dirs="" ci=false force=false
while [ $# -gt 0 ]; do
  case "$1" in
    --target) target="$2"; shift 2 ;;
    --base-branch) base="$2"; shift 2 ;;
    --default-branch) default="$2"; shift 2 ;;
    --npm-dirs) dirs="$2"; shift 2 ;;
    --with-ci-example) ci=true; shift ;;
    --force) force=true; shift ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done
[ -n "$target" ] && [ -n "$base" ] && [ -n "$default" ] && [ -n "$dirs" ] || { sed -n 2,9p "$0" >&2; exit 2; }
[ -d "$target/.git" ] || { echo "not a git repo: $target" >&2; exit 2; }
[[ "$dirs" == \[*\] ]] || { echo "--npm-dirs must be a YAML list, e.g. '[\"/\", \"/web\"]'" >&2; exit 2; }

files=(".github/dependabot.yml" ".github/workflows/dependabot-automerge.yml")
$ci && files+=(".github/workflows/ci.example.yml")

for f in "${files[@]}"; do
  if [ -e "$target/$f" ] && ! $force; then echo "exists, not overwriting (use --force): $f" >&2; exit 1; fi
done
for f in "${files[@]}"; do
  mkdir -p "$(dirname "$target/$f")"
  # | as the sed delimiter: branch names may contain /
  sed -e "s|__BASE_BRANCH__|$base|g" -e "s|__DEFAULT_BRANCH__|$default|g" -e "s|__NPM_DIRECTORIES__|$dirs|g" \
    "$here/templates/$f" > "$target/$f"
  if grep -q '__[A-Z_]*__' "$target/$f"; then echo "unfilled placeholder left in $f" >&2; exit 1; fi
  if command -v ruby >/dev/null; then ruby -ryaml -e "YAML.load_file(ARGV[0])" "$target/$f"
  elif python3 -c 'import yaml' 2>/dev/null; then python3 -c 'import sys,yaml; yaml.safe_load(open(sys.argv[1]))' "$target/$f"
  else echo "warning: no YAML parser found, $f not validated" >&2; fi
  echo "wrote $f"
done
echo "Next: review 'git -C $target diff', commit on a branch, and follow README steps 4-8."
