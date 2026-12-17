# AGENTS.md: applying the Dependabot standard to a repository

Exact steps for an AI agent. README.md explains each step for humans; docs/enable-dependabot.md
lists every console and CLI toggle. Do the steps in order. Each one ends with a **check**; don't
continue past a failed check.

## Rules

- **Ask before enabling any optional feature** (step 1). Turn on only what the person says yes to;
  never "all of them" by default. The core (Dependabot alerts, security updates, version updates)
  is the only thing you set up without asking, and you still say that you're doing it.
- **Ask the human before any merge into the default branch.** It usually deploys production. A
  merge into the integration branch (`BASE`) is fine once its required checks pass, unless the
  human says otherwise.
- **Never replace existing branch protection.** `scripts/repo-settings.sh` refuses without
  `--force`. If the branch is already protected, show the human the current rules and ask.
- **Never `npm audit fix --force`**, never `--no-verify`, never force-push a shared branch.
- **Before every merge**, re-fetch the target branch and confirm two things: (a) its tip is the one
  your PR was tested against, or the PR has been re-tested since; (b) no other open PR edits the
  same files. If (b) fails, tell the human.
- **Commit with explicit paths.** Never `git add -A` in a repo that may have untracked
  `node_modules` or build output. Assert that `git diff --cached --name-only | grep -c node_modules` is 0.
- **Report real numbers.** Use `scripts/alerts-report.sh` (it paginates), not estimates, and say
  which unit you mean: npm audit counts packages, Dependabot counts alerts.
- Use a separate git worktree per PR, so a shared checkout or other sessions are never disturbed.

## Inputs to collect first

| Name | How to get it |
|---|---|
| `REPO` (owner/name) | `gh repo view --json nameWithOwner` |
| `DEFAULT` | `gh repo view --json defaultBranchRef --jq .defaultBranchRef.name` |
| `BASE` | Ask the human which branch updates should land on first (often `develop`/`staging`). If none, `BASE=DEFAULT` |
| `VISIBILITY` | `gh repo view --json visibility --jq .visibility`. Decides which optional features need a paid plan |
| Ecosystem folders | npm: `git ls-files '*package-lock.json' \| xargs -n1 dirname`. pip: folders with `requirements*.txt` / `pyproject.toml` / `Pipfile`. Docker: folders with a `Dockerfile`. Terraform: folders with `*.tf`. Format each as a YAML list, `/` for the root, e.g. `["/", "/web"]` |
| CI jobs | `.github/workflows/*.yml`; job `name:` values as shown by `gh pr checks <recent PR>` |
| Languages (for CodeQL) | `gh api repos/$REPO/languages`. Map to CodeQL names: `javascript-typescript`, `python`, `go`, `java-kotlin`, `csharp`, `c-cpp`, `ruby`, `swift`, `rust`, `actions` |

## Steps

**0. Core: switch Dependabot on.** Tell the person: "I'm turning on Dependabot alerts and security
updates. They're free and add no CI time."
```sh
scripts/enable-dependabot.sh "$REPO"
```
Check: the "After:" line shows `alerts: on   security updates: on`. Version updates have no toggle:
they start in step 8, when `dependabot.yml` reaches the default branch.

**1. Ask first: choose the optional features.** Ask about each feature below **one by one** (or
as one checklist if the person prefers). For each, say in plain words what it does, the time it
adds per CI run, and the cost or plan requirement, adjusted for `VISIBILITY` (public repos get the
security features free).
- Record each answer as yes / no / later.
- Don't proceed until every item has an answer.
- If a feature needs a plan the repo doesn't have, say so and suggest skipping it.

