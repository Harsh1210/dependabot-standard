# Enabling Dependabot on a repository

The pieces Dependabot needs, and where each is switched on. Do this before the setup steps in
the [README](../README.md). You need **admin** on the repository.

| Piece | What it does | Console | CLI |
|---|---|---|---|
| Dependency graph | Lets GitHub see your dependencies. Alerts need it | ✓ | on by default for public repos; enabling alerts turns it on for private repos |
| Dependabot alerts | Flags known vulnerabilities in your dependencies | ✓ | `scripts/enable-dependabot.sh` |
| Dependabot security updates | Opens PRs that fix alerts. They **always** target the default branch | ✓ | `scripts/enable-dependabot.sh` |
| Dependabot version updates | Opens routine update PRs on a schedule | **No toggle.** Merging `.github/dependabot.yml` into the default branch turns it on | `scripts/apply.sh`, then merge |
| Allow auto-merge | Lets the auto-merge workflow queue merges | ✓ | `scripts/repo-settings.sh` |
| Branch protection with required checks | What auto-merge waits for | ✓ | `scripts/repo-settings.sh` |

GitHub renames these screens from time to time. If a label below doesn't match exactly, look
for the nearest equivalent on the same page.

## In the GitHub web console

1. Open the repository → **Settings**.
2. **Settings → Code security** (on some accounts: *Code security and analysis*, or *Advanced Security*):
   1. **Dependency graph**: *Enable*. Private repos may show it as enabled once alerts are on.
   2. **Dependabot alerts**: *Enable*.
   3. **Dependabot security updates**: *Enable*. These PRs always target the default branch, and
      the standard never auto-merges them (see README → Day to day).
   4. **Grouped security updates**: optional. One PR per ecosystem instead of one per package.
      Fewer PRs, but one failure blocks the group.
   5. **Dependabot version updates**: leave the *Configure* button alone. It creates a bare
      `dependabot.yml` on the default branch. Use `templates/.github/dependabot.yml` through
      `scripts/apply.sh` instead.
3. **Settings → General → Pull Requests**:
   - tick **Allow auto-merge**;
   - optionally tick **Automatically delete head branches**, so Dependabot's branches don't pile up.
4. **Settings → Branches** (or **Rules → Rulesets**), for the branch Dependabot PRs target (`__BASE_BRANCH__`):
   - add a rule with **Require status checks to pass before merging**;
   - search for and add one check per area, using the job names as they appear on a PR. Not
     matrix shards, and not non-blocking jobs;
   - **leave off** *Require branches to be up to date* (strict). It makes every PR rebase after
     each merge, and Dependabot's daily PRs would queue behind each other;
   - **leave off** *Require approvals*: auto-merge would wait forever;
   - leave admins able to bypass, unless your policy says otherwise.

   Do this only **after** those checks have run at least once on a PR. A required check that
   never reports blocks every PR.
5. **Settings → Actions → General → Workflow permissions**: the default (*Read repository
   contents*) is fine. The auto-merge workflow asks for the write permissions it needs in its own
   `permissions:` block.
6. Optional: **Settings → Code security → Dependabot on Actions runners**. Dependabot jobs then
   run as Actions runs (event `dynamic`), so you can read their logs. On some accounts this is on
   by default.

## From the CLI

All the console toggles above, except grouped security updates and "Dependabot on Actions
runners", have an API. Commands assume `gh` is logged in as a repo admin, with `repo` scope.

```sh
# Alerts + security updates (idempotent; prints the state before and after)
scripts/enable-dependabot.sh owner/repo

# Version updates: copy the config and workflow, then merge them into the DEFAULT branch
scripts/apply.sh --target ../repo --base-branch develop --default-branch main --npm-dirs '["/"]'

# Auto-merge + branch protection (after the required checks have run once)
scripts/repo-settings.sh owner/repo develop "Check A,Check B"
```

The raw calls, if you'd rather not use the scripts:

```sh
# Dependabot alerts: enable / check (204 = on, 404 = off)
gh api -X PUT    repos/OWNER/REPO/vulnerability-alerts
gh api -i        repos/OWNER/REPO/vulnerability-alerts | head -1

# Dependabot security updates: enable / check ({"enabled":true,"paused":false})
gh api -X PUT    repos/OWNER/REPO/automated-security-fixes
gh api           repos/OWNER/REPO/automated-security-fixes

# Allow auto-merge / delete head branches
gh api -X PATCH  repos/OWNER/REPO -F allow_auto_merge=true -F delete_branch_on_merge=true

# Is Dependabot running? Recent update jobs (when it runs on Actions runners), and its PRs
gh run list -R OWNER/REPO --event dynamic --limit 10
gh pr list  -R OWNER/REPO --author app/dependabot --state all --limit 20
```

To turn a piece **off**, use `-X DELETE` on the same `vulnerability-alerts` or
`automated-security-fixes` endpoint. Disabling alerts also stops security updates.
