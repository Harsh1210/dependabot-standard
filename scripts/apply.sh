#!/usr/bin/env bash
# Copy the templates into a target repo and fill in the placeholders. Only dependabot.yml is
# always written; every other piece is opt-in, so you (or the agent, after asking) choose each one.
#
#   scripts/apply.sh --target <repo-dir> --base-branch <branch> --default-branch <branch> [options]
#
# Ecosystems (YAML lists of folders, e.g. '["/", "/web"]'):
#   --npm-dirs LIST            npm block (omit it to drop npm from dependabot.yml)
#   --pip-dirs LIST            switch on the pip block
#   --docker-dirs LIST         switch on the docker block
#   --terraform-dirs LIST      switch on the terraform block
# Optional features:
#   --with-automerge           .github/workflows/dependabot-automerge.yml (npm patch/minor)
#   --with-dependency-review   .github/workflows/dependency-review.yml
#   --codeql-languages LIST    .github/workflows/codeql.yml, e.g. '["javascript-typescript"]'
#   --codeowners OWNERS        .github/CODEOWNERS, e.g. '@your-org/platform'
#   --security-contact EMAIL   .github/SECURITY.md   [--ack-days 3] [--assess-days 10]
#                              [--supported-versions 'latest release only']
#   --with-ci-example          .github/workflows/ci.example.yml (to adapt by hand)
#   --force                    overwrite files that already exist
#
# Commits nothing: review `git diff`, then commit on a branch.
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
target="" base="" default="" npm="" pip="" docker="" terraform="" langs="" owners="" contact=""
ack=3 assess=10 supported="latest release only" automerge=false review=false ci=false force=false
while [ $# -gt 0 ]; do
  case "$1" in
    --target) target="$2"; shift 2 ;;
    --base-branch) base="$2"; shift 2 ;;
    --default-branch) default="$2"; shift 2 ;;
    --npm-dirs) npm="$2"; shift 2 ;;
    --pip-dirs) pip="$2"; shift 2 ;;
    --docker-dirs) docker="$2"; shift 2 ;;
    --terraform-dirs) terraform="$2"; shift 2 ;;
    --codeql-languages) langs="$2"; shift 2 ;;
    --codeowners) owners="$2"; shift 2 ;;
    --security-contact) contact="$2"; shift 2 ;;
    --ack-days) ack="$2"; shift 2 ;;
    --assess-days) assess="$2"; shift 2 ;;
    --supported-versions) supported="$2"; shift 2 ;;
    --with-automerge) automerge=true; shift ;;
    --with-dependency-review) review=true; shift ;;
    --with-ci-example) ci=true; shift ;;
    --force) force=true; shift ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done
usage() { sed -n 2,22p "$0" >&2; exit 2; }
[ -n "$target" ] && [ -n "$base" ] && [ -n "$default" ] || usage
[ -d "$target/.git" ] || { echo "not a git repo: $target" >&2; exit 2; }
for v in "$npm" "$pip" "$docker" "$terraform" "$langs"; do
  [ -z "$v" ] || [[ "$v" == \[*\] ]] || { echo "folder/language lists must be YAML lists, e.g. '[\"/\"]': got $v" >&2; exit 2; }
done
[ -n "$npm$pip$docker$terraform" ] || echo "note: no ecosystem folders given; dependabot.yml will only update GitHub Actions" >&2

files=(".github/dependabot.yml")
$automerge && files+=(".github/workflows/dependabot-automerge.yml")
$review && files+=(".github/workflows/dependency-review.yml")
[ -n "$langs" ] && files+=(".github/workflows/codeql.yml")
[ -n "$owners" ] && files+=(".github/CODEOWNERS")
[ -n "$contact" ] && files+=(".github/SECURITY.md")
$ci && files+=(".github/workflows/ci.example.yml")

for f in "${files[@]}"; do
  if [ -e "$target/$f" ] && ! $force; then echo "exists, not overwriting (use --force): $f" >&2; exit 1; fi
done

# dependabot.yml blocks: drop npm when not asked for; switch on pip/docker/terraform when asked for.
blocks() {
  awk -v npm="$npm" -v pip="$pip" -v docker="$docker" -v terraform="$terraform" '
    /^ *# >>> / { name = $3; on[name] = 1 }
    {
      inb = 0; for (n in on) if (on[n]) inb = n
      if (inb == "npm" && npm == "") { if ($0 ~ /^ *# <<< npm/) on["npm"] = 0; next }
      if ((inb == "pip" && pip != "") || (inb == "docker" && docker != "") || (inb == "terraform" && terraform != "")) sub(/#~ /, "")
      if ($0 ~ /^ *# <<< /) on[$3] = 0
      print
    }'
}

esc() { printf '%s' "$1" | sed -e 's/[|&\\]/\\&/g'; }   # make a value safe as a sed replacement
# Substitute a placeholder only when its value was given, so switched-off optional blocks keep
# their placeholders for whoever turns them on later by hand.
subs=()
add() { [ -n "$2" ] && subs+=(-e "s|__$1__|$(esc "$2")|g"); return 0; }
add BASE_BRANCH "$base"; add DEFAULT_BRANCH "$default"
add NPM_DIRECTORIES "$npm"; add PIP_DIRECTORIES "$pip"; add DOCKER_DIRECTORIES "$docker"; add TERRAFORM_DIRECTORIES "$terraform"
add CODEQL_LANGUAGES "$langs"; add CODEOWNERS "$owners"
add SECURITY_CONTACT "$contact"; add ACK_DAYS "$ack"; add ASSESS_DAYS "$assess"; add SUPPORTED_VERSIONS "$supported"
for f in "${files[@]}"; do
  mkdir -p "$(dirname "$target/$f")"
  src="$here/templates/$f"
  { if [ "$f" = .github/dependabot.yml ]; then blocks < "$src"; else cat "$src"; fi; } | sed "${subs[@]}" > "$target/$f"
  # Placeholders may remain only inside comments (the switched-off optional blocks).
  if grep -vE '^[[:space:]]*#' "$target/$f" | grep -q '__[A-Z_]*__'; then echo "unfilled placeholder left in $f" >&2; exit 1; fi
  case "$f" in
    *.yml)
      if command -v ruby >/dev/null; then ruby -ryaml -e "YAML.load_file(ARGV[0])" "$target/$f"
      elif python3 -c 'import yaml' 2>/dev/null; then python3 -c 'import sys,yaml; yaml.safe_load(open(sys.argv[1]))' "$target/$f"
      else echo "warning: no YAML parser found, $f not validated" >&2; fi ;;
  esac
  echo "wrote $f"
done
echo "Next: review 'git -C $target diff', commit on a branch, then follow README (or AGENTS.md)."
