# Software factory kit

An agent-neutral SDLC pipeline driven entirely by GitHub issues, labels and PRs through the `gh` CLI.
Works with **Claude Code**, **Codex** and **OpenCode**: one set of prompts, three thin adapters.

## Diagram to files

| Stage | Component | Where it lives |
|---|---|---|
| Planning | Human input | `.github/ISSUE_TEMPLATE/*`, label `factory:spec` |
| Planning | Feature planner, Feedback digest, Backlog groomer | `.factory/agents/{planner,digest,groomer}.md` |
| Build | Builder agent, Bug fixer agent | `.factory/agents/{builder,fixer}.md` |
| Build | Agent sandbox | the GitHub Actions runner (or your local checkout) |
| Build | Repo rules | `AGENTS.md`, `CLAUDE.md` |
| Review | PR reviewer, PR shepherd | `.factory/agents/{reviewer,shepherd}.md` |
| Review | CI pipeline, Merge policy | your CI, `.factory/risk-tiers.tsv`, `merge-pr.sh` |
| Deploy | Merge verifier, UI verifier | `.factory/agents/{verifier,uiverify}.md`, `.factory/ui-flows.md` |
| Deploy | Deploy platform, Feature flags | your platform; flag rule in `AGENTS.md` |
| Operate | Incident, Perf, Auditor, Metrics | `.factory/agents/{incident,perf,auditor,metrics}.md` |

## Flow

1. A human opens a **Spec** issue and adds `factory:spec`. The planner creates small `status:ready` issues.
2. `factory-build` picks the next ready issue (bugs first, dependencies respected). The builder or fixer claims it, branches `factory/issue-N-slug`, implements, and opens a **draft PR** with `Closes #N`.
3. `factory-review` computes `risk:*` from changed paths (deterministic) and runs the reviewer, which sets `review:approved` or `review:changes-requested`.
4. The shepherd fixes comments and CI, then calls `merge-pr.sh`. Low risk merges automatically; other tiers need a human approval.
5. `factory-verify` smoke-tests the merge and the deployment, filing `source:verifier` bugs. `factory-incident` handles alerts. Scheduled agents digest feedback, groom the backlog, watch perf, publish metrics, and audit the agents.
6. Feedback loop: incident, verifier, perf and audit issues feed the digest and the fixer. The auditor proposes prompt changes as a draft PR that a human must approve.

## Where agents run: herdr, tmux, or the current terminal

`run-agent.sh` never opens a second hidden session. Each run gets its own pane or window so you can watch it, and the runner waits for it to finish:

1. **herdr** if a herdr server is reachable (keep `herdr` open in another terminal). One workspace per repo, one tab per run.
2. otherwise **tmux** (session `factory`, one window per run; `tmux attach -t factory`).
3. otherwise the **current terminal** (plain headless run). CI always uses this.

Force a backend with `FACTORY_MUX=herdr|tmux|none`. If a multiplexer is present but its setup fails, the runner falls back to the next one and says so. Open the live view any time with `.factory/bin/factory attach`. Panes inherit the multiplexer's environment, not yours, so the runner writes a private, self-deleting job script that carries the credentials the run needs.

The herdr integration follows the documented CLI (`workspace`, `tab create`, `pane run`); herdr's CLI changes between versions, so if a call fails the runner falls back instead of stopping. Interactive sessions can also use the **native subagents** generated into `.claude/agents/factory-<agent>.md` and `.opencode/agents/factory-<agent>.md` (reviewer is read-only).

## Reports

Every run ends with a report (`STATUS: done|noop|blocked|failed`, optional `TARGET: #N` and `PR: #M`, then Summary, What I did, Evidence, Decisions and assumptions, Needs human, Next). The runner redacts secrets, **posts it as a comment on the issue and PR** (or the `factory:dashboard` issue when the run has no target), and keeps a copy in `.factory/reports/` with the log. `noop` runs are not posted. A run that crashes or writes no report still gets a comment with its exit code and log tail. In CI the reports are also uploaded as workflow artifacts. Interactive sessions post with `.factory/bin/report.sh post <agent> <file> [issue-or-pr]`.

