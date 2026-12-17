# AGENTS.md: applying the Dependabot standard to a repository

Exact steps for an AI agent. The human explanation of each step is in README.md; the console and
CLI toggles are in docs/enable-dependabot.md. Do the steps in order. Each one ends with a **check**;
don't continue past a failed check.

## Rules

- **Ask the human before any merge into the default branch.** It usually deploys production. A
  merge into the integration branch (`BASE`) is fine once its required checks pass, unless the
  human says otherwise.
- **Never replace existing branch protection.** `scripts/repo-settings.sh` refuses without
  `--force`. If the branch is already protected, show the human the current rules and ask.
- **Never `npm audit fix --force`**, never `--no-verify`, never force-push a shared branch.
- **Before every merge**, re-fetch the target branch and confirm two things: (a) its tip is the
  one your PR was tested against, or the PR has been re-tested since; (b) no other open PR edits
  the same files. If (b) fails, tell the human.
- **Commit with explicit paths.** Never `git add -A` in a repo that may have untracked
  `node_modules` or build output. Assert that `git diff --cached --name-only | grep -c node_modules` is 0.
- **Report real numbers.** Use `scripts/alerts-report.sh` (it paginates), not estimates, and
  say which unit you mean: npm audit counts packages, Dependabot counts alerts.
- Use a separate git worktree per PR, so a shared checkout or other sessions are never disturbed.

## Inputs to collect first

| Name | How to get it |
|---|---|
| `REPO` (owner/name) | `gh repo view --json nameWithOwner` |
| `DEFAULT` | `gh repo view --json defaultBranchRef --jq .defaultBranchRef.name` |
| `BASE` | Ask the human which branch updates should land on first (often `develop`/`staging`). If none, `BASE=DEFAULT` |
| `DIRS` | Every folder with a `package-lock.json`: `git ls-files '*package-lock.json' \| xargs -n1 dirname`. Format as a YAML list, `/` for the root, e.g. `["/", "/web"]` |
| CI jobs | `.github/workflows/*.yml`; job `name:` values as shown by `gh pr checks <recent PR>` |

## Steps

**0. Switch Dependabot on.**
```sh
scripts/enable-dependabot.sh "$REPO"
```
Check: the "After:" line shows `alerts: on   security updates: on`. Version updates have no toggle:
they start in step 7.

**1. Baseline.**
```sh
scripts/alerts-report.sh "$REPO" > /tmp/alerts-before.txt
```
Check: totals per severity are printed. Save them for the final report.

**2. Branch and copy the templates.**
```sh
git fetch origin "$BASE" && git worktree add -b dependabot-setup ../wt-dependabot "origin/$BASE"
scripts/apply.sh --target ../wt-dependabot --base-branch "$BASE" --default-branch "$DEFAULT" --npm-dirs "$DIRS"
```
Check: `apply.sh` prints `wrote ...` for both files. Running `grep -r '__[A-Z_]*__' ../wt-dependabot/.github`
finds nothing.

**3. CI coverage.** For every folder in `DIRS`, find a CI job that runs `npm ci`, the build and
the tests for that folder on `pull_request` into `BASE`.
- If a folder has none, add one in the same PR. A folder without a blocking job auto-merges untested.
- If CI takes over about 10 minutes, offer the human the patterns in
  `templates/.github/workflows/ci.example.yml`: changed-area gating (fail-open), sharding behind a
  gate job, affected-only tests. Apply them only with agreement.

Check: on the PR from step 4, `gh pr checks` shows one passing job per folder.

**4. Open the PR into `BASE`; merge when green.**
```sh
git -C ../wt-dependabot add .github/dependabot.yml .github/workflows/dependabot-automerge.yml   # + any CI files
git -C ../wt-dependabot commit -m "Dependabot: daily grouped updates to $BASE, patch/minor auto-merge"
git -C ../wt-dependabot push -u origin dependabot-setup
gh pr create -R "$REPO" --base "$BASE" --head dependabot-setup --title "Dependabot setup" --body "..."
```
Check: all checks pass. Apply the pre-merge rules, then `gh pr merge <n> --squash`.

**5. Repo settings.** Required checks = one per area, never a matrix shard or a non-blocking job.
```sh
scripts/repo-settings.sh "$REPO" "$BASE" "Check A,Check B"
```
Check: the output shows the checks, `strict: false`, `admins_bypass: true`. If it refused because
the branch is already protected, stop and ask the human.

