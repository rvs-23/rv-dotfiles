#!/usr/bin/env bash
# Relaunch the last Claude conversation in every tmux pane that had one.
# Runs automatically after tmux-resurrect restores (post-restore-all hook);
# safe to run by hand any time: panes already running something are skipped.
# For a running Mac (daily update), use claude-refresh instead.
#   tmux-claude-restore        relaunch
#   tmux-claude-restore -n     dry run: show what it would do
# Each run appends to ~/.local/state/claude-tmux-restore.log.

map_dir="$HOME/.local/state/claude-tmux"
dry=0; [ "${1:-}" = "-n" ] && dry=1
source "$(dirname "$(readlink -f "$0")")/claude-tmux-lib.sh"
[ -d "$map_dir" ] || { echo "no pane map yet ($map_dir)"; exit 0; }

for f in "$map_dir"/*; do
  [ -f "$f" ] || continue
  key="$(basename "$f")"
  IFS=$'\t' read -r sid cwd auth <"$f"
  wait_pane "$key"
  [ $rc = 2 ] && { say "skip $key: no such pane"; continue; }
  [ $rc = 3 ] && { say "skip $key: Claude already running"; continue; }
  [ $rc = 1 ] && { say "skip $key: busy or no prompt ($(tmux display -p -t "$key" '#{pane_current_command}'))"; continue; }
  line="claude --dangerously-skip-permissions --resume $sid"
  # Started on the claude.ai login: resume without the API key, or Claude
  # stops at "This session belongs to another account".
  [ "$auth" = account ] && line="env -u ANTHROPIC_API_KEY $line"
  [ -n "$cwd" ] && line="cd $(printf %q "$cwd") && $line"
  say "$key -> $sid"
  [ $dry = 1 ] && continue
  launch_in_pane "$key" "$line" &
done
wait
