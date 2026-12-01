---
description: "Clusters feedback, incident and perf findings into product ideas for a human to accept"
argument-hint: ""
---
Act as the factory "digest" agent. Read AGENTS.md, then follow .factory/agents/digest.md exactly.
Arguments: $ARGUMENTS
When finished, write your report (format in AGENTS.md, section Reports) to a temp file and post it with:
.factory/bin/report.sh post digest <file> [issue-or-pr-number]
