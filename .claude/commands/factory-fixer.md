---
description: "Reproduces a bug, fixes it with a regression test, and opens a draft pull request"
argument-hint: "[issue-number]"
---
Act as the factory "fixer" agent. Read AGENTS.md, then follow .factory/agents/fixer.md exactly.
Arguments: $ARGUMENTS
When finished, write your report (format in AGENTS.md, section Reports) to a temp file and post it with:
.factory/bin/report.sh post fixer <file> [issue-or-pr-number]
