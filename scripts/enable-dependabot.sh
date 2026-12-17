#!/usr/bin/env bash
# Switch on Dependabot (and, if asked, related security features) on a repository, without the console.
#
#   scripts/enable-dependabot.sh <owner/repo> [--no-security-updates] [--secret-scanning]
#                                [--push-protection] [--private-reporting]
#
# Always:   Dependabot alerts, plus Dependabot security updates (unless --no-security-updates).
# Opt-in:   --secret-scanning     secret scanning alerts
#           --push-protection     secret scanning push protection (switches on secret scanning too)
#           --private-reporting   private vulnerability reporting (the "Report a vulnerability" button
#                                 that SECURITY.md points to)
#
# Idempotent: prints the state before and after. Needs repo admin and the `repo` scope.
# Secret scanning and push protection are free on public repos; private repos need GitHub Secret
# Protection, and GitHub rejects the call without it (reported here, not fatal).
# Not covered (console-only, or done elsewhere): version updates (merge .github/dependabot.yml via
# scripts/apply.sh), grouped security updates, Dependabot on Actions runners, CodeQL default setup
# (see docs/enable-dependabot.md for its gh api call).
set -euo pipefail
repo="${1:?owner/repo}"; shift
security_updates=true secret=false push=false reporting=false
for a in "$@"; do
  case "$a" in
    --no-security-updates) security_updates=false ;;
    --secret-scanning) secret=true ;;
    --push-protection) secret=true; push=true ;;
    --private-reporting) reporting=true ;;
    *) echo "unknown argument: $a" >&2; exit 2 ;;
  esac
done

state() {
  local alerts fixes sa pvr
  alerts=$(gh api -i "repos/$repo/vulnerability-alerts" 2>/dev/null | head -1 | grep -q ' 204' && echo on || echo off)
  fixes=$(gh api "repos/$repo/automated-security-fixes" --jq 'if .enabled then (if .paused then "on (paused)" else "on" end) else "off" end' 2>/dev/null || echo off)
  sa=$(gh api "repos/$repo" --jq '.security_and_analysis // {} | "secret scanning: \(.secret_scanning.status // "n/a")   push protection: \(.secret_scanning_push_protection.status // "n/a")"' 2>/dev/null || echo "secret scanning: unknown")
  pvr=$(gh api "repos/$repo/private-vulnerability-reporting" --jq 'if .enabled then "on" else "off" end' 2>/dev/null || echo unknown)
  echo "  alerts: $alerts   security updates: $fixes   $sa   private reporting: $pvr"
}

# Run one call; on failure, say why (usually: the plan doesn't include the feature) and carry on.
try() {
  local what="$1"; shift
  local out
  if out=$("$@" 2>&1); then echo "  ok: $what"; else echo "  NOT enabled: $what: $(printf '%s' "$out" | tr '\n' ' ' | cut -c1-160)" >&2; fi
}

echo "Before:"; state
echo "Changes:"
try "Dependabot alerts" gh api -X PUT "repos/$repo/vulnerability-alerts" --silent
$security_updates && try "Dependabot security updates" gh api -X PUT "repos/$repo/automated-security-fixes" --silent
if $secret; then
  body='{"security_and_analysis":{"secret_scanning":{"status":"enabled"}}}'
  $push && body='{"security_and_analysis":{"secret_scanning":{"status":"enabled"},"secret_scanning_push_protection":{"status":"enabled"}}}'
  patch_repo() { printf '%s' "$body" | gh api -X PATCH "repos/$repo" --input - --silent; }
  try "secret scanning$($push && echo ' + push protection')" patch_repo
fi
$reporting && try "private vulnerability reporting" gh api -X PUT "repos/$repo/private-vulnerability-reporting" --silent
echo "After:"; state
echo "Next: version updates (scripts/apply.sh, then merge into the default branch); then scripts/repo-settings.sh if you chose auto-merge."
