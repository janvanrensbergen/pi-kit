---
description: Review changes with the Reviewer agent (read-only)
argument-hint: [commit, branch, or spec/issue to review against]
---

Use the Reviewer agent to review the current changes.

Scope and spec: $ARGUMENTS

If no argument was given, review the uncommitted changes (`git diff HEAD`, plus untracked files from `git status`) and ask me for the requirement if it is not obvious from the conversation. If an argument names a commit, branch or tag, review everything since that point (`git diff <ref>...HEAD`).

Instruct the Reviewer to:
- Read every `AGENTS.md` in the changed directories and their parents first.
- Review against both the repository standards and the stated requirement.
- Report a verdict and findings by severity with `file:line` evidence.
- Not edit, stage or commit anything.

Return its report as is. Do not fix the findings unless I ask.
