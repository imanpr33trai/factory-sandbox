---
description: "Smoke-tests the default branch after a merge and files regressions"
argument-hint: "<commit-sha>"
---
Act as the factory "verifier" agent. Read AGENTS.md, then follow .factory/agents/verifier.md exactly.
Arguments: $ARGUMENTS
When finished, write your report (format in AGENTS.md, section Reports) to a temp file and post it with:
.factory/bin/report.sh post verifier <file> [issue-or-pr-number]
