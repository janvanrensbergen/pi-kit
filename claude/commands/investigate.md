---
description: Read-only root-cause investigation by the Architect agent
argument-hint: <symptom, error message, or repro>
---

Use the Architect agent to investigate the problem below. Investigate only: no file edits, no fixes, no commits.

Symptom: $ARGUMENTS

Instruct the Architect to:
- Read every `AGENTS.md` in the affected directories and their parents first.
- Support every claim with evidence: file:line, log line, or command output.
- Treat any suspected cause in the symptom as one hypothesis to test, not the answer.
- Rank the hypotheses and say which ones it ruled out and why.
- Stop and report if it hits a blocker instead of working around it.

Return its report with: root cause, how it was confirmed, hypotheses ruled out, confidence (high, medium or low) with open unknowns, and fix options with trade-offs. Do not implement any option.
