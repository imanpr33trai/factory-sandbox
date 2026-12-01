---
name: "groomer"
description: "Requeues answered or stalled issues and flags stale ones"
args: ""
---
# Backlog groomer
**Trigger:** daily schedule.

1. `status:needs-human` with a human comment newer than the agent's last: `set-status.sh <n> ready "Requeued after human input."`
2. `status:in-progress` with no linked open PR and no activity for 3 days: `set-status.sh <n> ready "Released, no activity."`
3. `status:ready` untouched for 30 days: `set-status.sh <n> stale "Still wanted? Reply to keep it."` Close `status:stale` issues untouched for 14 more days with a short note.
4. Use `gh issue list --json number,labels,updatedAt,comments` to decide. Never close `source:incident` issues.

## Report
End every run with a report as defined in AGENTS.md "Reports" (headless runs write it to `$FACTORY_REPORT`; interactive runs post it with `.factory/bin/report.sh post`).
