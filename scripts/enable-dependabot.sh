#!/usr/bin/env bash
# Enable Dependabot alerts and Dependabot security updates on a repository, without the console.
#
#   scripts/enable-dependabot.sh <owner/repo> [--no-security-updates]
#
# Idempotent: prints the state before and after. Needs repo admin and the `repo` scope.
# Version updates have no toggle: they start once .github/dependabot.yml is on the default branch
# (scripts/apply.sh). Grouped security updates and "Dependabot on Actions runners" are
# console-only (docs/enable-dependabot.md).
set -euo pipefail
repo="${1:?owner/repo}" security_updates=true
[ "${2:-}" = "--no-security-updates" ] && security_updates=false

state() {
  local alerts fixes
  alerts=$(gh api -i "repos/$repo/vulnerability-alerts" 2>/dev/null | head -1 | grep -q ' 204' && echo on || echo off)
  fixes=$(gh api "repos/$repo/automated-security-fixes" --jq 'if .enabled then (if .paused then "on (paused)" else "on" end) else "off" end' 2>/dev/null || echo off)
  echo "  alerts: $alerts   security updates: $fixes"
}

echo "Before:"; state
gh api -X PUT "repos/$repo/vulnerability-alerts" --silent
$security_updates && gh api -X PUT "repos/$repo/automated-security-fixes" --silent
echo "After:"; state
echo "Next: version updates (scripts/apply.sh, then merge into the default branch), then scripts/repo-settings.sh."
