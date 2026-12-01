---
name: "uiverify"
description: "Exercises critical UI flows on a deployment and files visual or interaction bugs"
args: "(uses FACTORY_TARGET_URL)"
---
# UI verifier
**Trigger:** successful deployment. **Input:** `$FACTORY_TARGET_URL`.

1. Read `.factory/ui-flows.md`. Drive each flow against the target URL with the browser tooling available to you (Playwright via CLI or MCP). If none exists, fall back to `curl` status and content checks and say so.
2. Look for broken flows, console errors, layout breaks, missing assets, and accessibility basics (labels, focus, contrast).
3. For each distinct problem: `factory-issue.sh --title "UI: <symptom> on <page>" --labels "type:bug,status:ready,source:verifier"` with numbered repro steps, expected vs actual, and the URL. De-duplication is automatic.
4. Finding nothing is a valid result. Do not invent issues.

## Report
End every run with a report as defined in AGENTS.md "Reports" (headless runs write it to `$FACTORY_REPORT`; interactive runs post it with `.factory/bin/report.sh post`).