## Ask the factory: "what now?"

- `.factory/bin/factory next` (or `next-action.sh`, add `--json`) reads live GitHub state and prints what to do next, in order: setup gaps, items waiting for you, work the factory can start, or idle. Read-only.
- The **factory-guide skill** (`.claude/skills/factory-guide/SKILL.md`, read by Claude Code and OpenCode; Codex is pointed to it from `AGENTS.md`) answers "what now?", "how do I use this?" and "why is this stuck?" using that script. `/factory-guide` runs the same thing as a command.

## Setup

```bash
gh auth login
.factory/bin/init.sh claude                 # or: codex | opencode   (idempotent, safe to re-run)
.factory/bin/init.sh opencode --token-from-gh   # sandbox shortcut: also stores your gh login token as FACTORY_TOKEN
```
`init.sh` is turnkey. It detects your stack (node, python, go, rust) and fills the Project commands in `AGENTS.md`; scaffolds a workflow named `CI` if you have none; picks a **live** tool-calling model for opencode+NVIDIA (no hardcoded default to go stale); generates the command and subagent adapters; **seeds an empty remote** with an initial commit on `main`; enables squash-merge and branch auto-delete; creates labels and variables; then runs `doctor.sh`. Flags: `--engine`, `--model`, `--token-from-gh`, `--yes`, `--skip-ci`, `--no-seed`. If the remote already has commits it pushes nothing and tells you to commit the kit (workflows only run from the default branch).

What it cannot do for you: create secrets with values only you have.

| Item | Why |
|---|---|
| Secret `FACTORY_TOKEN` | A PAT or GitHub App token. PRs and labels created with the default `GITHUB_TOKEN` do **not** trigger other workflows, so the chain would stop after the builder. **Classic PAT:** scopes `repo` + `read:org`. **Fine-grained PAT:** Contents RW, Issues RW, Pull requests RW, Actions R, **Checks R, Commit statuses R**, Metadata R. |
| Provider secret | `ANTHROPIC_API_KEY` or `CLAUDE_CODE_OAUTH_TOKEN` (claude), `OPENAI_API_KEY` (codex), `NVIDIA_API_KEY` (opencode + NVIDIA). |
| `.factory/risk-tiers.tsv`, `.github/CODEOWNERS` | Your sensitive paths and human owners. |
| Branch protection | Require CI and (for high risk) code-owner review on the default branch. |
| Variable `FACTORY_ENABLED` | Set to `false` to pause every agent instantly. |
| Variable `FACTORY_AUTOMERGE_TIERS` | `low` at first. Widen to `low,medium` only after the data justifies it. |

**Token problems are caught early.** `doctor.sh` exercises the exact GitHub calls the scripts make (reads with the same JSON fields, a throwaway-label write, PR checks) and prints the fix for any permission failure; every workflow runs `doctor.sh --ci` first, so a bad token or missing key fails in seconds instead of mid-run. Label changes use the REST API (`labels.sh`) instead of `gh issue/pr edit`, which resolve extra metadata over GraphQL and can demand `read:org` or project scopes.

## Using NVIDIA NIM (free) instead of Anthropic or OpenAI

Use the **OpenCode** engine: it talks to NVIDIA's OpenAI-compatible endpoint through the `nvidia` provider in `opencode.json`. The key is read from `NVIDIA_API_KEY` and never stored in a file. No model is hardcoded: NIM retires models, so the kit asks the live `/models` listing.

```bash
export NVIDIA_API_KEY=nvapi-...                     # key from build.nvidia.com
npm install -g opencode-ai
.factory/bin/init.sh opencode --token-from-gh       # picks a working model, writes opencode.json + FACTORY_MODEL
gh secret set NVIDIA_API_KEY
```
- `nim-check.sh --list` shows ranked candidates; `--pick --write` tries them in order (chat, then a tool call) and records the first that works; `nim-check.sh <id>` checks one model. `NIM_PREFER=<regex>` ranks a family first; `NIM_TRY=15` widens the search.
- Model strings are `provider/model-id`, so ids that contain a slash look like `nvidia/meta/llama-3.3-...`.
- `doctor.sh` reports a model that is no longer served before any agent runs; re-run `nim-check.sh --pick --write`.

