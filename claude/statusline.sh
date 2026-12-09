#!/usr/bin/env bash
# Claude Code status line: mode | model | context | cost | folder | git branch + state.
# Reads the status JSON on stdin; prints one ANSI-coloured line.
input="$(cat)"

jqr() { jq -r "$1" <<<"$input" 2>/dev/null; }

model="$(jqr '.model.display_name // .model.id // "?"')"
cost="$(jqr '.cost.total_cost_usd // 0')"
cwd="$(jqr '.workspace.current_dir // .cwd // ""')"
mode="$(jqr '.permission_mode // .permissionMode // .output_style.name // empty')"
ctx_size="$(jqr '.context_window.context_window_size // 0')"
ctx_used="$(jqr '(.context_window.current_usage // {}) | ((.input_tokens // 0) + (.cache_creation_input_tokens // 0) + (.cache_read_input_tokens // 0))')"
[ -n "$cwd" ] || cwd="$PWD"
folder="${cwd/#$HOME/~}"

human() { awk -v n="$1" 'BEGIN{ if (n>=1000000) printf "%.1fM", n/1e6; else if (n>=1000) printf "%.0fk", n/1e3; else printf "%d", n }'; }

dim=$'\e[2m'; rst=$'\e[0m'
cyan=$'\e[36m'; mag=$'\e[35m'; yel=$'\e[33m'; grn=$'\e[32m'; red=$'\e[31m'

out=""
[ -n "$mode" ] && out+="${mag}${mode}${rst} ${dim}|${rst} "
out+="${cyan}${model}${rst} ${dim}|${rst} "
if [ "${ctx_size:-0}" -gt 0 ] 2>/dev/null; then
  pct=$(( ctx_used * 100 / ctx_size ))
  ctx_col="$grn"; [ "$pct" -ge 50 ] && ctx_col="$yel"; [ "$pct" -ge 80 ] && ctx_col="$red"
  out+="${ctx_col}$(human "$ctx_used")/$(human "$ctx_size") ${pct}%${rst} ${dim}|${rst} "
fi
out+="${yel}$(printf '$%.2f' "$cost")${rst} ${dim}|${rst} "
out+="${folder}"

if branch="$(git -C "$cwd" symbolic-ref --short -q HEAD 2>/dev/null || git -C "$cwd" rev-parse --short HEAD 2>/dev/null)"; then
  git_part="${grn}${branch}${rst}"
  dirty="$(git -C "$cwd" status --porcelain 2>/dev/null | wc -l | tr -d ' ')"
  [ "$dirty" -gt 0 ] && git_part+=" ${red}*${dirty}${rst}"
  read -r behind ahead < <(git -C "$cwd" rev-list --left-right --count '@{upstream}...HEAD' 2>/dev/null) || true
  [ "${ahead:-0}" -gt 0 ] && git_part+=" ${grn}↑${ahead}${rst}"
  [ "${behind:-0}" -gt 0 ] && git_part+=" ${red}↓${behind}${rst}"
  out+=" ${dim}|${rst} ${git_part}"
fi
printf '%s' "$out"
