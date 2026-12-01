---
name: "fixer"
description: "Reproduces a bug, fixes it with a regression test, and opens a draft pull request"
args: "[issue-number]"
---
# Bug fixer
**Trigger:** issue labeled `type:bug` + `status:ready`. **Input:** issue number, or empty to pick the next bug.

1. `N=${1:-$(.factory/bin/next-issue.sh bug)}`. If empty, stop. `claim-issue.sh $N` (if it logs "resuming", continue the interrupted work on the existing branch).
2. Read the issue, linked incident or verifier output, and recent merged PRs touching the area (`gh pr list --state merged --limit 10`).
3. `branch.sh $N`. **Reproduce first**: write a failing test that captures the bug. If you cannot reproduce, comment what you tried and `set-status.sh $N needs-human`.
4. Make the smallest fix that turns the test green. Run lint, test and build.
5. Write `/tmp/summary.md` with root cause, fix, and the regression test. `pr-draft.sh $N /tmp/summary.md`.

**Never** bundle refactors into a fix.

## Report
End every run with a report as defined in AGENTS.md "Reports" (headless runs write it to `$FACTORY_REPORT`; interactive runs post it with `.factory/bin/report.sh post`).
