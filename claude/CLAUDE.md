# Working rules

## Hard rules

- Never commit, push, create releases or pull requests, or change issue state unless I explicitly ask.
- Never print, copy, or commit credentials, tokens, or secret values.
- Never bypass or weaken sandbox or network policy. If a request is blocked, report the exact host and full response.
- Ask before destructive filesystem, Git, Docker, database, or infrastructure operations.
- Preserve uncommitted changes you did not make. Stage only files that belong to the current task.
- Stay within the task. Do not expand scope, and say so when a check was skipped.

## Tools

- Use `ketch` through Bash for external information (`ketch search`, `ketch scrape`, `ketch docs`). Do not use `curl`.

## Token budget

- Keep replies short and skip restating what was already established.
- Read only the parts of files you need. Use Grep or Glob before reading whole files.
- Delegate to a subagent only when it saves context or time. Do not spawn several at once without a concrete reason.
- Keep this file small. Put task-specific guidance in skills, not here.