**Rate limits (free tier, community docs report about 40 requests per minute; verify on build.nvidia.com).** Runs now cope: a 429 is retried with backoff (`FACTORY_RETRIES`, default 2, `FACTORY_RETRY_SLEEP`, default 60s times the attempt) and the work resumes on the same branch instead of restarting; if a model keeps failing or has been retired, the next one in `FACTORY_MODEL_FALLBACKS` (comma list) is used. Keep specs small and `FACTORY_AUTOMERGE_TIERS=low`; some `needs-human` and failed runs are normal on the free tier.

## Known failure modes and what handles them

| Symptom | Cause | What the kit does |
|---|---|---|
| Workflow fails with missing `read:org` or "Resource not accessible" | token lacks a scope or permission | labels via REST; `doctor.sh` names the exact fix; CI preflight fails in seconds; `init.sh --token-from-gh` for sandboxes |
| Shepherd stuck on its own check | `gh pr checks` includes the running `factory-ship` job | `merge-pr.sh` ignores `factory-*` checks (`FACTORY_IGNORE_CHECKS`) |
| Exit 8 and exit 1 treated alike | pending vs failing CI | `merge-pr.sh` exits **6** (running, wait) vs **3** (failing, fix) vs **7** (no CI / unreadable); the shepherd acts on each |
| A run hangs for hours | a check never finishes | `factory next` flags factory runs older than `FACTORY_STUCK_MIN` (30) with the `gh run cancel` command |
| Empty repo, wrong default branch | nothing to push to | `init.sh` seeds `main` and sets it as default |
| Agent will not start: model gone | retired model | picker is dynamic; `doctor.sh` and fallbacks |

Still manual by design: approving medium and high risk PRs (the safety model), and secrets only you hold.

## Using it locally

```bash
# any engine, same prompts (runs in herdr/tmux when available)
FACTORY_AGENT=claude   .factory/bin/run-agent.sh builder 12
FACTORY_AGENT=codex    .factory/bin/run-agent.sh builder 12
FACTORY_AGENT=opencode .factory/bin/run-agent.sh builder 12
FACTORY_DRY_RUN=1 .factory/bin/run-agent.sh planner 3   # preview mutations
```
- **Anywhere:** `.factory/bin/factory next` tells you what to do; `factory run builder 12`; `factory attach` to watch.
- **Claude Code:** `/factory-builder 12`, `/factory-planner 3`, `/factory-reviewer 45` (commands in `.claude/commands`).
- **OpenCode:** same names from `.opencode/commands`.
- **Codex:** reads `AGENTS.md`; ask `Follow .factory/agents/builder.md for issue 12`, or use `run-agent.sh`.

Headless commands used by the runner: `claude -p`, `codex exec --sandbox ...`, `opencode run`.

## Safety model

- **Agents think, scripts act.** Labels, claims, branches, PRs, risk tiers and merges go through `.factory/bin/*`, so policy is code, not prose.
- Merging is denied to agents directly (`gh pr merge` is blocked in `.claude/settings.json` and `opencode.json`); only `merge-pr.sh` merges.
- Review workflows run only for same-repo `factory/*` branches. Issue and PR text is treated as untrusted (prompt injection).
- Codex's default `exec` sandbox is read-only and blocks network access to gh; the CI action uses `danger-full-access` because the runner is already isolated. Locally, grant network access or run via a container.
- One build at a time per repo (`concurrency: factory-build`) avoids claim races. Add parallelism only with per-issue locking.
- Set `FACTORY_MAX_BUDGET_USD` (Claude) and keep `timeout-minutes` low to cap spend.

## Customize

Edit a prompt in `.factory/agents/`, then run `.factory/bin/sync-adapters.sh`. Change labels in `labels.tsv` and re-run `bootstrap-labels.sh`.
Items marked "verify" in config (`opencode.json` rule syntax, `.claude/settings.json` patterns, the `workflow_run` CI name) depend on your CLI versions.
