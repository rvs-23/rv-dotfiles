#!/usr/bin/env bash
# cca: Claude Code on the claude.ai subscription login instead of the API key
# (needed for computer use and Remote Control). A script, not an alias, so it
# also works in shells opened before it was installed.
exec env -u ANTHROPIC_API_KEY -u ANTHROPIC_API_KEY_B claude --dangerously-skip-permissions "$@"
