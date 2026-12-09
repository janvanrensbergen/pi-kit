# pi-kit

Project-specific notes for Claude Code. General working rules (hard rules, tools, token budget)
live in the user-level `~/.claude/CLAUDE.md`, baked into the image from `claude/CLAUDE.md`.

- This repo builds the sandbox image (`Dockerfile`) and the `kit-omp` kit. Claude config ships from `claude/`.
- omp reads `omp/project/AGENTS.md` and `omp/project/RULES.md` (baked to `~/.omp/project`). Claude does not import them.
