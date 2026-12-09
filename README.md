# omp-kit

Personal Oh My Pi (OMP) coding-agent toolkit: shared skills, themes, prompts,
extensions, and runtime preferences I use across sandboxes.

## Published artifacts

A GitHub Actions workflow (`.github/workflows/publish-omp.yml`) publishes to GHCR
on pushes to `main` that touch the OMP image, kits, or resources, and on `v*`
tags/releases:

- `ghcr.io/janvanrensbergen/omp-sandbox`: sandbox image built from `Dockerfile`
- `ghcr.io/janvanrensbergen/omp-kit:latest`: sbx kit from `kit-omp/spec.yaml`
- `ghcr.io/janvanrensbergen/kotlin-lsp-kit:latest`: Kotlin LSP mixin from `kit-kotlin-lsp/spec.yaml`
- `ghcr.io/janvanrensbergen/claude-code-kit:latest`: Claude Code subscription mixin from `kit-claude-code/spec.yaml`
- `ghcr.io/janvanrensbergen/openrouter-kit:latest`: OpenRouter provider mixin from `kit-openrouter/spec.yaml`
- `ghcr.io/janvanrensbergen/copilot-kit:latest`: GitHub Copilot provider mixin from `kit-copilot/spec.yaml`

Model providers are separate mixin kits. The base `omp-kit` carries only the
provider-neutral `github` credential (`GH_TOKEN`) and general egress. Each
provider mixin adds its own egress domains and proxy-managed API key
(`CLAUDE_CODE_OAUTH_TOKEN`, `OPENROUTER_API_KEY`, `COPILOT_GITHUB_TOKEN`). Select any
combination with repeated `--kit` flags:

```bash
sbx run omp --kit ghcr.io/janvanrensbergen/omp-kit:latest \
  --kit ghcr.io/janvanrensbergen/copilot-kit:latest \
  --kit ghcr.io/janvanrensbergen/openrouter-kit:latest \
  --kit ghcr.io/janvanrensbergen/claude-code-kit:latest
```

The workspace config (`kit-omp/files/workspace/.omp/config.yml`) defaults to
`github-copilot` models and uses `openrouter` for the Jev judge role, so those
two mixins match the shipped defaults; with other combinations, change the
default models. Add a provider to a running sandbox with
`sbx kit add <sandbox> <ref>` only if the sbx version supports credential
mixins there (unverified).

#### Zsh helper

A zsh function that creates (or reattaches to) a per-directory sandbox with the
Copilot, OpenRouter and Claude Code mixins by default. It writes a per-sandbox
`sbxenv.yaml` (example below) and starts it with `sbx env run`. Add more kits
with `--kit REF`, Kotlin LSP with `-k`, extra MCP registrations with
`--mcp NAME`, and a Claude subscription token for this sandbox with
`--claude-token FILE`. The file is created once, in
`${XDG_STATE_HOME:-~/.local/state}/omp-sbx/<name>/sbxenv.yaml`, outside the
mounted workspace (sbx wants it there). Later runs reuse it and ignore those
options; edit or delete the file to change the sandbox.

