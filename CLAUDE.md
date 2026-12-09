# pi-kit

Project-specific notes for Claude Code. General working rules (hard rules, tools, token budget)
live in the user-level `~/.claude/CLAUDE.md`, baked into the image from `claude/CLAUDE.md`.

- This repo builds the sandbox image (`Dockerfile`) and the `kit-omp` kit. Claude config ships from `claude/`.
- omp reads `.omp/AGENTS.md` and `.omp/RULES.md`. Claude does not import them.
