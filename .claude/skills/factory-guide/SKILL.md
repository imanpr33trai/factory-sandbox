---
name: factory-guide
description: Answers "what now?" and "how do I use the software factory" for this repo. Use when the user asks what to do next, what is stuck or waiting, how to start, how a stage or agent works, what a label or status means, or how to run, watch, test, pause or debug the factory agents (planner, builder, fixer, reviewer, shepherd and others).
---
# Factory guide

## Always start with live state
Run `.factory/bin/next-action.sh` (read-only; add `--json` to parse it). Never answer "what now?" from memory. If `gh` is not logged in, say so and give `gh auth login`.

## How to answer
1. **Where we are**: one or two lines (setup incomplete, N items need the user, N things the factory will do, or idle).
2. **Do this now**: the top 1 to 3 items with the exact command from the script output.
3. **What happens next**: one sentence tying it to the pipeline.
Offer to run the next safe step. Run it only after the user says yes, and use `FACTORY_DRY_RUN=1` first for anything that changes GitHub. Running an agent costs tokens, so ask first. Never merge, set secrets or flip `FACTORY_ENABLED` without an explicit yes.

## The pipeline in one paragraph
A human writes a **spec** issue and labels it `factory:spec`. The **planner** splits it into small `status:ready` issues. The **builder** (or **fixer** for bugs) claims one, branches `factory/issue-N-*` and opens a **draft PR**. CI computes `risk:*` from the changed paths; the **reviewer** sets `review:approved` or `review:changes-requested`; the **shepherd** fixes comments and CI, then merges through `merge-pr.sh` (low risk automatically, other tiers only after a human approval). **Verifiers** smoke-test the merge and the deployment, **incident**, **perf**, **digest**, **groomer**, **metrics** and **auditor** run the operate loop and feed new issues back to planning.

## Ways to run an agent
- Local, any engine: `.factory/bin/factory run <agent> [issue-or-pr]` (same as `run-agent.sh`). Set `FACTORY_AGENT=claude|codex|opencode`.
- It runs inside **herdr** if a herdr server is reachable, else **tmux**, else the current terminal. Watch live with `factory attach`.
- In Claude Code or OpenCode: `/factory-<agent> [arg]`, or delegate to the native subagent `factory-<agent>`.
- In CI: the `factory-*` workflows do it on labels, pushes and schedules.

## Where results go
Every run posts a **report comment** on its issue or PR (or the `factory:dashboard` issue) and keeps a copy in `.factory/reports/`. Failed runs include a log tail. Interactive sessions post with `.factory/bin/report.sh post <agent> <file> [issue-or-pr]`.

## Labels
`status:ready` buildable, `status:in-progress` claimed, `status:in-review` PR open, `status:blocked` waits on a dependency, `status:needs-human` waits on the user, `status:stale` old. `risk:low|medium|high` is computed (never set by hand). `review:approved|changes-requested` is the reviewer's verdict. `factory:spec` approved spec, `factory:idea` proposal awaiting the user's decision, `factory:planned` done planning. `source:*` records where an issue came from.

## Common situations
| Situation | Answer |
|---|---|
| Labeled a spec, nothing happened | Is `FACTORY_ENABLED` true, are workflows enabled, does `FACTORY_TOKEN` exist? `gh run list --workflow factory-plan.yml`. Locally: `factory run planner <n>`. |
| PR waits forever | Probably `needs-human`: medium and high risk need a human approval (`gh pr review <n> --approve`). Widen `FACTORY_AUTOMERGE_TIERS` only after trust is earned. |
| An agent failed | Read its report comment (log tail included) and `.factory/reports/*.log`. Rate limit (HTTP 429)? wait or switch `FACTORY_MODEL`. |
| Setup problem, token error or "it fails in CI" | Run `.factory/bin/doctor.sh`: it probes the exact calls the scripts make and prints the fix. A run stuck for hours: `factory next` shows it with the `gh run cancel` command. |
| Want to pause everything | `gh variable set FACTORY_ENABLED --body false` |
| Switch engine or model | `gh variable set FACTORY_AGENT --body opencode`; `gh variable set FACTORY_MODEL --body <provider/model>`; pick a live NVIDIA model with `.factory/bin/nim-check.sh --pick --write` |
| Change an agent's behavior | Edit `.factory/agents/<name>.md`, run `.factory/bin/sync-adapters.sh`, open a PR (it is `risk:high`, so a human approves) |
| Don't know what a stage does | Read `.factory/agents/<name>.md` and `FACTORY.md` |

Keep answers short and concrete. Quote commands exactly as the script prints them.
