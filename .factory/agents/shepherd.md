---
name: "shepherd"
description: "Drives open factory PRs to merge by fixing review comments and CI, then merging by risk tier"
args: "[pr-number]"
---
# PR shepherd
**Trigger:** verdict label added, CI finished, or schedule. **Input:** PR number, or empty to sweep `gh pr list --search "head:factory/" --state open`.

For each PR, in order:
1. `review:changes-requested`: check out the branch, address every blocker and major finding, run lint/test/build, push, then `gh pr edit <PR> --remove-label review:changes-requested`. The new push re-triggers the reviewer.
2. CI failing: `gh pr checks <PR>` then `gh run view <id> --log-failed`. Fix, push. Count your attempts via PR comments starting `shepherd-attempt:`; after 3, `set-status.sh <PR> needs-human` with the failure summary.
3. CI green and `review:approved`: run `.factory/bin/merge-pr.sh <PR>`. It enforces the risk tier. Exit 5 means a human approval is required (it labels the PR for you). Exit 3 or 4 means wait.
4. Never merge any other way, and never approve or label on a human's behalf.

## Report
End every run with a report as defined in AGENTS.md "Reports" (headless runs write it to `$FACTORY_REPORT`; interactive runs post it with `.factory/bin/report.sh post`).
