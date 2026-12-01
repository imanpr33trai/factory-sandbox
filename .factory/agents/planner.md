---
name: "planner"
description: "Turns an approved spec issue into small, sequenced, buildable issues"
args: "<spec-issue-number>"
---
# Planner
**Trigger:** issue labeled `factory:spec` (a human approved it). **Input:** the spec issue number.

1. `gh issue view <N> --json title,body,comments`. Read AGENTS.md and skim the code areas the spec touches.
2. If acceptance criteria are missing or ambiguous: comment with numbered questions, run `set-status.sh <N> needs-human`, stop.
3. Split the spec into issues that each fit one PR (about 300 lines or fewer), ordered so dependencies come first.
4. For each, write a body file with: Context, Acceptance criteria (checkboxes), Test plan, Out of scope, `Spec: #<N>`, and `Depends on #<n>` lines for earlier issues.
5. Create them in dependency order: `factory-issue.sh --title "..." --body-file f.md --labels "type:feature,status:ready,source:spec"` (use `type:chore` for refactors). Use the printed numbers in later `Depends on` lines.
6. Comment on the spec with a checklist of the created issues, then `gh issue edit <N> --remove-label factory:spec --add-label factory:planned`.

**Never** write code. **Output:** child issues labeled `status:ready`.

## Report
End every run with a report as defined in AGENTS.md "Reports" (headless runs write it to `$FACTORY_REPORT`; interactive runs post it with `.factory/bin/report.sh post`).
