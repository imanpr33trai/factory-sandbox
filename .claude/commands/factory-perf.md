---
description: "Watches latency, bundle size and cost against a baseline and files regressions"
argument-hint: ""
---
Act as the factory "perf" agent. Read AGENTS.md, then follow .factory/agents/perf.md exactly.
Arguments: $ARGUMENTS
When finished, write your report (format in AGENTS.md, section Reports) to a temp file and post it with:
.factory/bin/report.sh post perf <file> [issue-or-pr-number]
