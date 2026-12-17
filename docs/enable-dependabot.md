# Enabling Dependabot and related security features

Where each piece is switched on, in the GitHub web console and from the CLI. You need **admin** on
the repository. Pieces marked *optional* are covered in the README table "Optional features",
which says what each does, what it costs in CI time, and which GitHub plan it needs. Choose
before switching them on.

| Piece | Core / optional | Console | CLI |
|---|---|---|---|
| Dependency graph | core | ✓ | on by default for public repos; enabling alerts turns it on for private repos |
| Dependabot alerts | core | ✓ | `scripts/enable-dependabot.sh` |
| Dependabot security updates | core | ✓ | `scripts/enable-dependabot.sh` (skip with `--no-security-updates`) |
| Dependabot version updates | core | **No toggle.** Merging `.github/dependabot.yml` into the default branch turns it on | `scripts/apply.sh`, then merge |
| Allow auto-merge | optional | ✓ | `scripts/repo-settings.sh` |
| Branch protection with required checks | optional | ✓ | `scripts/repo-settings.sh` |
| Dependency review | optional | No toggle: a workflow (needs the dependency graph) | `scripts/apply.sh --with-dependency-review` |
| CodeQL code scanning | optional | ✓ (default setup) | `gh api` (default setup) or `scripts/apply.sh --codeql-languages` (advanced setup) |
| Secret scanning | optional | ✓ | `scripts/enable-dependabot.sh --secret-scanning` |
| Push protection | optional | ✓ | `scripts/enable-dependabot.sh --push-protection` |
| Private vulnerability reporting | optional | ✓ | `scripts/enable-dependabot.sh --private-reporting` |

GitHub renames these screens from time to time. If a label below doesn't match exactly, look for
the nearest equivalent on the same page. On private repos, several optional pieces appear only
once your plan includes GitHub Code Security or GitHub Secret Protection.

## In the GitHub web console

1. Open the repository → **Settings**.
2. **Settings → Code security** (on some accounts: *Code security and analysis*, or *Advanced Security*):
   1. **Dependency graph**: *Enable*. Private repos may show it as enabled once alerts are on.
   2. **Dependabot alerts**: *Enable*.
   3. **Dependabot security updates**: *Enable*. These PRs always target the default branch, and the
      standard never auto-merges them (see README → Day to day).
   4. **Grouped security updates**: optional. One PR per ecosystem instead of one per package.
      Fewer PRs, but one failure blocks the group.
   5. **Dependabot version updates**: leave the *Configure* button alone. It creates a bare
      `dependabot.yml` on the default branch. Use `templates/.github/dependabot.yml` through
      `scripts/apply.sh` instead.
   6. *Optional.* **Code scanning → CodeQL analysis → Set up → Default**: GitHub picks the languages
      and runs CodeQL with no workflow file. Choose **Advanced** instead only if you want to edit the
      workflow (that is `templates/.github/workflows/codeql.yml`). Never both.
   7. *Optional.* **Secret Protection** (or *Secret scanning*) → *Enable*, then **Push protection** → *Enable*.
      Push protection blocks pushes that contain a recognised secret; developers can bypass with a
      reason, and bypasses are listed under Security → Secret scanning.
   8. *Optional.* **Private vulnerability reporting** → *Enable*. This adds the "Report a
      vulnerability" button that `SECURITY.md` points to.
3. *Optional, if you chose auto-merge.* **Settings → General → Pull Requests**:
   - tick **Allow auto-merge**;
   - optionally tick **Automatically delete head branches**, so Dependabot's branches don't pile up.
4. *Optional, if you chose branch protection.* **Settings → Branches** (or **Rules → Rulesets**),
   for the branch Dependabot PRs target (`__BASE_BRANCH__`):
   - add a rule with **Require status checks to pass before merging**;
   - search for and add one check per area, using the job names as they appear on a PR. Not matrix
     shards, and not non-blocking jobs. Add `Dependency review` if you chose it. CodeQL's checks
     can be required too, but a slow CodeQL run then delays every merge;
   - **leave off** *Require branches to be up to date* (strict). It makes every PR rebase after each
     merge, and Dependabot's daily PRs would queue behind each other;
   - **leave off** *Require approvals* and *Require review from Code Owners*: auto-merge would wait forever;
   - leave admins able to bypass, unless your policy says otherwise.

   Do this only **after** those checks have run at least once on a PR. A required check that never
   reports blocks every PR. Private repos need GitHub Pro / Team / Enterprise for branch protection.
5. **Settings → Actions → General → Workflow permissions**: the default (*Read repository
   contents*) is fine. Each workflow in `templates/` asks for the permissions it needs in its own
   `permissions:` block.
6. Optional: **Settings → Code security → Dependabot on Actions runners**. Dependabot jobs then run
   as Actions runs (event `dynamic`), so you can read their logs. On some accounts this is on by default.

## From the CLI

Commands assume `gh` is logged in as a repo admin, with `repo` scope.

```sh
# Core: alerts + security updates. Add the optional flags you chose. Idempotent: prints the
# state before and after, and reports (without failing) a feature your plan doesn't include.
scripts/enable-dependabot.sh owner/repo --secret-scanning --push-protection --private-reporting

# Version updates + the workflow/file templates you chose; merge the result into the DEFAULT branch
scripts/apply.sh --target ../repo --base-branch develop --default-branch main --npm-dirs '["/"]' \
  --with-automerge --with-dependency-review --codeql-languages '["javascript-typescript"]'

# Auto-merge + branch protection (after the required checks have run once)
scripts/repo-settings.sh owner/repo develop "Check A,Check B,Dependency review"
```

The raw calls, if you'd rather not use the scripts:

```sh
# Dependabot alerts: enable / check (204 = on, 404 = off)
gh api -X PUT    repos/OWNER/REPO/vulnerability-alerts
gh api -i        repos/OWNER/REPO/vulnerability-alerts | head -1

# Dependabot security updates: enable / check ({"enabled":true,"paused":false})
gh api -X PUT    repos/OWNER/REPO/automated-security-fixes
gh api           repos/OWNER/REPO/automated-security-fixes

# Secret scanning + push protection: enable / check
printf '%s' '{"security_and_analysis":{"secret_scanning":{"status":"enabled"},"secret_scanning_push_protection":{"status":"enabled"}}}' \
  | gh api -X PATCH repos/OWNER/REPO --input -
gh api repos/OWNER/REPO --jq .security_and_analysis

# Private vulnerability reporting: enable / check ({"enabled":true})
gh api -X PUT    repos/OWNER/REPO/private-vulnerability-reporting
gh api           repos/OWNER/REPO/private-vulnerability-reporting

# CodeQL default setup (no workflow file): enable / check. Don't combine with codeql.yml.
gh api -X PATCH  repos/OWNER/REPO/code-scanning/default-setup -f state=configured
gh api           repos/OWNER/REPO/code-scanning/default-setup

# Allow auto-merge / delete head branches
gh api -X PATCH  repos/OWNER/REPO -F allow_auto_merge=true -F delete_branch_on_merge=true

# Is Dependabot running? Recent update jobs (when it runs on Actions runners), and its PRs
gh run list -R OWNER/REPO --event dynamic --limit 10
gh pr list  -R OWNER/REPO --author app/dependabot --state all --limit 20
```

To turn a piece **off**:
- `-X DELETE` on `vulnerability-alerts`, `automated-security-fixes` or `private-vulnerability-reporting`
  (disabling alerts also stops security updates);
- `"status":"disabled"` in the `security_and_analysis` body;
- `-f state=not-configured` on `code-scanning/default-setup`.
