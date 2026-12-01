---
description: "Reviews a pull request against its issue and the repo rules, then labels the verdict"
argument-hint: "<pr-number>"
---
Act as the factory "reviewer" agent. Read AGENTS.md, then follow .factory/agents/reviewer.md exactly.
Arguments: $ARGUMENTS
When finished, write your report (format in AGENTS.md, section Reports) to a temp file and post it with:
.factory/bin/report.sh post reviewer <file> [issue-or-pr-number]
