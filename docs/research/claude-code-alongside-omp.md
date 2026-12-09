# Running Claude Code next to OMP in the sbx kit

Researched 2026-12-09 against the Claude Code docs, Docker Sandboxes (`sbx`) docs,
`docker/sbx-kits-contrib`, and OMP's docs. Not legal advice.

## Summary

- Your recollection is right. A Claude subscription (Pro/Max/Team/Enterprise)
  authenticates through OAuth, and Anthropic only permits that for its own
  binary. OMP's `anthropic` provider uses an API key (billed per token) or its
  own OAuth login, and routing OMP through subscription credentials is the
  thing the policy forbids. So: `claude` for the subscription, OMP for
  everything else.
- Installing `claude` next to `omp` is cheap: one install line in the
  `Dockerfile`, one `herdr integration install claude`, and a mixin kit that
  declares the OAuth credential.
- The existing `kit-anthropic` mixin cannot stay as it is. It injects
  `ANTHROPIC_API_KEY=proxy-managed` into the container environment, and Claude
  Code ranks that variable above subscription login. Every `claude` session in
  the sandbox would try to act as an API-key session.
- The real design decision is what OMP uses once Copilot is gone. See
  [Decision for you](#decision-for-you).

## 1. Policy: what a subscription may be used for

Source: Claude Code *Legal and compliance*, "Authentication and credential use"
(<https://code.claude.com/docs/en/legal-and-compliance>; mirrored at
<https://docs.anthropic.com/en/docs/claude-code/legal-and-compliance>).

- OAuth is "intended exclusively for purchasers of Claude Free, Pro, Max, Ultra,
  Team, and Enterprise subscription plans and is designed to support ordinary
  use of Claude Code and other native Anthropic applications."
- Developers building products "should use API key authentication through
  Claude Console or a supported cloud provider." Anthropic "does not permit
  third-party developers to offer Claude.ai login into their own applications,
  or to route requests through Free, Pro, Max, or Ultra plan credentials on
  behalf of their users", and developers "may not collect, store, or
  intermediate Claude.ai credentials or session tokens."
- Allowed: provisioning your own API keys and cloud-provider credentials for
  your own users, billed to the key owner; and "an end user signing in to the
  unmodified Claude Code binary with their own Claude subscription", including
  on a platform that hosts it.
- Anthropic "reserves the right to take measures to enforce these restrictions
  ... without prior notice".

Consequences for this kit:

- OMP documents `/login anthropic` (OAuth) and `ANTHROPIC_OAUTH_TOKEN`
  (<https://omp.sh/docs/providers>; `docs/environment-variables.md` in
  <https://github.com/can1357/oh-my-pi>). Do not use either with a work
  subscription. That is a third-party app routing through subscription
  credentials.
- The legal page lists "Free, Pro, Max, or Ultra" in the routing prohibition and
  does not name Team/Enterprise there, but Team/Enterprise are covered by the
  "ordinary use of Claude Code and native Anthropic applications" sentence. Treat
  OMP-on-Team-OAuth as not permitted unless your Anthropic admin or account rep
  says otherwise in writing.
- Having OMP spawn or drive the signed-in `claude` binary is "not named either
  way" in the policy (secondary read:
  <https://shuriken.sh/guides/claude-subscription-in-other-tools>). Do not
  build on it without asking Anthropic.

## 2. Claude Code authentication facts

Source: <https://code.claude.com/docs/en/authentication>,
<https://code.claude.com/docs/en/env-vars>.

Credential precedence (first match wins):

1. Bedrock / Vertex / Foundry env flags
2. `ANTHROPIC_AUTH_TOKEN` (`Authorization: Bearer`)
3. `ANTHROPIC_API_KEY` (`X-Api-Key`). In non-interactive `-p` mode the key is
   always used when present; interactive mode prompts once.
4. `apiKeyHelper` output
5. `CLAUDE_CODE_OAUTH_TOKEN`
6. Profile/federation credentials; `/login` credentials sit below these.

Other relevant points:

- `claude setup-token` prints a one-year OAuth token for CI. It is not stored,
  needs a paid plan, and cannot do Remote Control or claude.ai connectors.
- `--bare` mode ignores `CLAUDE_CODE_OAUTH_TOKEN`.
- Admins can restrict logins to one organization with `forceLoginOrgUUID`
  (same authentication page). Worth setting in `~/.claude/settings.json` so
  nobody logs a personal account into the work sandbox. [Setting name from a
  secondary summary; confirm the exact key on the docs page.]

### Egress

Source: <https://code.claude.com/docs/en/network-config>.

| Host | Needed for |
|---|---|
| `api.anthropic.com` | model API, feature flags |
| `platform.claude.com` | OAuth token exchange, refresh, revocation (also for claude.ai accounts) |
| `claude.ai`, `claude.com` | account sign-in pages |
| `sso.claude.com` | SSO sign-in (browser side; only if your org uses SSO) |
| `mcp-proxy.anthropic.com` | claude.ai connectors; off with `ENABLE_CLAUDEAI_MCP_SERVERS=false` |
| `downloads.claude.ai` | native installer, auto-update, version check; off with `DISABLE_AUTOUPDATER=1` |
| `registry.npmjs.org` | npm install route, plugins, `npx` MCP servers (already in `kit-omp`) |
| `bridge.claudeusercontent.com` | Claude in Chrome / remote control; skip |

Optional telemetry goes to two Datadog hosts; `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC`
or the narrower `DISABLE_TELEMETRY` / `DISABLE_ERROR_REPORTING` switch it off
(the sbx `claude` kit uses the narrower pair, and documents why in its
`spec.yaml`).

## 3. How sbx handles a Claude subscription

Sources: <https://docs.docker.com/ai/sandboxes/agents/claude-code/>,
<https://docs.docker.com/ai/sandboxes/configuration/credentials/>,
<https://docs.docker.com/ai/sandboxes/customize/kits-v2/>,
<https://github.com/docker/sbx-kits-contrib/blob/main/claude/spec.yaml>.

- The proxy on the host holds the credential. For OAuth it intercepts the token
  exchange at `platform.claude.com/v1/oauth/token`, keeps the real
  access/refresh tokens on the host, and puts sentinel values
  (`sk-ant-oat01-proxy-managed`, `sk-ant-ort01-proxy-managed`) into
  `~/.claude/.credentials.json` inside the sandbox. The container never sees a
  usable token.
- Sign-in is `/login` inside Claude Code (the docs say so for the built-in
  `claude` agent). Service name is `anthropic`; the kit declares both an
  `apiKey` and an `oauth` block under that one service and the host decides
  which applies. If both exist, the API key wins.
- The contrib `claude` kit deliberately does **not** set `proxyManaged: true`
  on its `ANTHROPIC_API_KEY`. With it, the sentinel env var would shadow the
  subscription (precedence 3 above). In API-key mode it instead writes
  `"apiKeyHelper": "echo proxy-managed"` into `~/.claude/settings.json`, keyed
  on the `SBX_CRED_ANTHROPIC_MODE` env var (`apikey`, `oauth`, `none`).
- v2 kits (what `kit-omp` is) accept `credentials[].oauth` with
  `tokenEndpoint`, `sentinels`, `credentialFile` (template or structure),
  `resourceHosts`, `passthrough`. `passthrough: true` would hand real tokens to
  the sandbox; do not use it.
- A new kit needs a credential binding approved on the host on first run
  (`~/.config/sbx/credentials.yaml`); unattended starts withhold the credential.
- Constraints: volumes only apply at sandbox creation, `sbx kit add` rejects
  kits with `files/` or `setup.files`, and Docker's own `sbx/claude-sessions`
  mixin is v3-only, so it does not compose with `kit-omp` (v2).
- `kit-omp` pins `sbx` v0.39.0 in CI. Docker says v2 is "supported and not
  deprecated" but recommends v3 for new kits. v3 kits cannot be mixed with v1/v2
  kits, so staying on v2 is the consistent choice for now.

## 4. Herdr

`herdr integration install claude` exists in herdr 0.9.5 (checked locally with
`herdr integration install --help` and `status`). It installs
`~/.claude/hooks/herdr-agent-state.sh`, so Claude panes get agent-state
tracking like OMP panes already do. The `Dockerfile` already runs
`herdr integration install omp`.

## 5. Findings about the current repo

- `Dockerfile`: no `claude` binary. Add the native installer
  (`curl -fsSL https://claude.ai/install.sh | bash -s -- <version>`,
  into `~/.local/bin`, already on `PATH`). The contrib kit's Dockerfile does
  the same, ends with `claude --version`, and pre-creates `~/.claude/{projects,
  sessions,todos,shell-snapshots,statsig}`. The image is built for
  `linux/amd64,linux/arm64` under QEMU on GitHub Actions; running a prebuilt
  binary's `--version` under emulation is [INFERENCE: should work, may be slow].
  The installer accepts `stable`, `latest`, or a version, so pin with an `ARG`
  like `OMP_VERSION`.
- `kit-anthropic/spec.yaml`: `proxyManaged: true` on `ANTHROPIC_API_KEY` and
  an `x-api-key` inject on `api.anthropic.com`. Incompatible with subscription
  login in the same sandbox (section 3).
- `kit-omp/spec.yaml`: entrypoint is `herdr`, so no Claude-specific entrypoint
  is needed; the `claude` pane is started by hand. Egress already has
  `registry.npmjs.org` and GitHub hosts. The `github` credential is separate
  and does not conflict.
- `README.md` and the zsh helper `.omp()` document `copilot-kit` and
  `openrouter-kit` as defaults and `anthropic-kit` as opt-in.

## Decision for you

The subscription removes the `anthropic` API-key path for OMP (see section 1),
and Copilot goes away. Pick what OMP runs on:

| Option | OMP models | Notes |
|---|---|---|
| A. OpenRouter (already a mixin) | any model OpenRouter offers, including Claude at per-token API price | Cheapest to ship. Claude via OpenRouter is metered, which is the cost you want to avoid, so use non-Claude models there. |
| B. Another subscription OMP may use | OpenAI via `openai` / ChatGPT, Gemini API, etc. | OMP already lists their egress in `kit-omp`. Check each vendor's terms for OAuth reuse. |
| C. Anthropic API key for OMP, subscription for `claude` | Claude in OMP, billed per token | Both want the `anthropic` service and the `api.anthropic.com` domain. The repo's own comments note two services racing one domain is a problem. Needs two sandboxes, or a gateway/cloud-provider route. Not recommended in one sandbox. |

I recommend A (or B), with `claude` as the only Anthropic client.

## 6. Proposed shape

1. **Dockerfile**: add `ARG CLAUDE_CODE_VERSION`, install via the native
   installer as the `agent` user, `claude --version`, pre-create the
   `~/.claude/*` dirs, then `herdr integration install claude` next to the OMP
   one. Set `DISABLE_AUTOUPDATER=1` if you pin the version and want to drop
   `downloads.claude.ai` from egress.
2. **New mixin `kit-claude/`** (`schemaVersion: "2"`, `kind: mixin`) that
   replaces `kit-anthropic`. It reuses the contrib kit's credential shape:
   `service: anthropic`, `apiKey` without `proxyManaged`, the four inject
   domains, and the `oauth` block with `credentialFile.template`. Also:
   egress for `api.anthropic.com`, `platform.claude.com`, `claude.ai`,
   `claude.com` (+ `mcp-proxy.anthropic.com`, `console.anthropic.com` if you
   keep the contrib inject list); `DISABLE_TELEMETRY=1`,
   `DISABLE_ERROR_REPORTING=1`; an install hook seeding `~/.claude.json`
   (trust/onboarding flags) and `~/.claude/settings.json` (bypass-permissions
   mode, `apiKeyHelper` only when `SBX_CRED_ANTHROPIC_MODE=apikey`,
   `forceLoginOrgUUID`); the five session-state `volumes` plus a startup
   `chown` (block volumes mount root-owned). Take the install/startup snippets
   from <https://github.com/docker/sbx-kits-contrib/blob/main/claude/spec.yaml>.
3. **Delete or repurpose `kit-anthropic/`**, its workflow filter/publish step,
   README entries, and the zsh helper default. Add `kit-claude` to the
   workflow's path filters and publish steps.
4. **Workflow**: nothing else changes; the image rebuild picks up the
   `Dockerfile`.
5. **Docs**: README section on starting a `claude` pane (`claude` in a Herdr
   pane, first run `/login`, approve the binding prompt on the host).

## 7. Unverified, needs a spike on a real host

- Whether the OAuth `credentialFile` rendering and token-exchange interception
  work when the `oauth` block lives in a **mixin** on a custom **v2 sandbox
  kit** (the docs only show it on the contrib `claude` sandbox kit and v3
  built-ins). Test: create a sandbox with `--kit ./kit-claude`, run `claude`,
  `/login`, confirm `~/.claude/.credentials.json` holds only sentinels and a
  prompt works.
- Whether a mixin named `claude` collides with the built-in agent name. Use
  `claude-code` to avoid the question.
- The first-run `/login` flow in a Herdr pane without a browser: Claude Code
  prints a URL and waits for a pasted code. [INFERENCE from the OAuth flow;
  not tested.]
- Whether `sbx` honours `CLAUDE_CODE_OAUTH_TOKEN` / `claude setup-token` for
  unattended starts. Docs only describe `/login` inside the sandbox.
- Team/Enterprise specifics: `forceLoginOrgUUID` key name and whether your
  org's SSO needs `sso.claude.com` on the sandbox side (it is a browser-side
  step, so probably not).

## Sources not reachable from the sandbox

`code.claude.com` and `docs.anthropic.com` returned `403 Approval required` from
the sandbox proxy; the Claude Code docs above were read through the search
backend's page excerpts (`ketch search --scrape`), not full-page fetches.
Statements marked from those excerpts are accurate to the quoted text but the
tables may omit rows (excerpts were truncated with `...`).
