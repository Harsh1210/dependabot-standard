#!/usr/bin/env bash
# Count a repo's Dependabot alerts, so before/after numbers are real, not estimates.
#
#   scripts/alerts-report.sh <owner/repo> [fixed-since YYYY-MM-DD]
#
# Paginates: the API returns at most 100 alerts per page, and reading only the first page is the
# easiest way to under-count.
set -euo pipefail
repo="${1:?owner/repo}" since="${2:-}"
api() { gh api --paginate "repos/$repo/dependabot/alerts?$1&per_page=100"; }

echo "== open alerts by severity"
api state=open | jq -r '.[].security_advisory.severity' | sort | uniq -c | sort -rn

echo "== open alerts by manifest, severity, direct/transitive, runtime/development"
api state=open | jq -r '.[] | [.dependency.manifest_path, .security_advisory.severity, .dependency.relationship, .dependency.scope] | @tsv' \
  | sort | uniq -c | sort -k2,2 -k1,1nr

echo "== open alerts with no patched version"
api state=open | jq -r '.[] | select(.security_vulnerability.first_patched_version == null) | "\(.dependency.manifest_path)\t\(.dependency.package.name)"' | sort -u

if [ -n "$since" ]; then
  echo "== fixed since $since"
  api state=fixed | jq -r --arg s "$since" '.[] | select(.fixed_at >= $s) | .security_advisory.severity' | sort | uniq -c | sort -rn
fi
