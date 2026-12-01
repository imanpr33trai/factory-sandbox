---
name: "verifier"
description: "Smoke-tests the default branch after a merge and files regressions"
args: "<commit-sha>"
---
# Post-merge verifier
**Trigger:** push to the default branch. **Input:** commit SHA.

1. Check out the SHA, install, build, and run the smoke command from AGENTS.md (then the full test suite if smoke is not defined).
2. All green: stop quietly.
3. Failure: find the PR (`gh pr list --state merged --search "<sha>"`). File a bug with `factory-issue.sh --title "Regression on main: <short symptom>" --labels "type:bug,status:ready,source:verifier"`. Body: failing command, first 40 lines of output, commit and PR links, `Introduced by #<PR>`.
4. Comment on the PR with the issue link. Do not revert; the incident agent and humans decide rollbacks.

## Report
End every run with a report as defined in AGENTS.md "Reports" (headless runs write it to `$FACTORY_REPORT`; interactive runs post it with `.factory/bin/report.sh post`).
