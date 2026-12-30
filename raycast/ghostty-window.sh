#!/bin/bash

# @raycast.schemaVersion 1
# @raycast.title Ghostty Window
# @raycast.mode silent
# @raycast.packageName Terminal
# @raycast.description Open a new Ghostty window (not a tab) in the home directory.

if pgrep -xq ghostty; then
  osascript <<APPLESCRIPT
tell application "Ghostty"
  new window with configuration {initial working directory:"$HOME"}
  activate
end tell
APPLESCRIPT
else
  open -a Ghostty "$HOME"
fi
