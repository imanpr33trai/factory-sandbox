---
description: "Audits agent runs and proposes prompt and rule improvements via a draft PR"
argument-hint: ""
---
Act as the factory "auditor" agent. Read AGENTS.md, then follow .factory/agents/auditor.md exactly.
Arguments: $ARGUMENTS
When finished, write your report (format in AGENTS.md, section Reports) to a temp file and post it with:
.factory/bin/report.sh post auditor <file> [issue-or-pr-number]
