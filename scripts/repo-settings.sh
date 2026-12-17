#!/usr/bin/env bash
# Turn on "Allow auto-merge" and protect the branch Dependabot PRs target, so auto-merge waits
# for these status checks.
#
#   scripts/repo-settings.sh <owner/repo> <branch> "<check name>,<check name>,..." [--force]
#
# Check names are the jobs' `name:` values exactly as they appear on a PR (gh pr checks <n>).
# Use one check per area, never a matrix shard, never a non-blocking job.
# Settings: strict=false (PRs need not be up to date with the branch), admins may bypass, no
# required reviews (those would block auto-merge). Refuses to replace existing protection on the
# branch unless --force, because this call overwrites it entirely.
set -euo pipefail
repo="${1:?owner/repo}" branch="${2:?branch}" checks="${3:?comma-separated check names}" force="${4:-}"

echo "Current protection on $branch:"
if current=$(gh api "repos/$repo/branches/$branch/protection" 2>/dev/null); then
  echo "$current" | jq '{checks: .required_status_checks.contexts, strict: .required_status_checks.strict, reviews: (.required_pull_request_reviews != null)}'
  [ "$force" = "--force" ] || { echo "Branch is already protected. Merge these settings in by hand, or re-run with --force to replace them." >&2; exit 1; }
else
  echo "  none"
fi

gh api -X PATCH "repos/$repo" -F allow_auto_merge=true --jq '"allow_auto_merge: \(.allow_auto_merge)"'

jq -n --arg c "$checks" '{
  required_status_checks: {strict: false, contexts: ($c | split(",") | map(gsub("^\\s+|\\s+$"; "")))},
  enforce_admins: false, required_pull_request_reviews: null, restrictions: null
}' | gh api -X PUT "repos/$repo/branches/$branch/protection" --input - \
  --jq '{checks: .required_status_checks.contexts, strict: .required_status_checks.strict, admins_bypass: (.enforce_admins.enabled | not)}'
