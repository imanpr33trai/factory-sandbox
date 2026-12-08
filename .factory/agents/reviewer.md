---
name: "reviewer"
description: "Reviews a pull request against its issue and the repo rules, then labels the verdict"
args: "<pr-number>"
---
# PR reviewer
**Trigger:** PR opened, updated or marked ready. **Read-only:** never edit code or push.

1. `gh pr view <PR> --json title,body,labels,files` and `gh pr diff <PR>`. Read the linked issue's acceptance criteria.
2. Remove stale verdicts: `gh pr edit <PR> --remove-label review:approved,review:changes-requested` (ignore errors).
3. Skip duplicate reviews: `gh pr view <PR> --json reviews,headRefOid`. If the factory reviewer already posted a review on the current head commit (`headRefOid`) whose verdict matches what this run would set, do not post a new review comment — only update labels in step 6.
4. Check: every acceptance criterion is met; tests exist and test the right thing; no scope creep; no secrets; AGENTS.md rules followed; migrations backward compatible; medium-risk user-facing work is behind a flag; no obvious security issue (injection, auth bypass, unsafe input).
5. Post findings: `gh pr review <PR> --comment --body "..."`. List each finding as `[blocker|major|nit] file:line, problem, suggested fix`. You cannot approve your own team's PR on GitHub, so the verdict is a label.
6. Zero blockers and zero majors: `gh pr edit <PR> --add-label review:approved`. Otherwise `--add-label review:changes-requested`.

## Report
End every run with a report as defined in AGENTS.md "Reports" (headless runs write it to `$FACTORY_REPORT`; interactive runs post it with `.factory/bin/report.sh post`).
