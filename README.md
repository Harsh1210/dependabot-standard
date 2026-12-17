# Dependabot standard

A tested way to switch on Dependabot for an npm repo (single package or monorepo), so that:

- security and maintenance updates arrive **daily**, grouped into one PR;
- **patch and minor updates merge themselves**, but only after your CI passes;
- major upgrades and security fixes **wait for a human**;
- updates land on an **integration branch first** (e.g. `develop` / `staging`), then reach production with your normal release;
- CI is **fast enough** for daily PRs, because it runs only what a change touches.

Agents: follow [AGENTS.md](AGENTS.md). It has the same steps as exact commands.

## What's in this repo

| Path | What it is |
|---|---|
| `templates/.github/dependabot.yml` | Daily npm updates to your integration branch, patch/minor grouped, 3-day release cooldown, monthly GitHub Actions updates |
| `templates/.github/workflows/dependabot-automerge.yml` | Queues GitHub auto-merge on Dependabot's npm patch/minor PRs into the integration branch |
| `templates/.github/workflows/ci.example.yml` | Example CI to adapt: runs only changed areas, fails open, splits a slow suite across runners, runs only affected tests |
| `docs/enable-dependabot.md` | Switching Dependabot on: every console toggle, step by step, and the CLI equivalents |
| `scripts/enable-dependabot.sh` | Turns on Dependabot alerts and security updates without the console |
| `scripts/apply.sh` | Copies the templates into a repo and fills in the placeholders |
| `scripts/repo-settings.sh` | Turns on "Allow auto-merge" and protects the integration branch with required checks |
| `scripts/alerts-report.sh` | Counts Dependabot alerts (paginated), for real before/after numbers |
| `scripts/selftest.sh` | Self-check for `apply.sh` |

Placeholders: `__BASE_BRANCH__` (the branch Dependabot PRs target), `__DEFAULT_BRANCH__` (usually `main`), `__NPM_DIRECTORIES__` (YAML list of folders with a `package.json`).

## How it works once it's on

```
Dependabot (daily, reads config from the DEFAULT branch)
   ├─ version updates ──► PR into __BASE_BRANCH__
   │      ├─ npm patch/minor ──► auto-merge queued ──► merges when required checks pass
   │      └─ majors, GitHub Actions ──► wait for review
   └─ security updates ──► PR into the DEFAULT branch (always; cannot be changed) ──► never auto-merged
__BASE_BRANCH__ ──► your normal release ──► default branch / production
```

## Setup, step by step

**Before you start:** you need admin on the repo, the `gh` CLI with `repo` and `workflow` scopes (pushing `.github/workflows/*` needs `workflow`), and `jq`.

0. **Switch Dependabot on.** Turn on alerts and security updates, either in the console (Settings → Code security) or with `scripts/enable-dependabot.sh owner/repo`. Every toggle, in both forms, is in [docs/enable-dependabot.md](docs/enable-dependabot.md).
1. **Pick the branches.** `__BASE_BRANCH__` is where updates land first. If you release straight from `main`, use `main` for both.
2. **Take a baseline:** `scripts/alerts-report.sh owner/repo`. Keep the numbers.
3. **Copy the templates** on a new branch cut from `__BASE_BRANCH__`:
   ```sh
   scripts/apply.sh --target ../your-repo --base-branch develop --default-branch main \
     --npm-dirs '["/", "/apps/web"]'            # add --with-ci-example to get the CI example
   ```
4. **Make sure CI gates every folder Dependabot can touch.** Each folder in `__NPM_DIRECTORIES__` needs a blocking CI job that installs (`npm ci`), builds and tests it. A folder with no CI job auto-merges untested. `ci.example.yml` shows how to keep that fast.
5. **Merge to `__BASE_BRANCH__`**, then run
   `scripts/repo-settings.sh owner/repo develop "Check A,Check B"` with the exact check names from a PR (`gh pr checks <n>`). Run it only after those checks exist: a required check that never reports blocks every PR.
6. **Clear the backlog** on `__BASE_BRANCH__`, in its own PR:
   - in each folder, `npm audit fix --package-lock-only` (never `--force`). It stays inside your declared ranges and usually clears most alerts;
   - critical/high alerts that are left need a major upgrade or an `overrides` entry: one small PR each, tested;
   - some alerts can't be auto-fixed (a parent package pins the vulnerable version, or no fix exists). They need `overrides`, removal, or a recorded decision.
7. **Promote to the default branch.** Dependabot does nothing until `dependabot.yml` is there. Ship only this work, not whatever else sits on `__BASE_BRANCH__`: cut a branch from the default branch, cherry-pick these commits, and for lockfiles see "Lockfiles when promoting" below.
8. **Verify.** Within minutes of the merge, Dependabot opens PRs. Check that:
   - version-update PRs target `__BASE_BRANCH__`;
   - only npm patch/minor PRs show auto-merge enabled;
   - security PRs target the default branch.

   Re-run `alerts-report.sh owner/repo <date>` for the "fixed since" count.

## Day to day

- **Nothing to do** for green patch/minor PRs: they merge themselves. Merges done by the workflow's `GITHUB_TOKEN` don't trigger other workflows, so a deploy-on-push to `__BASE_BRANCH__` picks them up with the next human merge.
- **Majors and GitHub Actions bumps:** review, test, merge (or close and add an `ignore`).
- **Security PRs into the default branch:** don't merge them there; that skips your integration branch. Fix the same package on `__BASE_BRANCH__` and release it; Dependabot closes its PR once the alert is resolved.

### When the daily group PR fails

All patch/minor updates arrive in **one** PR across all folders, so one bad update blocks the rest.

1. Read the failing check. A stricter linter plugin, a typing change and a flaky test are typical.
2. Fix small lint/type fallout in a PR of your own on top of Dependabot's commit, and close Dependabot's PR.
3. If an update breaks things, **hold it back**: pin the old version (`npm install pkg@x.y.z --save-exact`) and add an `ignore` for its minors in `dependabot.yml`. Track the real fix, then remove both.
4. To find which update makes a test fail, revert candidates to their old versions and run the test **5 times per candidate**. A single run misleads on a flaky test.
5. Also check `dependency-group` and `update-type` in the auto-merge run's log: one major that slipped into the group marks the whole PR major, and auto-merge stands back.

### Lockfiles when promoting

- If a folder's `package.json` is identical on both branches, copy `__BASE_BRANCH__`'s lockfile **verbatim**: production then runs exactly what you tested.
- Regenerating the lockfile on the default branch drifts to newer releases. Do it only when the `package.json` files differ, then compare top-level versions against the integration branch.

## Gotchas

- `dependabot.yml` is read **only from the default branch**. `target-branch` applies to version updates only.
- Security-update PRs **always** target the default branch and ignore `target-branch` and `cooldown`.
- A required check that is **skipped** counts as **passing**. Path-filtered CI must fail open (see `ci.example.yml`), or a broken filter lets PRs merge untested.
- Matrix jobs report one check per shard. Protect a gate job with a stable name, not the shards.
- Free runners for private repos have 2 cores. Splitting a slow suite across runners helps; in-process parallel flags barely do.
- `gh pr merge --auto` on a branch **without** required checks merges immediately.
- The alerts API pages at 100. Always paginate, or you under-count.
- Branch protection's PUT **replaces** the whole configuration (`repo-settings.sh` refuses to unless `--force`).

## Making changes to this repo

Run `scripts/selftest.sh` after editing `apply.sh` or the templates.
