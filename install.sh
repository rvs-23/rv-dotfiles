#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "$0")" && pwd)"
ASSUME_YES=false
PROFILE=personal

for arg in "$@"; do
  case "$arg" in
    --yes) ASSUME_YES=true ;;
    --work) PROFILE=work ;;
    *) echo "Usage: ./install.sh [--yes] [--work]" >&2; exit 1 ;;
  esac
done

mkdir -p "$DOTFILES_DIR/logs"
LOG_FILE="$DOTFILES_DIR/logs/install-$(date +%Y%m%d-%H%M%S).log"
exec > >(tee -a "$LOG_FILE") 2>&1

info() { printf '→ %s\n' "$1"; }
ok() { printf '✓ %s\n' "$1"; }
warn() { printf '⚠ %s\n' "$1"; }

confirm() {
  local prompt=$1 default=$2 answer

  if $ASSUME_YES; then
    [[ "$default" == "Y" ]]
    return
  fi

  if [[ "$default" == "Y" ]]; then
    printf '%s [Y/n] ' "$prompt"
  else
    printf '%s [y/N] ' "$prompt"
  fi
  read -r answer </dev/tty || true

  if [[ -z "$answer" ]]; then
    [[ "$default" == "Y" ]]
  else
    [[ "$answer" =~ ^[Yy]$ ]]
  fi
}

if ! xcode-select -p >/dev/null 2>&1; then
  info "Requesting Xcode Command Line Tools"
  xcode-select --install
  warn "Finish the macOS installation, then run ./install.sh again"
  exit 0
fi

if ! command -v brew >/dev/null 2>&1; then
  info "Installing Homebrew"
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi

if command -v brew >/dev/null 2>&1; then
  BREW_BIN="$(command -v brew)"
elif [[ -x /opt/homebrew/bin/brew ]]; then
  BREW_BIN=/opt/homebrew/bin/brew
elif [[ -x /usr/local/bin/brew ]]; then
  BREW_BIN=/usr/local/bin/brew
else
  echo "Homebrew was not found after installation" >&2
  exit 1
fi

BREW_PREFIX="$("$BREW_BIN" --prefix)"
eval "$("$BREW_BIN" shellenv)"
export PATH="$HOME/.local/bin:$PATH"

info "Installing Homebrew packages"
# A single already-present/unmanageable package (e.g. a standalone Tailscale that
# brew can't upgrade) must not abort the whole install — the config linking below
# is the point. Warn and continue instead of dying under `set -e`.
if ! brew bundle --file="$DOTFILES_DIR/Brewfile" --no-upgrade; then
  warn "Some Homebrew packages failed (see above) — continuing with the rest of setup"
fi

NODE_BIN="$(brew --prefix node)/bin"
BUN_BIN="$(brew --prefix bun)/bin"
[[ -x "$NODE_BIN/node" ]] && export PATH="$NODE_BIN:$PATH"
[[ -x "$BUN_BIN/bun" ]] && export PATH="$BUN_BIN:$PATH"

if ! command -v claude >/dev/null 2>&1; then
  info "Installing Claude Code"
  curl -fsSL https://claude.ai/install.sh | bash
  export PATH="$HOME/.local/bin:$PATH"
else
  ok "Claude Code"
fi

if git lfs version >/dev/null 2>&1; then
  ok "Git LFS"
else
  warn "Git LFS is unavailable"
fi

OUTDATED_FORMULAE=()
OUTDATED_CASKS=()

while IFS= read -r package; do
  if [[ -n "$(brew outdated --quiet "$package" 2>/dev/null)" ]]; then
    OUTDATED_FORMULAE+=("$package")
  fi
done < <(/usr/bin/awk -F'"' '/^brew / { print $2 }' "$DOTFILES_DIR/Brewfile")

while IFS= read -r package; do
  if [[ -n "$(brew outdated --cask --quiet "$package" 2>/dev/null)" ]]; then
    OUTDATED_CASKS+=("$package")
  fi