| # | Feature | Say this (plain words) | Time added per CI run | Cost / plan | If yes |
|---|---|---|---|---|---|
| 1 | Auto-merge for patch/minor | "Routine npm updates merge themselves once every required check passes. Majors and security fixes still wait for you." | ~10–20 s, only on Dependabot PRs | Free | `apply.sh --with-automerge`, and needs #2 |
| 2 | Branch protection (required checks) | "Nothing merges into `BASE` unless the chosen checks pass. Auto-merge depends on this." | None (a setting) | Free on public; **private needs GitHub Pro / Team / Enterprise** | step 6, `repo-settings.sh` |
| 3 | Dependency review | "Fails a PR that adds or upgrades a dependency to a version with a known vulnerability." | ~15–60 s, in parallel (≈0 wall time) | Free on public; **private needs GitHub Code Security** | `apply.sh --with-dependency-review` |
| 4 | CodeQL code scanning | "Scans your own code for security bugs and lists them under Security → Code scanning." | ~3–15 min per language per run, in parallel; plus pushes to the default branch and weekly | Free on public; **private needs GitHub Code Security** (and uses Actions minutes) | default setup (`gh api …/code-scanning/default-setup -f state=configured`) **or** `apply.sh --codeql-languages`. Ask which; never both |
| 5 | Secret scanning | "Alerts when a password, key or token is committed." | None (GitHub-side) | Free on public; **private needs GitHub Secret Protection** | `enable-dependabot.sh --secret-scanning` |
| 6 | Push protection | "Blocks a push that contains a recognised secret before it lands; a developer can bypass with a reason." | None in CI; ~1 s at push time | Same as #5 | `enable-dependabot.sh --push-protection` |
| 7 | Private vulnerability reporting + SECURITY.md | "Gives outsiders a private way to report a security bug, and a policy saying how and what to expect." | None | Free | `enable-dependabot.sh --private-reporting` + `apply.sh --security-contact <email>` (ask for the email) |
| 8 | CODEOWNERS | "Automatically asks the named owners to review changes to dependency files and CI config." | None | Free. Don't also *require* code-owner review on `BASE` if #1 is yes | `apply.sh --codeowners '<owners>'` (ask for owners) |
| 9 | Extra ecosystems (only those found) | "Weekly update PRs for Python packages / Docker base images / Terraform providers. Not auto-merged." | None of its own; each PR runs normal CI | Free | `apply.sh --pip-dirs / --docker-dirs / --terraform-dirs` |
| 10 | Fast-CI patterns | "Make CI run only what a change touches, so daily update PRs stay quick." | **Saves** time | Free | `apply.sh --with-ci-example`, then adapt by hand (step 4) |

Check: a written list of answers, which you repeat back to the person before continuing.

**2. Baseline.**
```sh
scripts/alerts-report.sh "$REPO" > /tmp/alerts-before.txt
```
Check: totals per severity are printed. Save them for the final report.

