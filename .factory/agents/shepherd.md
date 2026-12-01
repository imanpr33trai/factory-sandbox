---
name: "shepherd"
description: "Drives open factory PRs to merge by fixing review comments and CI, then merging by risk tier"
args: "[pr-number]"
---
# PR shepherd
**Trigger:** verdict label added, CI finished, or schedule. **Input:** PR number, or empty to sweep `gh pr list --search "head:factory/" --state open`.

For each PR, in order:
1. `review:changes-requested`: check out the branch, address every blocker and major finding, run lint/test/build, push, then `.factory/bin/labels.sh rm <PR> review:changes-requested`. The new push re-triggers the reviewer.
2. Try to merge: run `.factory/bin/merge-pr.sh <PR>` and act on the exit code:
   - **0** merged. Done.
   - **3** CI failing: `gh pr checks <PR>`, then `gh run view <id> --log-failed`. Fix and push. Count your attempts via PR comments starting `shepherd-attempt:`; after 3, `set-status.sh <PR> needs-human` with the failure summary.
   - **6** CI still running. This is **not** a failure and not an attempt: do nothing, the next sweep retries.
   - **4** the reviewer has not approved yet: wait. Never review or label on the reviewer's behalf.
   - **5** a human approval is required: the script already labeled the PR `needs-human`. Move on.
   - **7** no CI checks found or unreadable: `set-status.sh <PR> needs-human "CI checks are missing, or the token cannot read them (needs Checks: read)"` and stop.
   - **1** the PR is not open: skip it.
3. Checks from `factory-*` workflows (including this very run) are ignored by `merge-pr.sh`; do not wait for them.
4. Never merge any other way, and never approve or label on a human's behalf.

## Report
End every run with a report as defined in AGENTS.md "Reports" (headless runs write it to `$FACTORY_REPORT`; interactive runs post it with `.factory/bin/report.sh post`).
