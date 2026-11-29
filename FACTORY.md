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

## Setup

```bash
gh auth login
.factory/bin/init.sh claude        # or codex / opencode: labels + repo variables + adapters
```
Then add repository secrets and edit the placeholders:

| Item | Why |
|---|---|
| Secret `FACTORY_TOKEN` | A PAT or GitHub App token. PRs and labels created with the default `GITHUB_TOKEN` do **not** trigger other workflows, so the chain would stop after the builder. |
| Secret `ANTHROPIC_API_KEY` (or `CLAUDE_CODE_OAUTH_TOKEN`) / `OPENAI_API_KEY` | Provider credentials for the chosen engine. |
| `AGENTS.md` "Project" section | Real install, lint, test, build, smoke commands. |
| `.factory/risk-tiers.tsv`, `.github/CODEOWNERS` | Your sensitive paths and human owners. |
| Branch protection | Require CI and (for high risk) code-owner review on the default branch. |
| Variable `FACTORY_ENABLED` | Set to `false` to pause every agent instantly. |
| Variable `FACTORY_AUTOMERGE_TIERS` | `low` at first. Widen to `low,medium` only after the data justifies it. |

## Using NVIDIA NIM (free) instead of Anthropic or OpenAI

Use the **OpenCode** engine: it talks to NVIDIA's OpenAI-compatible endpoint (`https://integrate.api.nvidia.com/v1`) through the `nvidia` provider already defined in `opencode.json`. The key is read from the `NVIDIA_API_KEY` environment variable and never stored in a file.

```bash
export NVIDIA_API_KEY=nvapi-...                     # key from build.nvidia.com
.factory/bin/nim-check.sh                           # key works? can the model call tools?
npm install -g opencode-ai && opencode models nvidia
.factory/bin/init.sh opencode nvidia/nvidia/llama-3.3-nemotron-super-49b-v1
gh secret set NVIDIA_API_KEY
gh secret set FACTORY_TOKEN
```
Model strings are `provider/model-id`, so NVIDIA ids that contain a slash look like `nvidia/nvidia/llama-3.3-nemotron-super-49b-v1`. Change the model any time with `gh variable set FACTORY_MODEL --body <string>`.

Expect more friction than with frontier models: the free tier is rate limited (community docs report about 40 requests per minute, so verify on build.nvidia.com), and tool-calling quality varies by model. Run `nim-check.sh <model-id>` before adopting any model, keep specs small, keep `FACTORY_AUTOMERGE_TIERS=low`, and treat `needs-human` as normal at first.

## Using it locally

```bash
# any engine, same prompts
FACTORY_AGENT=claude   .factory/bin/run-agent.sh builder 12
FACTORY_AGENT=codex    .factory/bin/run-agent.sh builder 12
FACTORY_AGENT=opencode .factory/bin/run-agent.sh builder 12
FACTORY_DRY_RUN=1 .factory/bin/run-agent.sh planner 3   # preview mutations
```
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
