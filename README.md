# Dependabot standard

[![License: MIT](https://img.shields.io/github/license/Harsh1210/dependabot-standard?color=blue)](LICENSE)
[![Last commit](https://img.shields.io/github/last-commit/Harsh1210/dependabot-standard)](https://github.com/Harsh1210/dependabot-standard/commits/main)
[![Dependabot](https://img.shields.io/badge/Dependabot-ready-025E8C?logo=dependabot&logoColor=white)](templates/.github/dependabot.yml)
[![GitHub Actions](https://img.shields.io/badge/GitHub_Actions-templates-2088FF?logo=githubactions&logoColor=white)](templates/.github/workflows)
[![CodeQL](https://img.shields.io/badge/CodeQL-included-6f42c1?logo=github&logoColor=white)](templates/.github/workflows/codeql.yml)
[![AI agents](https://img.shields.io/badge/AI_agents-AGENTS.md-111111)](AGENTS.md)

**Stop letting dependency updates pile up.** This repo turns Dependabot on *properly*: security
and maintenance updates arrive daily, routine ones merge themselves once CI is green, risky ones
wait for a human, and your CI stays fast enough that nobody minds. It's copy-ready templates,
scripts that apply them, and a guide written for both people and AI agents.

You choose every optional piece. Each comes with what it does, how much CI time it adds and
whether your GitHub plan includes it, so nothing gets switched on behind your back.

## ⚡ 30-second quick start

You need `gh` (logged in with `repo` + `workflow` scopes) and `jq`.

```sh
git clone https://github.com/Harsh1210/dependabot-standard && cd dependabot-standard

# 1. Switch Dependabot alerts + security updates on (add --secret-scanning --push-protection if you want them)
scripts/enable-dependabot.sh your-org/your-repo

# 2. Drop in the config and workflows you want (here: npm at the repo root + patch/minor auto-merge)
scripts/apply.sh --target ../your-repo --base-branch main --default-branch main \
  --npm-dirs '["/"]' --with-automerge

# 3. Ship it as a PR
cd ../your-repo && git switch -c dependabot-setup && git add .github \
  && git commit -m "Add Dependabot standard" && gh pr create --fill
```

Once that PR is merged, run `scripts/repo-settings.sh your-org/your-repo main "<your CI check names>"`
so auto-merge waits for your checks. Dependabot opens its first PRs within minutes.

**Prefer to hand it off?** Let your AI coding agent do it: see the next section.

## 🤖 Let your AI agent set it up

Claude Code, Cursor, GitHub Copilot, Codex and similar agents can apply this standard for you.
[`AGENTS.md`](AGENTS.md) gives them exact, checkable steps. It also makes them **ask you before
each optional feature**, explaining what it does, the CI time it adds and any plan requirement,
and never merge into your default branch without asking.

**What the agent needs:** a terminal with `git`, `jq` and the `gh` CLI, logged in as an **admin** of
your repository with `repo` and `workflow` scopes. This repo is public, so the agent can clone it
without credentials.

Copy one of these prompts into your agent, from inside your project:

**For an existing repository**

```text
Set up Dependabot in this repository using the standard at
https://github.com/Harsh1210/dependabot-standard.
Clone it to a temporary folder, read its AGENTS.md, and follow those steps exactly:
- ask me before enabling each optional feature (what it does, the CI time it adds, any plan requirement);
- work on a new branch and open a pull request; don't merge into the default branch without asking me;
- report the Dependabot alert counts before and after.
```

**For a new project**

```text
As part of setting up this new project, apply the Dependabot standard from
https://github.com/Harsh1210/dependabot-standard: clone it to a temporary folder, read its
AGENTS.md and follow it. Use the default branch as the integration branch unless I say otherwise,
detect the ecosystems (npm, pip, Docker, Terraform) from the files in this repo, ask me before each
optional feature, and make sure every folder Dependabot updates has a CI job that builds and tests
it. Put it in its own commit or pull request.
```

**Just the baseline, no optional features**

```text
Apply only the core of https://github.com/Harsh1210/dependabot-standard to this repository:
Dependabot alerts, security updates and daily grouped version updates. Follow its AGENTS.md,
treating my answer to every optional feature in its "ask first" step as "no", and don't change
branch protection. Open a pull request; don't merge into the default branch without asking me.
```

### 💡 Make it the default for every new project

Add this to your agent's **global** instructions, so every new project starts with the baseline:

```markdown
## New projects: dependency security baseline
When creating a new project or repository, apply the Dependabot standard from
https://github.com/Harsh1210/dependabot-standard as part of the initial setup:
read its AGENTS.md and follow it, asking me before each optional feature.
```

| Agent | Where global instructions live | Per-project alternative |
|---|---|---|
| Claude Code | `~/.claude/CLAUDE.md` | `CLAUDE.md` in the repo |
| OpenAI Codex | `~/.codex/AGENTS.md` | `AGENTS.md` in the repo |
| Cursor | Settings → Rules → User Rules | `.cursor/rules/*.mdc` |
| GitHub Copilot | Personal custom instructions in Copilot settings | `.github/copilot-instructions.md` |
| Others | Their global "rules" / "instructions" setting | Most read `AGENTS.md` in the repo |

Tool settings move around between releases: if a location above has changed, look for your agent's
"custom instructions" or "rules" setting.

## ✨ What you get

| | Feature | What it means for you |
|---|---|---|
| 🔄 | **Daily grouped updates** | One PR a day with all patch/minor updates, across every folder, instead of a flood of PRs |
| 🤖 | **Safe auto-merge** | Routine updates merge themselves only when every required check passes; majors and security fixes wait for you |
| 🧪 | **Integration branch first** | Updates land on `develop`/`staging`, then reach production with your normal release |
| ⏳ | **Release cooldown** | A new version must be 3 days old before it's proposed, a guard against hijacked packages |
| ⚡ | **Fast CI patterns** | Run only what a change touches, shard slow suites, test only affected files, so a one-folder update finishes in minutes |
| 🛡️ | **Dependency review** | Blocks PRs that add a dependency with a known vulnerability |
| 🔍 | **CodeQL** | Scans your own code for security bugs, on PRs and weekly |
| 🔑 | **Secret scanning + push protection** | Catches leaked keys and tokens, and stops them before they're pushed |
| 📮 | **SECURITY.md + CODEOWNERS** | A clear way to report vulnerabilities, and the right reviewers on dependency and CI changes |
| 🐍🐳🏗️ | **pip, Docker, Terraform** | Optional blocks for Python packages, container base images and Terraform providers |
| 🖱️ / ⌨️ | **Console or CLI** | Every toggle documented both ways: click through the settings, or script it with `gh` |
| 🧭 | **Human + agent guides** | A detailed README (below) and an `AGENTS.md` with exact, checkable steps |

## 📚 The full guide

Everything below is the detailed reference: what each optional feature costs, the files in this
repo, how the flow works, step-by-step setup, day-to-day handling and gotchas.

## Optional features: what each costs you

The **core** (Dependabot alerts, security updates and version updates) is free on every plan and
adds no CI time of its own. Everything else is optional: pick what fits.

Times are rough, for a typical small-to-medium repo on GitHub-hosted runners. "Wall time" is
what a PR waits for; jobs that run in parallel with your existing CI add little wall time, but
they still use runner minutes on private repos. Plan names and prices change: **check GitHub's
current plans** before relying on the cost column.

| Feature | What it does, in plain words | Time added per CI run | Cost / plan requirement | How to turn it on |
|---|---|---|---|---|
| **Auto-merge for patch/minor** | Merges routine npm updates by itself once every required check passes. Majors and security fixes still wait for a person | ~10–20 s, only on Dependabot PRs (tiny workflow) | Free | `apply.sh --with-automerge` + "Allow auto-merge" (`repo-settings.sh`) |
| **Branch protection (required checks)** | Nothing merges into the integration branch unless the chosen checks pass. Auto-merge relies on it; without it, auto-merge merges at once | None (a setting). PRs wait for their checks, as they should | Free on public repos. **Private repos need GitHub Pro (personal) or Team/Enterprise (org)** | Console, or `repo-settings.sh` |
| **Dependency review** | Fails a PR that adds or upgrades a dependency to a version with a known vulnerability | ~15–60 s, in parallel (≈0 wall time) | Free on public repos. **Private repos need GitHub Code Security** (part of Advanced Security) | `apply.sh --with-dependency-review` |
| **CodeQL code scanning** | Scans your own source code for security bugs (injection, unsafe deserialisation, …) and lists findings under Security → Code scanning | ~3–15 min per language per run, in parallel with CI; compiled languages built with `autobuild` take longer. Also runs on pushes to the default branch and weekly | Free on public repos. **Private repos need GitHub Code Security**; on private repos it also uses Actions minutes | `apply.sh --codeql-languages …` (advanced setup) **or** console/CLI "default setup" (no workflow file) |
| **Secret scanning** | Raises an alert when a credential (API key, token, private key, …) is committed | None (runs on GitHub's side) | Free on public repos (often already on). **Private repos need GitHub Secret Protection** | Console, or `enable-dependabot.sh --secret-scanning` |
| **Push protection** | Blocks a `git push` that contains a recognised secret before it lands; the developer can bypass with a stated reason | None in CI; a check of a second or so at push time | Same as secret scanning | Console, or `enable-dependabot.sh --push-protection` |
| **Private vulnerability reporting + SECURITY.md** | Gives outside reporters a private "Report a vulnerability" button, and a policy saying how to report and what to expect | None | Free | `enable-dependabot.sh --private-reporting` + `apply.sh --security-contact …` |
| **CODEOWNERS** | Automatically asks named people or teams to review changes to dependency files and `.github/` | None | Free. *Requiring* code-owner approval is a branch-protection setting (same plan note), and it stops Dependabot PRs from merging themselves | `apply.sh --codeowners '@org/team'` |
| **Extra ecosystems: pip, Docker, Terraform** | Weekly update PRs for Python packages, container base images, and Terraform providers/modules. Never auto-merged by default | None of its own; each PR runs your normal CI | Free | `apply.sh --pip-dirs … / --docker-dirs … / --terraform-dirs …` |
| **Fast-CI patterns** (`ci.example.yml`) | Runs only the jobs and tests a change touches, and splits a slow suite across runners | **Saves** time: often minutes per PR | Free (shards use more parallel runners) | `apply.sh --with-ci-example`, then adapt by hand |

## What's in this repo

| Path | What it is |
|---|---|
| `templates/.github/dependabot.yml` | Daily npm updates to your integration branch, patch/minor grouped, 3-day release cooldown, monthly GitHub Actions updates; optional pip, Docker and Terraform blocks (off until chosen) |
| `templates/.github/workflows/dependabot-automerge.yml` | Queues GitHub auto-merge on Dependabot's npm patch/minor PRs into the integration branch |
| `templates/.github/workflows/dependency-review.yml` | Fails PRs that add a vulnerable dependency (high or worse, configurable) |
| `templates/.github/workflows/codeql.yml` | CodeQL advanced setup: PRs, pushes to the default branch, weekly |
| `templates/.github/workflows/ci.example.yml` | Example CI to adapt: changed areas only, fail-open gates, sharded slow suite, affected-only tests |
| `templates/.github/CODEOWNERS` | Owners for `.github/` and dependency files (npm, Python, Docker, Terraform) |
| `templates/.github/SECURITY.md` | Security policy: how to report privately, response targets, supported versions |
| `docs/enable-dependabot.md` | Every console toggle, step by step, and the CLI equivalent for each |
| `scripts/enable-dependabot.sh` | Switches on Dependabot alerts and security updates; opt-in secret scanning, push protection, private reporting |
| `scripts/apply.sh` | Copies the chosen templates into a repo and fills in the placeholders |
| `scripts/repo-settings.sh` | Turns on "Allow auto-merge" and protects the integration branch with required checks |
| `scripts/alerts-report.sh` | Counts Dependabot alerts (paginated), for real before/after numbers |
| `scripts/selftest.sh` | Self-check for `apply.sh` |

Placeholders: `__BASE_BRANCH__`, `__DEFAULT_BRANCH__`, `__NPM_DIRECTORIES__` / `__PIP_DIRECTORIES__` /
`__DOCKER_DIRECTORIES__` / `__TERRAFORM_DIRECTORIES__` (YAML lists of folders), `__CODEQL_LANGUAGES__`,
`__CODEOWNERS__`, `__SECURITY_CONTACT__` (plus `__ACK_DAYS__`, `__ASSESS_DAYS__`, `__SUPPORTED_VERSIONS__`
with defaults). `apply.sh` fills them; it fails if one is left on a live line.

## How it works once it's on

```
Dependabot (daily, reads config from the DEFAULT branch)
   ├─ version updates ──► PR into __BASE_BRANCH__
   │      ├─ npm patch/minor ──► (if auto-merge chosen) merges when required checks pass
   │      └─ majors, GitHub Actions, pip/Docker/Terraform ──► wait for review
   └─ security updates ──► PR into the DEFAULT branch (always; cannot be changed) ──► never auto-merged
Every PR ──► your CI (+ dependency review, CodeQL if chosen) ──► required checks
__BASE_BRANCH__ ──► your normal release ──► default branch / production
```

## Setup, step by step

**Before you start:** you need admin on the repo, the `gh` CLI with `repo` and `workflow` scopes
(pushing `.github/workflows/*` needs `workflow`), and `jq`. Decide which optional features you
want from the table above.

0. **Switch Dependabot on**, plus any GitHub-side security features you chose:
   `scripts/enable-dependabot.sh owner/repo [--secret-scanning] [--push-protection] [--private-reporting]`.
   Or use the console: [docs/enable-dependabot.md](docs/enable-dependabot.md) has every toggle, both ways.
1. **Pick the branches.** `__BASE_BRANCH__` is where updates land first. If you release straight from `main`, use `main` for both.
2. **Take a baseline:** `scripts/alerts-report.sh owner/repo`. Keep the numbers.
3. **Copy the templates you chose** on a new branch cut from `__BASE_BRANCH__`, e.g.:
   ```sh
   scripts/apply.sh --target ../your-repo --base-branch develop --default-branch main \
     --npm-dirs '["/", "/apps/web"]' --with-automerge --with-dependency-review \
     --codeql-languages '["javascript-typescript"]' --codeowners '@your-org/platform' \
     --security-contact security@example.com
   ```
4. **Make sure CI gates every folder Dependabot can touch.** Each folder in the ecosystem lists
   needs a blocking CI job that installs, builds and tests it. If you chose auto-merge, a folder
   with no CI job auto-merges untested. `ci.example.yml` shows how to keep CI fast.
5. **Merge to `__BASE_BRANCH__`.** If you chose auto-merge or branch protection, then run
   `scripts/repo-settings.sh owner/repo develop "Check A,Check B"` with the exact check names from a
   PR (`gh pr checks <n>`). Include `Dependency review` if you chose it. Run it only after those
   checks exist: a required check that never reports blocks every PR.
6. **Clear the backlog** on `__BASE_BRANCH__`, in its own PR:
   - in each npm folder, `npm audit fix --package-lock-only` (never `--force`). It stays inside your
     declared ranges and usually clears most alerts;
   - critical/high alerts that are left need a major upgrade or an `overrides` entry: one small PR each, tested;
   - some alerts can't be auto-fixed (a parent package pins the vulnerable version, or no fix exists).
     They need `overrides`, removal, or a recorded decision.
7. **Promote to the default branch.** Dependabot version updates do nothing until `dependabot.yml`
   is there, and CodeQL needs to run there too. Ship only this work: cut a branch from the default
   branch, cherry-pick these commits, and for lockfiles see "Lockfiles when promoting" below.
8. **Verify.** Within minutes of the merge, Dependabot opens PRs. Check that:
   - version-update PRs target `__BASE_BRANCH__`;
   - only npm patch/minor PRs show auto-merge enabled;
   - security PRs target the default branch;
   - if chosen, `Dependency review` and `CodeQL` appear on new PRs.

   Re-run `alerts-report.sh owner/repo <date>` for the "fixed since" count.

## Day to day

- **Nothing to do** for green patch/minor PRs, if auto-merge is on. Merges done by the workflow's
  `GITHUB_TOKEN` don't trigger other workflows, so a deploy-on-push to `__BASE_BRANCH__` picks
  them up with the next human merge.
- **Majors, GitHub Actions bumps, pip/Docker/Terraform:** review, test, merge (or close and add an `ignore`).
- **Security PRs into the default branch:** don't merge them there; that skips your integration
  branch. Fix the same package on `__BASE_BRANCH__` and release it; Dependabot closes its PR once
  the alert is resolved.
- **Code scanning and secret scanning alerts:** see the repository's **Security** tab. Push
  protection bypasses show there too: review each one.

### When the daily group PR fails

All npm patch/minor updates arrive in **one** PR across all folders, so one bad update blocks the rest.

1. Read the failing check. A stricter linter plugin, a typing change and a flaky test are typical.
2. Fix small lint/type fallout in a PR of your own on top of Dependabot's commit, and close Dependabot's PR.
3. If an update breaks things, **hold it back**: pin the old version (`npm install pkg@x.y.z --save-exact`)
   and add an `ignore` for its minors in `dependabot.yml`. Track the real fix, then remove both.
4. To find which update makes a test fail, revert candidates to their old versions and run the test
   **5 times per candidate**. A single run misleads on a flaky test.
5. Also check `dependency-group` and `update-type` in the auto-merge run's log: one major that
   slipped into the group marks the whole PR major, and auto-merge stands back.

### Lockfiles when promoting

- If a folder's `package.json` is identical on both branches, copy `__BASE_BRANCH__`'s lockfile
  **verbatim**: production then runs exactly what you tested.
- Regenerating the lockfile on the default branch drifts to newer releases. Do it only when the
  `package.json` files differ, then compare top-level versions against the integration branch.

## Gotchas

- `dependabot.yml` is read **only from the default branch**. `target-branch` applies to version updates only.
- Security-update PRs **always** target the default branch and ignore `target-branch` and `cooldown`.
- A required check that is **skipped** counts as **passing**. Path-filtered CI must fail open (see `ci.example.yml`), or a broken filter lets PRs merge untested.
- Matrix jobs report one check per shard. Protect a gate job with a stable name, not the shards.
- Free runners for private repos have 2 cores. Splitting a slow suite across runners helps; in-process parallel flags barely do.
- `gh pr merge --auto` on a branch **without** required checks merges immediately.
- CodeQL default setup and the `codeql.yml` workflow (advanced setup) can't both be on. Pick one.
- "Require review from Code Owners" on the integration branch stops Dependabot PRs from merging themselves.
- The alerts API pages at 100. Always paginate, or you under-count.
- Branch protection's PUT **replaces** the whole configuration (`repo-settings.sh` refuses to unless `--force`).
- Some actions (e.g. `dependency-review-action`) publish only exact version tags, so pin those exactly. Dependabot's github-actions updates keep the pins current.

## Making changes to this repo

Run `scripts/selftest.sh` after editing `apply.sh` or the templates.