```zsh
.omp() {
    local image=ghcr.io/janvanrensbergen/omp-kit:latest
    local -a kotlin kit_opts mcp_opts token_opt help
    local -a kits=(
        ghcr.io/janvanrensbergen/copilot-kit:latest
        ghcr.io/janvanrensbergen/openrouter-kit:latest
        ghcr.io/janvanrensbergen/claude-code-kit:latest
    )
    local -a mcps=(idea-stream atlassian)
    local i

    zparseopts -D -F -K -- \
        k=kotlin -kotlin=kotlin \
        -kit+:=kit_opts \
        -mcp+:=mcp_opts \
        -claude-token:=token_opt \
        h=help -help=help || return 1

    if (( $#help )); then
        print -r -- "usage: .omp [-k|--kotlin] [--kit REF]... [--mcp NAME]... [--claude-token FILE] [name]"
        print -r -- "default kits: copilot, openrouter, claude-code"
        return 0
    fi

    local name="${1:-${PWD:t}-omp${kotlin:+-kt}}"
    local envfile="${XDG_STATE_HOME:-$HOME/.local/state}/omp-sbx/$name/sbxenv.yaml"

    if [[ -f $envfile ]]; then
        # The environment file is the source of truth once it exists.
        (( $#kit_opts + $#mcp_opts + $#kotlin + $#token_opt )) &&
            print -u2 -- ".omp: $envfile exists; ignoring --kit/--mcp/--kotlin/--claude-token (edit or delete it to change them)"
    else
        # zparseopts stores option/value pairs; keep the values (strip "=" from --opt=value).
        for (( i = 2; i <= $#kit_opts; i += 2 )); do kits+=("${kit_opts[i]#=}"); done
        for (( i = 2; i <= $#mcp_opts; i += 2 )); do mcps+=("${mcp_opts[i]#=}"); done
        (( $#kotlin )) && kits+=(ghcr.io/janvanrensbergen/kotlin-lsp-kit:latest)

        # Drop duplicates (e.g. --kit copilot-kit given explicitly), keep order.
        kits=("${(@u)kits}")
        mcps=("${(@u)mcps}")

        mkdir -p "${envfile:h}" || return 1
        {
            print -r -- 'schemaVersion: "1"'
            print -r -- "name: $name"
            print -r -- 'agent: omp'
            # YAML single-quoted scalar: only ' needs escaping (doubled).
            local q="'" ws="$PWD"
            print -r -- "workspace: '${ws//$q/$q$q}'"
            print -r -- 'kits:'
            print -r -- "  - $image"
            for i in "${kits[@]}"; do print -r -- "  - $i"; done

            if (( $#kotlin )); then
                # Shared download cache for the Kotlin LSP kit (fetched once, reused by every sandbox).
                local cache="${XDG_CACHE_HOME:-$HOME/.cache}/omp-sbx/kotlin-lsp"
                mkdir -p "$cache" || return 1
                print -r -- 'additionalWorkspaces:'
                print -r -- "  - path: '${cache//$q/$q$q}'"
                print -r -- '    target: /home/agent/.cache/kotlin-lsp'
            fi

            if (( $#token_opt )); then
                # Per-sandbox Claude subscription token; sbx removes it with the sandbox
                # and provisions it again on the next create.
                print -r -- 'secrets:'
                print -r -- '  anthropic:'
                local token_file="${token_opt[2]#=}"
                token_file="${token_file:A}"
                # Block scalar: no YAML escaping; (q) makes the path safe for sh -c.
                print -r -- '    command: |'
                print -r -- "      tr -d '[:space:]' < ${(q)token_file}"
            fi

            # Approve credential injection per service (only mechanisms/domains we use).
            print -r -- 'bindings:'
            print -r -- '  github:'
            print -r -- '    apiKey:'
            print -r -- '      domains: [api.github.com, github.com, objects.githubusercontent.com, raw.githubusercontent.com]'
            print -r -- '  context7:'
            print -r -- '    apiKey:'
            print -r -- '      domains: [context7.com]'
            if (( ${kits[(I)*copilot-kit*]} )); then
                print -r -- '  copilot:'
                print -r -- '    apiKey:'
                print -r -- '      domains: [api.githubcopilot.com, api.individual.githubcopilot.com, api.business.githubcopilot.com, api.enterprise.githubcopilot.com, copilot.github.com]'
            fi
            if (( ${kits[(I)*openrouter-kit*]} )); then
                print -r -- '  openrouter:'
                print -r -- '    apiKey:'
                print -r -- '      domains: [openrouter.ai]'
            fi
            if (( ${kits[(I)*claude-code-kit*]} )); then
                print -r -- '  anthropic:'
                print -r -- '    apiKey:'
                print -r -- '      domains: [api.anthropic.com]'
            fi

            # `sbx env run` has no --static-mcp: attach the registered servers after
            # create instead (the sandbox then runs in dynamic MCP mode).
            if (( $#mcps )); then
                print -r -- 'lifecycle:'
                print -r -- '  postCreate:'
                print -r -- '    - name: Connect host MCP registrations'
                print -r -- '      command: |'
                print -r -- '        set -eu'
                print -r -- "        for server in ${mcps[*]}; do"
                print -r -- '          sbx mcp load "$server" --sandbox "$SBX_SANDBOX_NAME"'
                print -r -- '        done'
                print -r -- '      timeout: 3m'
            fi
        } > "$envfile" || return 1
    fi

    sbx env run "$envfile"
}
```