**6. Clear the backlog.** In a new worktree from `BASE`:
```sh
for d in <each folder>; do (cd "$d" && npm audit fix --package-lock-only); done
```
Then, per folder: `npm ci`, the build, the full tests, and the typecheck. Fix any breakage the
updates cause (e.g. a stricter tool rejecting old code) in the same PR, without changing behaviour.
- Compare test results against `BASE` **by failing file list**, not pass/fail. Pre-existing
  failures aren't yours; new ones are.
- Remaining critical/high alerts: one PR each (major upgrade or `overrides`), tested.
- Some alerts have no fix, or are pinned by a parent package. List them for the human with
  options: override, remove the dependency, or accept with a reason.

Check: `npm audit --json | jq .metadata.vulnerabilities` per folder, before and after, in the PR body.

**7. Promote to `DEFAULT`** (skip if `BASE=DEFAULT`). **Ask the human first.**
- Cut a branch from `origin/$DEFAULT` and cherry-pick only this work's commits, never a merge of `BASE`.
- Lockfiles: for each folder, if `package.json` is identical to `BASE`'s
  (`git diff --quiet origin/$BASE -- <dir>/package.json`), take `BASE`'s lockfile verbatim
  (`git checkout origin/$BASE -- <dir>/package-lock.json`). Otherwise regenerate the lockfile and
  compare the direct dependencies' versions with `BASE`'s.
- Run the full build and tests on the promotion branch, open the PR, apply the pre-merge rules, and merge only with the human's go-ahead.

Check: `gh api "repos/$REPO/contents/.github/dependabot.yml?ref=$DEFAULT"` returns the file.

**8. Verify Dependabot.** Wait about 5 minutes, then:
```sh
gh pr list -R "$REPO" --author app/dependabot --state all --json number,baseRefName,title,autoMergeRequest \
  --jq '.[] | "#\(.number) [\(.baseRefName)] auto-merge=\(.autoMergeRequest != null) \(.title)"'
```
Check, and report each to the human:
- version-update PRs target `BASE`;
- auto-merge is on **only** for npm patch/minor PRs;
- majors and GitHub Actions bumps have it off;
- security PRs target `DEFAULT`.

**9. Report.** Re-run `scripts/alerts-report.sh "$REPO" <today>` and give the human:
- alert counts before and after;
- what was fixed and what's left (each with its fix path);
- which PRs wait for review;
- anything held back, with the reason.

## Ongoing: when the daily group PR fails

1. `gh pr checks <n>`, then read the failing job's log.
2. **Lint or type fallout from tool upgrades:** fix it in your own PR on top of Dependabot's commit
   (`git cherry-pick` the Dependabot commit onto a branch from `BASE`), then close Dependabot's PR
   with a comment linking yours.
3. **An update that breaks behaviour, types or tests:** hold it back.
   `npm install <pkg>@<old> --save-exact`, plus this under the npm entry in `dependabot.yml`:
   ```yaml
   ignore:
     - dependency-name: "<pkg>"
       update-types: ["version-update:semver-minor"]
   ```
   Record why, and what fix lets it be removed.
4. **A test that fails only with the update:** bisect by reverting candidate packages to `BASE`'s
   versions. Run the test **5 times per candidate** and compare pass counts; single runs mislead
   on flaky tests. Restore `package.json` and the lockfile from a saved copy after each try.
5. **Auto-merge didn't queue on a green patch/minor PR:** read the auto-merge workflow's log for
   `update-type`. A grouped PR containing one major is reported as major. That's correct
   behaviour: review it by hand.

## Gotchas that cost time

- **`dependabot.yml` only works from the default branch.** Security PRs always target the default
  branch, and `cooldown` doesn't apply to them.
- **A skipped required check counts as passing.** Path-filtered CI gates must fail open:
  `if: !cancelled() && (needs.changes.result != 'success' || <area changed>)`.
- **Merges made with `GITHUB_TOKEN` trigger no other workflows** (deploy-on-push, CI-on-push).
- **`gh pr merge --auto` without required checks merges immediately.**
- **Shells:**
  - in zsh, a variable named `path` overwrites `PATH`;
  - `$VAR:r`-style suffixes are zsh modifiers. Write `${VAR}:refs/...`.
- **Test-runner majors (e.g. vitest 2 → 4):**
  - a mock written as an arrow function can't be called with `new`;
  - synchronous tests that overrun the timeout now fail. Raise `testTimeout` rather than rewriting tests.
- **Vite security releases may enforce `server.fs.allow` on `?raw` imports from outside the project root.**
