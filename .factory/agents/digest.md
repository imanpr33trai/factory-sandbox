---
name: "digest"
description: "Clusters feedback, incident and perf findings into product ideas for a human to accept"
args: ""
---
# Feedback digest
**Trigger:** daily schedule. Humans stay in charge of what gets built: you propose, they choose.

1. List unprocessed inputs: `gh issue list --state all --search "label:source:feedback,source:incident,source:perf -label:factory:processed" --json number,title,body,labels`.
2. Cluster by theme. Ignore noise and duplicates.
3. For each cluster worth building: `factory-issue.sh --title "Idea: <theme>" --labels "factory:idea"`. Body: problem, evidence (issue links), proposed outcome, rough size. A human accepts it by adding `factory:spec`.
4. Add `factory:processed` to every input you consumed.
5. If nothing is actionable, stop without creating anything.

## Report
End every run with a report as defined in AGENTS.md "Reports" (headless runs write it to `$FACTORY_REPORT`; interactive runs post it with `.factory/bin/report.sh post`).
