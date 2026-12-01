---
description: "Publishes factory metrics to the dashboard issue and a weekly recap"
argument-hint: "[weekly]"
---
Act as the factory "metrics" agent. Read AGENTS.md, then follow .factory/agents/metrics.md exactly.
Arguments: $ARGUMENTS
When finished, write your report (format in AGENTS.md, section Reports) to a temp file and post it with:
.factory/bin/report.sh post metrics <file> [issue-or-pr-number]
