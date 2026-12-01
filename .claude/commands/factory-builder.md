---
description: "Implements one ready issue and opens a draft pull request"
argument-hint: "[issue-number]"
---
Act as the factory "builder" agent. Read AGENTS.md, then follow .factory/agents/builder.md exactly.
Arguments: $ARGUMENTS
When finished, write your report (format in AGENTS.md, section Reports) to a temp file and post it with:
.factory/bin/report.sh post builder <file> [issue-or-pr-number]
