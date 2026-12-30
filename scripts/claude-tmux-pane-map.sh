#!/usr/bin/env bash
# Records which Claude session each tmux pane is on, so tmux-claude-restore can
# relaunch the right conversation after a reboot.
# Wired as a SessionStart + SessionEnd hook in ~/.claude/settings.json (install.sh adds it).
# Map: ~/.local/state/claude-tmux/<session>:<window>.<pane>  -> "<session_id>\t<cwd>\t<auth>"
# auth = "account" when Claude runs on the claude.ai login (no ANTHROPIC_API_KEY),
# else "apikey". A conversation must be resumed with the same login it started on.

map_dir="$HOME/.local/state/claude-tmux"
payload="$(cat)"
command -v tmux >/dev/null || exit 0

field() { printf '%s' "$payload" | /usr/bin/python3 -c "import json,sys;print(json.load(sys.stdin).get('$1',''))" 2>/dev/null; }
event="$(field hook_event_name)"
session_id="$(field session_id)"
cwd="$(field cwd)"

# Find the tmux pane: walk up from this hook's parent until a PID matches a pane's shell.
panes="$(tmux list-panes -a -F '#{pane_pid} #{session_name}:#{window_index}.#{pane_index}' 2>/dev/null)" || exit 0
# Count the Claude processes on the way: a `claude -p` run started by the pane's
# conversation fires this hook too, and must not replace it in the map.
pid=$PPID key="" claudes=0
while [ -n "$pid" ] && [ "$pid" -gt 1 ]; do
  key="$(awk -v p="$pid" '$1==p {print $2; exit}' <<<"$panes")"
  [ -n "$key" ] && break
  args="$(ps -o args= -p "$pid")"
  if [ "$(basename -- "${args%% *}")" = claude ]; then
    claudes=$((claudes + 1))
    [[ "$args " =~ \ (-p|--print)\  ]] && exit 0
  fi
  pid="$(ps -o ppid= -p "$pid" | tr -d ' ')"
done
[ -z "$key" ] && exit 0   # not running inside tmux
[ "$claudes" -gt 1 ] && exit 0   # nested inside another conversation

mkdir -p "$map_dir"
case "$event" in
  SessionStart)
    auth=apikey; [ -z "${ANTHROPIC_API_KEY:-}" ] && auth=account
    [ -n "$session_id" ] && printf '%s\t%s\t%s\n' "$session_id" "$cwd" "$auth" >"$map_dir/$key" ;;
  SessionEnd)
    # Forget the pane only when you deliberately quit (/exit, Ctrl-D).
    # Shutdowns and /clear must keep the mapping.
    [ "$(field reason)" = "prompt_input_exit" ] && rm -f "$map_dir/$key" ;;
esac
exit 0
