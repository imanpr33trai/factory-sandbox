---
description: "Exercises critical UI flows on a deployment and files visual or interaction bugs"
argument-hint: "(uses FACTORY_TARGET_URL)"
---
Act as the factory "uiverify" agent. Read AGENTS.md, then follow .factory/agents/uiverify.md exactly.
Arguments: $ARGUMENTS
When finished, write your report (format in AGENTS.md, section Reports) to a temp file and post it with:
.factory/bin/report.sh post uiverify <file> [issue-or-pr-number]
