#!/usr/bin/env bash
# Restart every idle Claude Code conversation running in tmux, on the newest
# Claude version, keeping each one's conversation, folder, login and launch flags.
# For a running Mac (e.g. each morning). After a reboot, tmux-claude-restore runs instead.
#   claude-refresh                 all tmux sessions
#   claude-refresh -n              dry run: show what it would do
#   claude-refresh -f              also restart ones already on the newest version
#                                  (to pick up settings, MCP, plugin or CLAUDE.md changes)
#   claude-refresh vault lessons   only these tmux sessions
# Skipped: conversations already on the newest version (unless -f), and busy ones
# (claude agents --json status other than "idle").
# Logs to ~/.local/state/claude-tmux-restore.log.

dry=0; force=0
while [ $# -gt 0 ]; do
  case "$1" in
    -n) dry=1 ;;
    -f) force=1 ;;
    -nf|-fn) dry=1; force=1 ;;
    -*) echo "unknown option $1"; exit 2 ;;
    *) break ;;
  esac
  shift
done
only=" $* "
source "$(dirname "$(readlink -f "$0")")/claude-tmux-lib.sh"

ver() { claude --version 2>/dev/null | awk '{print $1}'; }
before="$(ver)"
if [ $dry = 0 ]; then
  claude update >/dev/null 2>&1 || say "claude update failed; restarting on $before"
fi
after="$(ver)"
say "claude-refresh: Claude $before -> $after"

# Live conversations: "pid<TAB>sessionId<TAB>status<TAB>cwd", interactive ones only.
agents="$(claude agents --json 2>/dev/null | /usr/bin/python3 -c '
import json, sys
for a in json.load(sys.stdin):
    if a.get("kind") == "interactive" and a.get("pid"):
        print(a["pid"], a["sessionId"], a.get("status", "?"), a["cwd"], sep="\t")')" \
  || { echo "claude agents --json failed"; exit 1; }

# Decide the login prefix from the running process's environment, without printing keys.
login_prefix() {
  local env_line; env_line=" $(ps eww -o command= -p "$1" 2>/dev/null) "
  if [[ "$env_line" != *" ANTHROPIC_API_KEY="* ]]; then
    echo "env -u ANTHROPIC_API_KEY "                       # claude.ai subscription
  elif [ -n "${ANTHROPIC_API_KEY:-}" ] && [[ "$env_line" == *" ANTHROPIC_API_KEY=$ANTHROPIC_API_KEY "* ]]; then
    echo ""                                               # default API key
  elif [ -n "${ANTHROPIC_API_KEY_B:-}" ] && [[ "$env_line" == *" ANTHROPIC_API_KEY=$ANTHROPIC_API_KEY_B "* ]]; then
    echo 'ANTHROPIC_API_KEY="$ANTHROPIC_API_KEY_B" '      # key B (ccb); expanded by the pane's shell
  else
    return 1
  fi
}

# Launch flags minus the resume/continue ones; fails on args that ps can't quote back.
launch_flags() {
  local args; args="$(ps -o args= -p "$1")"
  [[ "$args" =~ ^[A-Za-z0-9\ ._/:=,@+-]+$ ]] || return 1
  set -- $args; shift                                     # drop "claude"
  local out=()
  while [ $# -gt 0 ]; do
    case "$1" in
      --resume|-r|--session-id) shift ;;
      --continue|-c) ;;
      *) out+=("$1") ;;
    esac
    shift
  done
  echo "${out[*]-}"
}

keys=(); lines=(); sids=(); pids=()
while read -r key pane_pid sess; do
  [ "$only" = "  " ] || [[ "$only" == *" $sess "* ]] || continue
  match=""
  for child in $(pgrep -P "$pane_pid"); do
    match="$(awk -F'\t' -v p="$child" '$1==p' <<<"$agents")"
    [ -n "$match" ] && break
  done
  [ -n "$match" ] || continue                             # no Claude in this pane
  IFS=$'\t' read -r pid sid status cwd <<<"$match"
  running="$(tmux display -p -t "$key" '#{pane_current_command}')"   # Claude shows as its version
  [ $force = 0 ] && [ "$running" = "$after" ] && { say "skip $key: already on $after"; continue; }
  [ "$status" = idle ] || { say "skip $key: $status"; continue; }
  prefix="$(login_prefix "$pid")" || { say "skip $key: unknown API key in its environment"; continue; }
  flags="$(launch_flags "$pid")" || { say "skip $key: launch args too complex to repeat"; continue; }
  line="cd $(printf %q "$cwd") && ${prefix}claude ${flags:+$flags }--resume $sid"
  say "$key: $sid ($([ -z "$prefix" ] && echo "API key" || { [[ $prefix == env* ]] && echo subscription || echo "API key B"; }))${flags:+ $flags}"
  keys+=("$key"); lines+=("$line"); sids+=("$sid"); pids+=("$pid")
done < <(tmux list-panes -a -F '#{session_name}:#{window_index}.#{pane_index} #{pane_pid} #{session_name}')

[ $dry = 1 ] && exit 0
[ ${#keys[@]} = 0 ] && { say "nothing to restart"; exit 0; }

# Stop: SIGTERM exits Claude cleanly (conversation saved, pane map kept).
for pid in "${pids[@]}"; do kill -TERM "$pid" 2>/dev/null; done

# Relaunch each pane once its shell prompt is back.
for i in "${!keys[@]}"; do
  key="${keys[$i]}"
  for _ in $(seq 30); do kill -0 "${pids[$i]}" 2>/dev/null || break; sleep 0.5; done
  if kill -0 "${pids[$i]}" 2>/dev/null; then say "FAILED $key: Claude did not stop, left as is"; keys[$i]=""; continue; fi
  wait_pane "$key"
  [ $rc = 0 ] || { say "FAILED $key: no shell prompt after stopping"; keys[$i]=""; continue; }
  launch_in_pane "$key" "${lines[$i]}" &
done
wait

# Verify: same conversation back, idle, on the new version.
sleep 3
now="$(claude agents --json 2>/dev/null | /usr/bin/python3 -c '
import json, sys
for a in json.load(sys.stdin):
    if a.get("kind") == "interactive": print(a["sessionId"], a.get("status", "?"))')"
for i in "${!keys[@]}"; do
  key="${keys[$i]}"; [ -n "$key" ] || continue
  v="$(tmux display -p -t "$key" '#{pane_current_command}')"
  st="$(awk -v s="${sids[$i]}" '$1==s {print $2}' <<<"$now")"
  if [ "$v" = "$after" ] && [ -n "$st" ]; then say "restarted $key on $v"
  else say "CHECK $key: version '$v', status '${st:-not listed}'"; fi
done
