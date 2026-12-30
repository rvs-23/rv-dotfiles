#!/usr/bin/env zsh

session="cc"
left_dir="${CSTART_LEFT_DIR:-$HOME}"
top_right_dir="${CSTART_TOP_RIGHT_DIR:-$HOME}"
bottom_right_dir="${CSTART_BOTTOM_RIGHT_DIR:-$HOME}"

# "=" = exact name; without it "cc" also matches a session like "ccnotes".
if tmux has-session -t "=$session" 2>/dev/null; then
  exec tmux attach -t "=$session"
fi

claude_command() {
  local session_id=$1
  if [[ -n "$session_id" ]]; then
    print -r -- "claude --dangerously-skip-permissions --resume $session_id"
  else
    print -r -- "claude --dangerously-skip-permissions"
  fi
}

tmux new-session -d -s "$session" -c "$left_dir"
tmux send-keys -t "$session":1.1 "$(claude_command "${CSTART_LEFT_SESSION:-}")" Enter

tmux split-window -h -t "$session":1.1 -c "$top_right_dir"
tmux send-keys -t "$session":1.2 "$(claude_command "${CSTART_TOP_RIGHT_SESSION:-}")" Enter

tmux split-window -v -t "$session":1.2 -c "$bottom_right_dir"
tmux send-keys -t "$session":1.3 "$(claude_command "${CSTART_BOTTOM_RIGHT_SESSION:-}")" Enter

tmux select-pane -t "$session":1.1
exec tmux attach -t "=$session"
