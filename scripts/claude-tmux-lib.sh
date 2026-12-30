# shellcheck shell=bash
# Shared helpers for tmux-claude-restore and claude-refresh (sourced, not run).
# Callers set $dry (0/1) before sourcing.

log="$HOME/.local/state/claude-tmux-restore.log"

say() { echo "$*"; [ "${dry:-0}" = 1 ] || echo "$(date '+%F %T') $*" >>"$log"; }

# 0 = idle shell with a prompt drawn, 1 = not yet, 2 = pane does not exist,
# 3 = Claude already running there (shows as claude, node or a version number).
# Right after a reboot, pane_current_command flips to "zsh" between .zshrc
# subprocesses (brew, starship init ...) long before the prompt exists, and
# keys sent then are lost. So also wait for a prompt on screen.
pane_state() {
  local cmd
  cmd="$(tmux display -p -t "$1" '#{pane_current_command}' 2>/dev/null)"
  [ -n "$cmd" ] || return 2
  [[ "$cmd" =~ ^(claude|node|[0-9]+\.[0-9]+\.[0-9]+)$ ]] && return 3
  case "$cmd" in zsh|bash|fish|sh|-zsh) ;; *) return 1 ;; esac
  tmux capture-pane -p -t "$1" | grep -qE '^(❯|❮)|[$%#❯] *$'
}

# Wait up to ~60s for pane_state to settle; sets $rc. Dry runs check once.
wait_pane() {
  for _ in $(seq 120); do
    pane_state "$1"; rc=$?
    [ $rc = 1 ] && [ "${dry:-0}" = 0 ] || return 0
    sleep 0.5
  done
}

# Claude asks "Trust this folder?" on every launch in $HOME (Yes is not
# remembered there) and the cursor starts on "No, exit". Pick Yes.
accept_trust() {
  local screen
  for _ in $(seq 60); do             # up to ~30s for Claude to start
    screen="$(tmux capture-pane -p -t "$1")"
    if grep -q '❯ Yes, I trust this folder' <<<"$screen"; then
      tmux send-keys -t "$1" Enter   # cursor is on Yes: confirm
      say "$1: trust accepted"
      return
    fi
    # Dialog drawn but cursor still on No: move down, then re-check next loop
    # (a key sent before the dialog takes input is dropped).
    grep -q 'Yes, I trust this folder' <<<"$screen" && tmux send-keys -t "$1" Down
    # Claude already up without a trust prompt (folder trusted): stop waiting.
    pane_state "$1"; [ $? = 3 ] && grep -q 'bypass permissions\|⏵⏵' <<<"$screen" && return
    sleep 0.5
  done
  say "$1: trust prompt not seen"
}

# Type a launch line into an idle shell pane, then answer the trust prompt.
launch_in_pane() {
  [ "$(tmux display -p -t "$1" '#{pane_in_mode}')" = 1 ] && tmux send-keys -t "$1" -X cancel
  sleep 1                            # let the prompt settle
  tmux send-keys -t "$1" C-c         # drop any half-typed input
  tmux send-keys -t "$1" "clear && $2" Enter   # clear: no stale dialog text for accept_trust
  accept_trust "$1"
}
