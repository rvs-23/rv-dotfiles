#!/usr/bin/env bash
# Relaunch the last Claude conversation in every tmux pane that had one.
# Runs automatically after tmux-resurrect restores (post-restore-all hook);
# safe to run by hand any time: panes already running something are skipped.
#   tmux-claude-restore        relaunch
#   tmux-claude-restore -n     dry run: show what it would do

map_dir="$HOME/.local/state/claude-tmux"
dry=0; [ "$1" = "-n" ] && dry=1
[ -d "$map_dir" ] || { echo "no pane map yet ($map_dir)"; exit 0; }

for f in "$map_dir"/*; do
  [ -f "$f" ] || continue
  key="$(basename "$f")"
  IFS=$'\t' read -r sid cwd <"$f"
  # Right after a reboot the pane's zsh may still be starting up (brew --prefix
  # etc. shows as the current command), so wait up to ~15s for a bare shell.
  ready=0
  for _ in $(seq 30); do
    cmd="$(tmux display -p -t "$key" '#{pane_current_command}' 2>/dev/null)" || break
    case "$cmd" in zsh|bash|fish|sh|-zsh) ready=1; break ;; esac
    [ $dry = 1 ] && break
    sleep 0.5
  done
  [ -z "$cmd" ] && { echo "skip $key: pane gone"; continue; }
  [ $ready = 1 ] || { echo "skip $key: busy ($cmd)"; continue; }
  line="claude --dangerously-skip-permissions --resume $sid"
  [ -n "$cwd" ] && line="cd $(printf %q "$cwd") && $line"
  echo "$key -> $sid"
  [ $dry = 1 ] || tmux send-keys -t "$key" "$line" Enter
done