For a default sandbox in `~/Projects/myproj` the file looks like this (the
`secrets:` block only appears with `--claude-token`):

```yaml
schemaVersion: "1"
name: myproj-omp
agent: omp
workspace: '/Users/me/Projects/myproj'
kits:
  - ghcr.io/janvanrensbergen/omp-kit:latest
  - ghcr.io/janvanrensbergen/copilot-kit:latest
  - ghcr.io/janvanrensbergen/openrouter-kit:latest
  - ghcr.io/janvanrensbergen/claude-code-kit:latest
secrets:
  anthropic:
    command: |
      tr -d '[:space:]' < /Users/me/.config/sbx/anthropic-work.token
bindings:
  github:
    apiKey:
      domains: [api.github.com, github.com, objects.githubusercontent.com, raw.githubusercontent.com]
  context7:
    apiKey:
      domains: [context7.com]
  copilot:
    apiKey:
      domains: [api.githubcopilot.com, api.individual.githubcopilot.com, api.business.githubcopilot.com, api.enterprise.githubcopilot.com, copilot.github.com]
  openrouter:
    apiKey:
      domains: [openrouter.ai]
  anthropic:
    apiKey:
      domains: [api.anthropic.com]
lifecycle:
  postCreate:
    - name: Connect host MCP registrations
      command: |
        set -eu
        for server in idea-stream atlassian; do
          sbx mcp load "$server" --sandbox "$SBX_SANDBOX_NAME"
        done
      timeout: 3m
```

