# rv-dotfiles

The terminal setup I use on every Mac: zsh, git, tmux, vim, Starship and Ghostty.

I keep many Claude Code conversations open, each in its own tmux session. The scripts here bring them all back after a restart and move them to new Claude versions.

## How it works

The installer links these files into place, so editing one here changes the live setup. The tmux and Claude pieces then run by themselves.

```mermaid
flowchart LR
  brew["Brewfile"] --> install(["install.sh"])
  config["config/"] --> install
  scripts["scripts/"] --> install

  install --> apps["Packages"]
  install --> home["Shell and app config"]
  install --> bin["Commands"]
  install --> agent["Login agent"]
  install --> hook["Claude hook"]

  agent -->|at login| tmux["tmux restores sessions"]
  tmux --> chats["Claude conversations reopen"]
  hook -->|knows which conversation| chats
```

`raycast/` holds Raycast commands, and `docs/` explains [remote access](docs/remote-access.md) to my Mac mini.

## Set up a Mac

```sh
xcode-select --install
git clone https://github.com/rvs-23/rv-dotfiles ~/Documents/projects/rv-dotfiles
~/Documents/projects/rv-dotfiles/install.sh
```

It backs up any file it replaces as `*.bak.<date>` and is safe to run again. `--yes` accepts the defaults. Afterwards, open a new terminal and sign in with `gh auth login`, `claude` and `codex`.

These apps are installed by hand:

| App | Note |
|---|---|
| [Ghostty](https://ghostty.org) | The terminal. |
| [Raycast](https://raycast.com) | Add `raycast/` under Settings → Script Commands. |
| [Tailscale](https://tailscale.com/download) | For reaching the Mac mini. |
| mosh | Optional: `brew install mosh`. |

To update, always run the installer after pulling:

```sh
cd ~/Documents/projects/rv-dotfiles && git pull && ./install.sh
```

## Commands

The first group starts Claude Code, the second manages its tmux sessions, and the rest are small helpers.

| Command | Does |
|---|---|
| `cc` | Claude Code without permission prompts. |
| `cca`, `ccb` | The same, on the claude.ai login or the second API key. |
| `ccrc` | Claude Code with Remote Control. |
| `t`, `t <name>` | Lists tmux sessions, or opens one. |
| `cstart` | Three Claude panes in one session. |
| `claude-refresh` | Moves idle conversations to the newest Claude. |
| `tmux-claude-restore` | Reopens the last conversation in each pane. |
| `tomini <files>` | Sends files to the mini, or the clipboard if none are given. |
| `awake` | Keeps the Mac awake. |

Git shortcuts are in `config/zshrc`.

## Per-machine files

Secrets and settings that differ between Macs go here, never in the repo.

| File | For |
|---|---|
| `~/.zshrc.local` | API keys, paths, private aliases. |
| `~/.ssh/config.local` | SSH hosts such as `mini`. |
| `~/.gitconfig.local` | A different git identity. |

<details>
<summary><b>Good to know</b></summary>

- Leave a session with `Ctrl-b d`. Typing `exit` in its only pane deletes it.
- After renaming a session, `/resume` Claude in it once so the new name is saved.
- After changing Claude settings or plugins, run `claude-refresh -f`.
- `claude-refresh -n` and `tmux-claude-restore -n` show what they would do.
- If a pane comes back as a plain shell, run `tmux-claude-restore`. Both log to `~/.local/state/claude-tmux-restore.log`.

</details>
