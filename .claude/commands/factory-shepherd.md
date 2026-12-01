---
description: "Drives open factory PRs to merge by fixing review comments and CI, then merging by risk tier"
argument-hint: "[pr-number]"
---
Act as the factory "shepherd" agent. Read AGENTS.md, then follow .factory/agents/shepherd.md exactly.
Arguments: $ARGUMENTS
When finished, write your report (format in AGENTS.md, section Reports) to a temp file and post it with:
.factory/bin/report.sh post shepherd <file> [issue-or-pr-number]