done < <(/usr/bin/awk -F'"' '/^cask / { print $2 }' "$DOTFILES_DIR/Brewfile")

if [[ ${#OUTDATED_FORMULAE[@]} -gt 0 || ${#OUTDATED_CASKS[@]} -gt 0 ]]; then
  warn "Updates available: ${OUTDATED_FORMULAE[*]:-} ${OUTDATED_CASKS[*]:-}"
  if confirm "Upgrade available packages?" N; then
    [[ ${#OUTDATED_FORMULAE[@]} -eq 0 ]] || brew upgrade "${OUTDATED_FORMULAE[@]}"
    [[ ${#OUTDATED_CASKS[@]} -eq 0 ]] || brew upgrade --cask "${OUTDATED_CASKS[@]}"
  fi
fi

backup_path() {
  local path=$1 candidate counter=1
  candidate="${path}.bak.$(date +%Y%m%d-%H%M%S)"
  while [[ -e "$candidate" || -L "$candidate" ]]; do
    candidate="${path}.bak.$(date +%Y%m%d-%H%M%S).$counter"
    counter=$((counter + 1))
  done
  printf '%s' "$candidate"
}

link_file() {
  local source=$1 destination=$2 target backup
  mkdir -p "$(dirname "$destination")"

  if [[ -L "$destination" ]]; then
    target="$(readlink "$destination")"
    if [[ "$target" == "$source" ]]; then
      ok "$destination"
      return
    fi
    if confirm "Repoint $destination?" Y; then
      ln -sfn "$source" "$destination"
      ok "Repointed $destination"
    else
      warn "Skipped $destination"
    fi
    return
  fi

  if [[ -e "$destination" ]]; then
    if confirm "Back up and link $destination?" Y; then
      backup="$(backup_path "$destination")"
      mv "$destination" "$backup"
      ln -s "$source" "$destination"
      ok "Linked $destination"
    else
      warn "Skipped $destination"
    fi
    return
  fi

  ln -s "$source" "$destination"
  ok "Linked $destination"
}

for plugin in tmux-resurrect tmux-continuum; do
  plugin_dir="$HOME/.tmux/plugins/$plugin"
  case "$plugin" in
    tmux-resurrect) plugin_tag=v4.0.0 ;;
    tmux-continuum) plugin_tag=v3.1.0 ;;  # v3.1.0, not master: master has a stray `set -x` debug line
  esac

  if git -C "$plugin_dir" rev-parse HEAD >/dev/null 2>&1; then
    ok "$plugin"
    continue
  fi

  info "Installing $plugin ($plugin_tag)"
  rm -rf "$plugin_dir"
  mkdir -p "$(dirname "$plugin_dir")"
  if git clone --quiet --depth 1 --branch "$plugin_tag" "https://github.com/tmux-plugins/$plugin" "$plugin_dir"; then
    ok "$plugin"
  else
    warn "Could not install $plugin — tmux session save/restore won't work until this is retried"
  fi
done

info "Linking configuration"
link_file "$DOTFILES_DIR/zshrc" "$HOME/.zshrc"
link_file "$DOTFILES_DIR/gitconfig" "$HOME/.gitconfig"
link_file "$DOTFILES_DIR/gitignore_global" "$HOME/.gitignore"
link_file "$DOTFILES_DIR/tmux.conf" "$HOME/.tmux.conf"
link_file "$DOTFILES_DIR/vimrc" "$HOME/.vimrc"
link_file "$DOTFILES_DIR/starship.toml" "$HOME/.config/starship.toml"
link_file "$DOTFILES_DIR/ghostty/config" "$HOME/.config/ghostty/config"
link_file "$DOTFILES_DIR/ssh/config" "$HOME/.ssh/config"
link_file "$DOTFILES_DIR/scripts/claude-sessions.sh" "$HOME/.local/bin/cstart"
chmod +x "$DOTFILES_DIR/scripts/claude-sessions.sh"

# Claude-in-tmux restore: the hook records each pane's Claude conversation,
# tmux-claude-restore relaunches them after tmux-resurrect (see tmux.conf).
link_file "$DOTFILES_DIR/scripts/tmux-claude-restore.sh" "$HOME/.local/bin/tmux-claude-restore"
link_file "$DOTFILES_DIR/scripts/claude-tmux-pane-map.sh" "$HOME/.claude/hooks/tmux-pane-map.sh"
# claude-refresh: daily restart of running tmux Claude sessions onto the newest version.
link_file "$DOTFILES_DIR/scripts/claude-refresh.sh" "$HOME/.local/bin/claude-refresh"
chmod +x "$DOTFILES_DIR/scripts/tmux-claude-restore.sh" "$DOTFILES_DIR/scripts/claude-tmux-pane-map.sh" "$DOTFILES_DIR/scripts/claude-refresh.sh"

# At login, start tmux in the background so the restore (and the Claude
# relaunch) is done before Ghostty opens. Copied, not linked: launchd wants a real file.
agent="$HOME/Library/LaunchAgents/com.rv.tmux-restore.plist"
mkdir -p "$HOME/Library/LaunchAgents" "$HOME/.local/state"
sed "s|HOME_PLACEHOLDER|$HOME|g" "$DOTFILES_DIR/launchd/com.rv.tmux-restore.plist" >"$agent.new"
if ! cmp -s "$agent.new" "$agent"; then
  mv "$agent.new" "$agent"
  launchctl bootout "gui/$(id -u)/com.rv.tmux-restore" 2>/dev/null || true
  launchctl bootstrap "gui/$(id -u)" "$agent" && ok "Login agent com.rv.tmux-restore"
else
  rm "$agent.new"; ok "Login agent com.rv.tmux-restore (unchanged)"
fi

# Register the hook in Claude's settings.json without touching anything else there.
/usr/bin/python3 - "$HOME/.claude/settings.json" <<'PY'
import json, os, sys
path = sys.argv[1]
settings = json.load(open(path)) if os.path.exists(path) else {}
cmd = "bash " + os.path.expanduser("~/.claude/hooks/tmux-pane-map.sh")
hooks = settings.setdefault("hooks", {})
changed = False
for event in ("SessionStart", "SessionEnd"):
    groups = hooks.setdefault(event, [])
    if not any(h.get("command") == cmd for g in groups for h in g.get("hooks", [])):
        groups.append({"hooks": [{"type": "command", "command": cmd}]})
        changed = True
if changed:
    with open(path, "w") as f:
        json.dump(settings, f, indent=2)
        f.write("\n")
print(("✓ Registered" if changed else "✓ Already registered") + " Claude tmux pane-map hook")
PY

if [[ ! -e "$HOME/.zshrc.local" ]]; then
  cp "$DOTFILES_DIR/zshrc.local.example" "$HOME/.zshrc.local"
  chmod 600 "$HOME/.zshrc.local"   # holds API keys — keep it private
  ok "Created ~/.zshrc.local"
else
  ok "~/.zshrc.local"
fi

# gitconfig commits as the personal identity. --work overrides it on this
# machine only, through ~/.gitconfig.local, which gitconfig includes.
if [[ "$PROFILE" == work ]]; then
  printf '[user]\n\tname = rsharmaontologize\n\temail = rsharma@ontologize.com\n' > "$HOME/.gitconfig.local"
  ok "Git identity: work (~/.gitconfig.local)"
elif [[ -e "$HOME/.gitconfig.local" ]]; then
  warn "~/.gitconfig.local exists and overrides the personal git identity. Move it to Trash if this is a personal machine."
else
  ok "Git identity: personal"
fi

if [[ -n "${TMUX:-}" ]] || tmux list-sessions >/dev/null 2>&1; then
  warn "tmux is already running — it won't see tmux.conf changes until you run: tmux source-file ~/.tmux.conf (or restart the server)"
fi

printf '\nDone. Log: %s\n' "$LOG_FILE"