**3. GitHub-side features the person chose** (#5, #6, #7):
```sh
scripts/enable-dependabot.sh "$REPO" [--secret-scanning] [--push-protection] [--private-reporting]
```
For CodeQL default setup (#4, if chosen):
`gh api -X PATCH "repos/$REPO/code-scanning/default-setup" -f state=configured`.
Check: the "After:" line shows each chosen feature as `enabled` / `on`. A "NOT enabled" line means
the plan lacks it: tell the person and continue without it.

**4. Branch and copy the chosen templates.** Pass only the flags for features the person said yes to.
```sh
git fetch origin "$BASE" && git worktree add -b dependabot-setup ../wt-dependabot "origin/$BASE"
scripts/apply.sh --target ../wt-dependabot --base-branch "$BASE" --default-branch "$DEFAULT" \
  --npm-dirs "$NPM_DIRS" [--pip-dirs …] [--docker-dirs …] [--terraform-dirs …] \
  [--with-automerge] [--with-dependency-review] [--codeql-languages '[…]'] \
  [--codeowners '…'] [--security-contact '…'] [--with-ci-example]
```
Check: `apply.sh` prints `wrote …` for exactly the chosen files and exits 0. It fails on an
unfilled placeholder.

**5. CI coverage.** For every folder in the ecosystem lists, find a CI job that installs, builds
and tests it on `pull_request` into `BASE`.
- If a folder has none, add one in the same PR. With auto-merge on, a folder without a blocking
  job auto-merges untested.
- If #10 is yes, adapt `ci.example.yml` to the repo: real folders, commands, test runner.

Check: on the PR from step 6, `gh pr checks` shows one passing job per folder, plus `Dependency
review` / `CodeQL` if chosen.

**6. Open the PR into `BASE`; merge when green; then settings.**
```sh
git -C ../wt-dependabot add .github   # only the files apply.sh wrote, plus any CI files you added
git -C ../wt-dependabot commit -m "Dependabot: daily grouped updates to $BASE (+ chosen security features)"
git -C ../wt-dependabot push -u origin dependabot-setup
gh pr create -R "$REPO" --base "$BASE" --head dependabot-setup --title "Dependabot setup" --body "…"
```
After merge, if #1 or #2 is yes (required checks = one per area, plus `Dependency review` if
chosen; never a matrix shard or a non-blocking job):
```sh
scripts/repo-settings.sh "$REPO" "$BASE" "Check A,Check B[,Dependency review]"
```
Check: the output shows the checks, `strict: false`, `admins_bypass: true`. If it refused because
the branch is already protected, stop and ask the human.

**7. Clear the backlog.** In a new worktree from `BASE`:
```sh
for d in <each npm folder>; do (cd "$d" && npm audit fix --package-lock-only); done
```
Then, per folder: install, build, full tests, typecheck. Fix any breakage the updates cause (e.g.
a stricter tool rejecting old code) in the same PR, without changing behaviour.
- Compare test results against `BASE` **by failing file list**, not pass/fail. Pre-existing
  failures aren't yours; new ones are.
- Remaining critical/high alerts: one PR each (major upgrade or `overrides`), tested.
- Alerts with no fix, or pinned by a parent package: list them for the human with options
  (override, remove the dependency, or accept with a reason).

Check: per-folder `npm audit` counts, before and after, in the PR body.

**8. Promote to `DEFAULT`** (skip if `BASE=DEFAULT`). **Ask the human first.**
- Cut a branch from `origin/$DEFAULT` and cherry-pick only this work's commits, never a merge of `BASE`.
- Lockfiles: for each folder, if `package.json` is identical to `BASE`'s
  (`git diff --quiet origin/$BASE -- <dir>/package.json`), take `BASE`'s lockfile verbatim
  (`git checkout origin/$BASE -- <dir>/package-lock.json`). Otherwise regenerate the lockfile and
  compare the direct dependencies' versions with `BASE`'s.
- Run the full build and tests on the promotion branch, open the PR, apply the pre-merge rules, and
  merge only with the human's go-ahead.

Check: `gh api "repos/$REPO/contents/.github/dependabot.yml?ref=$DEFAULT"` returns the file.

**9. Verify.** Wait about 5 minutes, then:
```sh
gh pr list -R "$REPO" --author app/dependabot --state all --json number,baseRefName,title,autoMergeRequest \
  --jq '.[] | "#\(.number) [\(.baseRefName)] auto-merge=\(.autoMergeRequest != null) \(.title)"'
```
Check, and report each to the human:
- version-update PRs target `BASE`;
- auto-merge is on **only** for npm patch/minor PRs (and only if #1 is yes);
- security PRs target `DEFAULT`;
- chosen checks (`Dependency review`, `CodeQL`) appear on new PRs;
- `scripts/enable-dependabot.sh "$REPO"` still shows the chosen features on.

**10. Report.** Re-run `scripts/alerts-report.sh "$REPO" <today>` and give the human:
- alert counts before and after;
- the features chosen, and the ones declined or deferred;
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
   versions. Run the test **5 times per candidate** and compare pass counts; single runs mislead on
   flaky tests. Restore `package.json` and the lockfile from a saved copy after each try.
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
- **CodeQL default setup and `codeql.yml` conflict:** advanced-setup uploads are rejected while
  default setup is on.
- **"Require review from Code Owners" on `BASE` blocks Dependabot auto-merge.**
- **Pin actions that publish only exact tags.** `dependency-review-action` has no floating major
  tag; check with `gh api repos/<owner>/<action>/git/ref/tags/<vN>` before pinning a major.
- **Shells:**
  - in zsh, a variable named `path` overwrites `PATH`;
  - `$VAR:r`-style suffixes are zsh modifiers. Write `${VAR}:refs/...`;
  - zsh doesn't split `$var` into words. Pass arguments explicitly.
- **Test-runner majors (e.g. vitest 2 → 4):**
  - a mock written as an arrow function can't be called with `new`;
  - synchronous tests that overrun the timeout now fail. Raise `testTimeout` rather than rewriting tests.
- **Vite security releases may enforce `server.fs.allow` on `?raw` imports from outside the project root.**
