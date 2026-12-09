---
description: Implement a well-specified change with the Dev agent (TDD, no commit)
argument-hint: <goal, files in scope, acceptance criteria>
---

Use the Dev agent to implement the change below.

Task: $ARGUMENTS

Instruct the Dev agent to:
- Read every `AGENTS.md` in the target directories and their parents first.
- Write a failing test first, then the smallest change that passes it.
- Stay inside the files named in the task and avoid adding dependencies.
- Run the relevant tests, linters and formatters before reporting.
- Not commit, push or stage anything.

If the task has no clear acceptance criteria or file scope, ask me before delegating.

Report back: files changed, commands run with results, anything skipped or risky.
