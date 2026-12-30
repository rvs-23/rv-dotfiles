#!/bin/bash

# @raycast.schemaVersion 1
# @raycast.title Send to Mini
# @raycast.mode compact
# @raycast.packageName Remote
# @raycast.description Copy the files selected in Finder to ~/Downloads on the Mac mini.

selection=$(osascript <<'APPLESCRIPT'
tell application "Finder"
  set out to ""
  repeat with f in (selection as alias list)
    set out to out & POSIX path of f & linefeed
  end repeat
end tell
return out
APPLESCRIPT
)

files=()
while IFS= read -r line; do
  [ -n "$line" ] && files+=("$line")
done <<< "$selection"

if [ ${#files[@]} -eq 0 ]; then
  echo "Select files in Finder first"
  exit 1
fi

if scp -rq "${files[@]}" mini:~/Downloads/; then
  echo "Sent ${#files[@]} to mini:~/Downloads"
else
  echo "scp failed — is the mini reachable?"
  exit 1
fi
