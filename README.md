# rv-dotfiles

## Tools

| Tool | Why |
|---|---|
| git, git-lfs, gh | Source control, large files, and GitHub from the terminal. |
| vim | Quick terminal edits. |
| tmux + tmux-resurrect + tmux-continuum | Persistent terminal sessions and panes, saved on an interval and auto-restored (layout + cwd + each pane's Claude conversation) after a restart. |
| starship, fzf, fzf-tab, zoxide | Prompt, history search, completion, and directory navigation. |
| jq, ffmpeg | JSON work and media processing. |
| uv, ruff | Python projects and formatting. |
| node@24, bun | JavaScript and Bun projects. |
| Claude Code, Codex | Coding agents. |

## Manual installs

A few things are installed by hand rather than through the Brewfile — a fresh Mac needs these done once, outside `install.sh`:

| What | How | Why not in the Brewfile |
|---|---|---|
| Homebrew | `install.sh` bootstraps it on first run | Prerequisite for everything else; listed here only for completeness. |
| Tailscale | Download from [tailscale.com](https://tailscale.com/download), sign into the personal tailnet ([remote-access.md](remote-access.md)) | The only GUI app in the setup; sign-in is interactive, and a standalone/running copy can't be pkg-upgraded by Homebrew. |
| mosh | `brew install mosh` per machine; the `mm` helper lives in `~/.zshrc.local` ([remote-access.md](remote-access.md)) | Kept optional per machine so the base setup stays minimal. |

## Local keys

Add only the keys you use to `~/.zshrc.local`:

```sh
export ANTHROPIC_API_KEY=""
export ANTHROPIC_API_KEY_B=""
export OPENAI_API_KEY=""
export PALANTIR_HOSTNAME=""
export PALANTIR_API_KEY=""
```

`gh` and Codex normally authenticate in the browser, so they do not need an API key. Keep project-specific keys in each project’s `.env`.

For Foundry, set only `PALANTIR_HOSTNAME` and `PALANTIR_API_KEY`. `zshrc` derives the alternate names some tooling expects — `FOUNDRY_API_TOKEN`, `FOUNDRY_TOKEN`, `FOUNDRY_HOSTNAME` — from them automatically (same values).

## New computer

> **GitHub is the canonical copy.** Edit files in `~/Documents/projects/rv-dotfiles`, commit and push. On other Macs, `git pull` in `~/Documents/projects/rv-dotfiles` picks up the changes; the symlinks already point there.

1. Install Xcode Command Line Tools and Homebrew.
2. Clone the repo: `git clone https://github.com/rvs-23/rv-dotfiles ~/Documents/projects/rv-dotfiles`.
3. Run `~/Documents/projects/rv-dotfiles/install.sh`.
4. Open a new terminal, then run `gh auth login`, `claude`, and `codex`.
5. Add local keys, paths, and SSH hosts to `~/.zshrc.local` and `~/.ssh/config.local`.

Run `./install.sh --yes` to accept default actions without prompts. Git commits as the personal identity (`rvs-23`); on a work machine run `./install.sh --work`, which writes the work identity to `~/.gitconfig.local`.

## Continue Claude from another Mac

The Mac mini is the always-on host; reach it from the Air on any network over Tailscale:

```sh
ssh mini
tmux attach -t proj    # the same live Claude Code session
```

Full setup, aliases, and a connection checklist are in [remote-access.md](remote-access.md).

## Raycast

`raycast/` holds Raycast script commands. In Raycast, open Settings → Script Commands and add this folder.

- `send-to-mini.sh` — copies the files selected in Finder to `~/Downloads` on the Mac mini (uses the `mini` SSH alias).
- `ghostty-window.sh` — opens a new Ghostty window in the home directory. Bind it to a hotkey in Raycast (Hyper+T).

## tmux and Claude after a restart

Open a terminal and run `tmux` (or `t <name>`). Continuum restores every session, then `tmux-claude-restore` reopens each pane's last Claude conversation.

- Each pane stops at Claude's "trust this folder" prompt for the home directory. Press ↓ then Enter.
- Don't type `exit` in a restored pane: in a one-pane session that deletes the session.
- After renaming a tmux session, start or `/resume` Claude in it once so the new name is recorded.
- If a pane comes back as a plain shell, run `tmux-claude-restore` (`-n` shows what it would do).
