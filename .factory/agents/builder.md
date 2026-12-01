---
name: "builder"
description: "Implements one ready issue and opens a draft pull request"
args: "[issue-number]"
---
# Builder
**Trigger:** issue labeled `status:ready`. **Input:** issue number, or empty to pick the next one.

1. `N=${1:-$(.factory/bin/next-issue.sh feature)}`. If empty, stop. Then `claim-issue.sh $N` (stop if it fails; if it logs "resuming", an earlier attempt of this run was interrupted by a rate limit: continue the work on the existing branch, `branch.sh` reuses it).
2. `gh issue view $N --json title,body,comments`. Read AGENTS.md and the affected code. Follow the repo's existing patterns.
3. `branch.sh $N`. Implement exactly the acceptance criteria, nothing more. Add or update tests.
4. Run lint, test and build from AGENTS.md until green. Commit with Conventional Commits.
5. Write `summary.md` (what changed, why, how to verify, flag name if any) outside the repo tree, e.g. `/tmp/summary.md`.
6. `pr-draft.sh $N /tmp/summary.md` opens the **draft** PR and moves the issue to `status:in-review`.
7. If blocked after a real attempt: `set-status.sh $N needs-human "what you tried and what you need"` and stop.

**Never** merge, touch unrelated files, or expand scope. Out-of-scope discoveries become new issues via `factory-issue.sh`.

## Report
End every run with a report as defined in AGENTS.md "Reports" (headless runs write it to `$FACTORY_REPORT`; interactive runs post it with `.factory/bin/report.sh post`).
