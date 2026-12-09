FROM docker/sandbox-templates:shell-docker
ARG OMP_VERSION=19.0.0
ARG RTK_VERSION=v0.48.0
ARG OHMYJEV_VERSION=0.14.0
ARG CLAUDE_CODE_VERSION=2.1.340
ARG EGM_VERSION=0.1.1
ARG EGM_COMMIT=70406c4d22cc7ea8299637c2c5b44625c48b3f08
LABEL org.opencontainers.image.title="Docker Sandbox Template for Oh My Pi"
LABEL org.opencontainers.image.description="Experimental sandbox environment for Oh My Pi coding agent"
LABEL org.opencontainers.image.version="${OMP_VERSION}"
LABEL org.opencontainers.image.licenses="MIT"
LABEL com.docker.sandboxes="templates"
LABEL com.docker.sandboxes.base="docker/sandbox-templates:shell"
LABEL com.docker.sandboxes.flavor="omp"

USER root
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
       ca-certificates \
       curl \
       fd-find \
       libstdc++6 \
       socat \
       unzip \
       gzip \
    && ln -sf /usr/bin/fdfind /usr/bin/fd \
    && RTK_INSTALL_DIR=/usr/local/bin RTK_VERSION=${RTK_VERSION} \
       sh -c 'curl -fsSL https://raw.githubusercontent.com/rtk-ai/rtk/refs/heads/master/install.sh | sh' \
    && rm -rf /var/lib/apt/lists/*

ENV RTK_TELEMETRY_DISABLED=1
# Claude Code: no auto-update (version is pinned), telemetry or claude.ai connectors.
ENV DISABLE_AUTOUPDATER=1
ENV DISABLE_TELEMETRY=1
ENV DISABLE_ERROR_REPORTING=1
ENV ENABLE_CLAUDEAI_MCP_SERVERS=false
ENV SHELL=/bin/bash
# The copilot sbx secret is a fine-grained PAT. Copilot rejects PATs under
# OMP's default chat identity (copilot-chat); the Copilot CLI identity accepts them.
ENV COPILOT_INTEGRATION_ID=copilot-developer-cli
ENV PATH="/home/agent/.local/bin:/home/agent/.bun/bin:${PATH}"
COPY --chown=agent:agent bash/bashrc /home/agent/.bashrc
COPY --chown=agent:agent --chmod=755 bash/claude-sync /home/agent/.local/bin/claude-sync
COPY --chown=agent:agent claude/claude.json /home/agent/.claude.json
COPY --chown=agent:agent claude/settings.json /home/agent/.claude/settings.json
COPY --chown=agent:agent claude/CLAUDE.md /home/agent/.claude/CLAUDE.md
COPY --chown=agent:agent claude/agents/ /home/agent/.claude/agents/
COPY --chown=agent:agent claude/commands/ /home/agent/.claude/commands/
COPY --chown=agent:agent --chmod=755 claude/statusline.sh /home/agent/.claude/statusline.sh
COPY --chown=agent:agent rtk/config.toml /home/agent/.config/rtk/config.toml
COPY --chown=agent:agent herdr/config.toml /home/agent/.config/herdr/config.toml
COPY --chown=agent:agent omp/gcx/config.yaml /home/agent/.config/gcx/config.yaml

USER agent
RUN curl -fsSL https://bun.sh/install | bash \
    && curl -fsSL https://herdr.dev/install.sh | sh \
    && export HUNK_INSTALL_DIR=/home/agent/.local/bin \
    && curl -fsSL https://hunk.dev/install.sh | sh \
    && curl -fsSL https://ketch.run/install | sh \
    && curl -fsSL https://raw.githubusercontent.com/grafana/gcx/main/scripts/install.sh | sh \
    && command -v gcx \
    && command -v hunk \
    && command -v ketch \
    && curl -fsSL https://omp.sh/install | sh -s -- --binary --ref "v${OMP_VERSION}" \
    && rtk init -g --agent pi \
    && omp plugin marketplace add google/elephant-goldfish-model \
    && git -C /home/agent/.omp/plugins/cache/marketplaces/egm fetch --depth 1 origin "${EGM_COMMIT}" \
    && git -C /home/agent/.omp/plugins/cache/marketplaces/egm checkout --detach "${EGM_COMMIT}" \
    && test "$(bun -e 'console.log(require(process.env.HOME + "/.omp/plugins/cache/marketplaces/egm/plugin.json").version)')" = "${EGM_VERSION}" \
    && omp plugin install egm@egm \
    && curl -fsSL https://claude.ai/install.sh | bash -s -- "${CLAUDE_CODE_VERSION}" \
    && claude --version \
    && rtk init -g --auto-patch \
    && claude plugin marketplace add /home/agent/.omp/plugins/cache/marketplaces/egm \
    && claude plugin install egm@egm \
    && omp plugin install github:RockinPaul/pi-blackhole-omp \
    && omp plugin install ohmyjev@${OHMYJEV_VERSION} \
    && omp plugin config set ohmyjev writeGate false

 # Install the repository resources into OMP's native global resource locations.
 # The OMP config below also declares these locations explicitly.
 COPY --chown=agent:agent skills /home/agent/.omp/agent/skills
 COPY --chown=agent:agent themes /home/agent/.omp/agent/themes
 COPY --chown=agent:agent prompts /home/agent/.omp/agent/prompts
 COPY --chown=agent:agent extensions /home/agent/.omp/agent/extensions
 COPY --chown=agent:agent omp/config.yml /home/agent/.omp/agent/config.yml
 # Project-level OMP config (AGENTS.md, RULES.md, config.yml, mcp.json). The `omp` shell
 # function in bash/bashrc symlinks these into ./.omp of the current directory.
 COPY --chown=agent:agent omp/project /home/agent/.omp/project
 # Blackhole global settings: footer status bar off (compaction and memory keep running).
 COPY --chown=agent:agent omp/pi-blackhole-config.json /home/agent/.omp/agent/pi-blackhole/pi-blackhole-config.json
 # Herdr's omp integration needs ~/.omp/agent/extensions, so install it after the COPY above.
 RUN herdr integration install omp && herdr integration install claude && herdr plugin install --yes cloudmanic/herdr-plus
 # Claude Code reads the same skills as OMP: one SKILL.md tree, two entry points.
 RUN mkdir -p /home/agent/.claude && ln -s /home/agent/.omp/agent/skills /home/agent/.claude/skills
 
 RUN /home/agent/.bun/bin/bun pm cache rm 2>/dev/null || true
 