`bindings` approve which stored credential sbx may inject, and on which
domains (the kit's own `inject` list is the ceiling). Without one, sbx refuses
to inject that credential. Unverified on a real sbx: the `agent: omp` handle for
this v2 kit, whether `sbx env run` needs bindings for the non-Claude services
too, and the `secrets:` entry for a v2 kit credential. MCP servers must be
registered on the host first (`sbx mcp add`).

The OMP image installs the standalone `omp` binary pinned to 19.0.0, runs
`rtk init -g --agent pi` for RTK's currently released Pi-compatible setup, and
ships `extensions/rtk.js` into OMP's extension directory so OMP bash calls are
rewritten through `rtk rewrite`. It starts directly with `[herdr]`, Herdr opens
new panes with `/bin/bash` by default, and the image ships a repo-owned `.bashrc`
with a colored prompt, git branch segment, history tuning, and shell aliases.
OMP's native resource locations. OMP 19.x has native task subagents, plan mode,
MCP, web search/fetch, and memory backends, so `omp/config.yml` intentionally
uses OMP-native `task.*`, `modelRoles`, `memory.backend`, and `autolearn`
settings. OMP's built-in
configuration and extension APIs are evolving, so compatibility gaps are
possible.

#### ohmyjev (Jev guardrails)

The image installs the `ohmyjev` OMP plugin (version pinned by `OHMYJEV_VERSION`
in the `Dockerfile`): Jev-judged bash and exfil gates, injection screening, stuck
and done checks, output trimming, skill picking, per-turn routing, and the
`find_code`/`ask_jev` tools. It finds its key in `TYPESAFE_API_KEY`, then
`OPENROUTER_API_KEY` (the kit injects the latter), and fails open when Jev is
slow, unsure, or unreachable. Background: `docs/jev-research.md`.

The image sets `writeGate false`. ohmyjev 0.12.0's write gate refuses every
`xd://` target as "outside the repo and allowPaths" (`allowPaths` cannot
whitelist a URL scheme), which blocks all tool devices (`xd://lsp`,
`xd://ast_edit`, MCP tools, and so on). Re-enable it once upstream exempts
`xd://`.

#### Kotlin LSP mixin

Kotlin LSP (JetBrains `kotlin-server`, which bundles its own JDK) is not baked
into the OMP image. Add it per sandbox with the `kotlin-lsp` mixin kit
(`kit-kotlin-lsp/spec.yaml`, published to
`ghcr.io/janvanrensbergen/kotlin-lsp-kit:latest`):

```bash
sbx run omp --kit ghcr.io/janvanrensbergen/omp-kit:latest \
  --kit ghcr.io/janvanrensbergen/kotlin-lsp-kit:latest
# or attach to an existing sandbox (recreates it, keeps packages and history):
sbx kit add <sandbox> ghcr.io/janvanrensbergen/kotlin-lsp-kit:latest
```

At sandbox creation it downloads the ~370 MB Marketplace package for the
sandbox architecture from `marketplace.visualstudio.com`, verifies its pinned
sha256, installs it under `~/.local/share/kotlin-lsp/<version>`, links
`~/.local/bin/kotlin-lsp`, and writes `~/.omp/agent/lsp.json`. To upgrade, bump
`VERSION` and both `SHA256` values in `kit-kotlin-lsp/spec.yaml`.

The zsh helper's `-k` flag also mounts the host directory
`~/.cache/omp-sbx/kotlin-lsp` at `/home/agent/.cache/kotlin-lsp` (an
`additionalWorkspaces` entry in `sbxenv.yaml`). The installer stores the
verified package there and reuses it, so only the first `-k` sandbox
downloads; the sha256 is checked on every use and a bad cache file is
discarded. Delete the host directory to clear it. The mount is read-write, so
the agent can write to that one directory. Existing `sbxenv.yaml` files are not
regenerated: add the entry by hand, or delete the file and recreate the
sandbox. Mounts apply only at creation, so `sbx kit add` on a running sandbox
still downloads. Kit-declared host mounts are not an option because they need
v3 kits, which cannot combine with the v2 kits used here.

#### Claude Code next to OMP

The image also ships the `claude` CLI (pinned by `CLAUDE_CODE_VERSION`) and
herdr's Claude integration, so run `claude` in any herdr pane. It shares the
OMP setup instead of keeping a second copy:

- **Instructions:** `claude/CLAUDE.md` installs to `~/.claude/CLAUDE.md`, so its
  hard rules, tool preferences and token budget apply in every project. omp's
  `.omp/AGENTS.md` is not imported. Add project-specific notes in the repo's own
  `CLAUDE.md`. `rtk init -g --auto-patch` appends `@RTK.md` to the user file.
- **Skills:** `~/.claude/skills` is a symlink to `~/.omp/agent/skills`.
- **MCP:** the `docker-gateway` server is baked into `claude/claude.json`; keep it in step with `.omp/mcp.json`. `bash/claude-sync` only pre-accepts folder trust in
  `~/.claude.json`; the `claude` shell function in `bash/bashrc`
  runs it before every launch.
- **Commands:** `claude/commands/*.md` install to `~/.claude/commands/`, so `/investigate` (Architect, read-only) and `/implement` (Dev, TDD) and `/review` (Reviewer, read-only) work in every project. Add a file there and rebuild the image to ship another.
- **Plugins:** `rtk init -g --auto-patch` installs the rtk bash hook for
  Claude, `egm` is installed from the same pinned checkout OMP uses, and `ketch`
  is a plain CLI on `PATH`. `ohmyjev` and `pi-blackhole-omp` stay OMP-only.

**Billing.** Only use a subscription token. Claude Code ranks
`ANTHROPIC_API_KEY` above subscription login, so never store an `anthropic`
API key (global or scoped) and never set that variable. Per sandbox, run
`claude setup-token` as that account, save the token to a file, and start the
sandbox with the helper:

```bash
.omp --claude-token ~/.config/sbx/anthropic-work.token
```

The helper's `sbxenv.yaml` (above) provisions the token as a sandbox-scoped
secret and carries the `anthropic` binding that approves its injection.

Do not run `/login` inside the sandbox (it recreates a global secret that
overrides every sandbox), and check `/status` shows a subscription login, not
an API key. `sbx rm` deletes sandbox-scoped secrets, so re-set it on recreate.
Never point OMP at a Claude subscription: Anthropic only allows subscription
login in the unmodified Claude Code binary. See
`docs/research/claude-code-alongside-omp.md`.

#### Linking subfolder workspaces to the sandbox-root `.omp`

The kit installs `.omp` only in the sandbox's top folder. Herdr workspaces
for sibling project subfolders (`cd` into `Harmonix/`, `efti/`, ...) run
`omp` there without their own `.omp`. OMP only inherits project config
(`SYSTEM.md`, `RULES.md`, `AGENTS.md`, `skills/`, `mcp.json`, `config.yml`,
commands, hooks, tools, extensions, ...) from the *nearest ancestor* `.omp`
directory when no `.omp` exists at the current directory at all. The moment
any `.omp` exists at `cwd`, OMP stops walking further up: it does not merge
a locally-partial `.omp` with the parent's, it just uses what's present
locally. So symlinking only a subset of entries (say, just `mcp.json`)
would silently drop the parent's `skills/`, `AGENTS.md`, etc. instead of
inheriting them.

`bash/omp-link-parent` (installed as `omp-link-parent` on `PATH`) avoids that
by mirroring every top-level entry of `../.omp` into `./.omp` as a symlink.
Run it once per subfolder:

```bash
cd Harmonix
omp-link-parent           # fails if ./.omp already exists
omp-link-parent --force   # replaces colliding entries, backing up real files/dirs as <name>.bak-<timestamp>
```

`herdr/config.toml` binds `prefix+alt+o` to a popup running the plain command,
and `prefix+alt+shift+o` to the `--force` variant, both in the focused pane's
directory. Custom Herdr command keybindings are static, so `--force` needs its
own binding rather than a runtime argument.

## What's inside

| Path | Purpose |
|------|---------|
| `skills/`  | Skill packages (Agent Skills format, one dir each) |
| `Dockerfile` | Builds the Oh My Pi sandbox image (published to `ghcr.io/janvanrensbergen/omp-sandbox`) |
| `kit-omp/spec.yaml` | Canonical OMP sbx kit spec (schemaVersion 2; zipped & published to `ghcr.io/janvanrensbergen/omp-kit`) |
| `kit-claude-code/spec.yaml`, `kit-openrouter/spec.yaml`, `kit-copilot/spec.yaml` | Model-provider mixin kits (egress + proxy-managed API key; published to `ghcr.io/janvanrensbergen/{claude-code,openrouter,copilot}-kit`) |
| `kit-kotlin-lsp/spec.yaml` | Kotlin LSP mixin kit for the OMP sandbox (published to `ghcr.io/janvanrensbergen/kotlin-lsp-kit`) |
| `omp/config.yml` | Oh My Pi runtime resource-path configuration |
| `docs/` | Reference notes (e.g. GitHub Copilot model pricing) |
| `prompts/` `themes/` `extensions/` | Optional resource categories; `extensions/rtk.js` supplies the OMP RTK bash rewrite hook |
| `bash/claude-sync` | Pre-accepts Claude Code folder trust for the current directory; run by the `claude` shell function |
| `bash/omp-link-parent` | Mirrors a subfolder workspace's `.omp` entries from the sandbox-root `.omp` (see above); bound to `prefix+alt+o` / `prefix+alt+shift+o` (`--force`) in `herdr/config.toml` |

The RTK bash rewrite hook ships as a local OMP extension (`extensions/rtk.js`)
because RTK v0.48.0 does not yet install `--agent omp` directly.
