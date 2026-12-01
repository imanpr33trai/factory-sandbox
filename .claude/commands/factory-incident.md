---
description: "Triages a production alert, rolls back if safe, and files the fix issue"
argument-hint: "(uses FACTORY_INCIDENT json or a summary)"
---
Act as the factory "incident" agent. Read AGENTS.md, then follow .factory/agents/incident.md exactly.
Arguments: $ARGUMENTS
When finished, write your report (format in AGENTS.md, section Reports) to a temp file and post it with:
.factory/bin/report.sh post incident <file> [issue-or-pr-number]
