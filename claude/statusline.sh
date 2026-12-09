#!/usr/bin/env bash
# Claude Code status line: mode | model | cost | folder | git branch + state.
# Reads the status JSON on stdin; prints one ANSI-coloured line.
input="$(cat)"

jqr() { jq -r "$1" <<<"$input" 2>/dev/null; }

model="$(jqr '.model.display_name // .model.id // "?"')"
cost="$(jqr '.cost.total_cost_usd // 0')"
cwd="$(jqr '.workspace.current_dir // .cwd // ""')"
mode="$(jqr '.permission_mode // .permissionMode // .output_style.name // empty')"
[ -n "$cwd" ] || cwd="$PWD"
folder="${cwd/#$HOME/~}"

dim=$'\e[2m'; rst=$'\e[0m'
cyan=$'\e[36m'; mag=$'\e[35m'; yel=$'\e[33m'; grn=$'\e[32m'; red=$'\e[31m'

out=""
[ -n "$mode" ] && out+="${mag}${mode}${rst} ${dim}|${rst} "
out+="${cyan}${model}${rst} ${dim}|${rst} "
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
