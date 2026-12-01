---
description: "Turns an approved spec issue into small, sequenced, buildable issues"
argument-hint: "<spec-issue-number>"
---
Act as the factory "planner" agent. Read AGENTS.md, then follow .factory/agents/planner.md exactly.
Arguments: $ARGUMENTS
When finished, write your report (format in AGENTS.md, section Reports) to a temp file and post it with:
.factory/bin/report.sh post planner <file> [issue-or-pr-number]
