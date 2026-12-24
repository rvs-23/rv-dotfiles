# Keep PATH entries unique: nested shells (tmux panes, subshells) re-run the
# exports below, which would otherwise stack duplicates.
typeset -U PATH path   # both names: assigning to PATH alone skips -U on path

if [[ -x /opt/homebrew/bin/brew ]]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
elif [[ -x /usr/local/bin/brew ]]; then
  eval "$(/usr/local/bin/brew shellenv)"
fi

export PATH="$HOME/.local/bin:$PATH"
export EDITOR=vim
export LANG=en_US.UTF-8

# Fixed tmux socket dir so GUI and SSH logins share one server. On macOS each
# login gets its own $TMPDIR, which otherwise hides sessions started in another
# login (e.g. a session made on the mini's screen is invisible over SSH).
export TMUX_TMPDIR="$HOME/.tmux"

if command -v brew >/dev/null 2>&1; then
  node_bin="$(brew --prefix node 2>/dev/null)/bin"
  bun_bin="$(brew --prefix bun 2>/dev/null)/bin"
  [[ -x "$node_bin/node" ]] && export PATH="$node_bin:$PATH"
  [[ -x "$bun_bin/bun" ]] && export PATH="$bun_bin:$PATH"
fi
# Tools installed with `bun add -g` land here (Homebrew bun is the runtime above).
export PATH="$HOME/.bun/bin:$PATH"

HISTFILE="$HOME/.zsh_history"
HISTSIZE=50000
SAVEHIST=50000
setopt SHARE_HISTORY HIST_IGNORE_DUPS HIST_IGNORE_SPACE HIST_REDUCE_BLANKS EXTENDED_HISTORY

autoload -Uz compinit
compinit
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'l:|=* r:|=*'

if command -v brew >/dev/null 2>&1; then
  fzf_tab="$(brew --prefix fzf-tab 2>/dev/null)/share/fzf-tab/fzf-tab.zsh"
  [[ -r "$fzf_tab" ]] && source "$fzf_tab"
fi

if command -v fzf >/dev/null 2>&1; then
  source <(fzf --zsh)
fi

if command -v zoxide >/dev/null 2>&1; then
  eval "$(zoxide init zsh)"
fi

alias ll='ls -al'
alias llt='ls -alt'
alias g='git'
alias gs='git status'
alias gd='git diff'
alias gl='git log --oneline --graph --decorate -20'
alias gp='git pull'
alias gco='git checkout'
alias ..='cd ..'
alias ...='cd ../..'
alias path='echo $PATH | tr ":" "\n"'
alias awake='caffeinate -dimsu'
# Tailscale CLI: the standalone app hides its binary in the bundle and must run in-place
# (a symlink out of the bundle crashes), so alias the real path.
[[ -x "/Applications/Tailscale.app/Contents/MacOS/Tailscale" ]] && \
  alias tailscale="/Applications/Tailscale.app/Contents/MacOS/Tailscale"
alias cc='claude --dangerously-skip-permissions'
# cca = Claude on the claude.ai account login instead of the API key (needed for computer use).
alias cca='env -u ANTHROPIC_API_KEY claude --dangerously-skip-permissions'

ccb() {
  if [[ -z "${ANTHROPIC_API_KEY_B:-}" ]]; then
    print -u2 'ANTHROPIC_API_KEY_B is not set'
    return 1
  fi
  ANTHROPIC_API_KEY="$ANTHROPIC_API_KEY_B" claude --dangerously-skip-permissions "$@"
}

ccrc() {
  env -u ANTHROPIC_API_KEY -u ANTHROPIC_API_KEY_B claude --remote-control "$@"
}

t() {
  # "=" = exact name; without it tmux prefix-matches (t lesson → lessons).
  tmux attach -t "=$1" 2>/dev/null || tmux new -s "$1"
}

# tomini: no args sends the clipboard text to the mini's clipboard (the mini
# stays logged into its GUI, so remote pbcopy reaches the real pasteboard).
# With args, copies those files or folders into the mini's ~/Downloads.
tomini() {
  if (( $# )); then
    scp -r "$@" mini:Downloads/
  else
    pbpaste | ssh mini pbcopy
  fi
}

# lfde: open (or rejoin) the palantir-random tmux session, start Claude Code in it
# and point it at the local Foundry OpenAPI spec.
lfde() {
  local session=palantir-random
  local spec
  spec=$(ls -t "$HOME"/Projects/tools/platform/palantir-api-catalog/*.openapi.json 2>/dev/null | head -1)

  if ! tmux has-session -t "$session" 2>/dev/null; then
    if [[ -z "$spec" ]]; then
      print -u2 'No OpenAPI spec found in ~/Projects/tools/platform/palantir-api-catalog'
      return 1
    fi
    tmux new-session -d -s "$session" -c "${spec:h}" -e "LFDE_SPEC=$spec"
    tmux send-keys -t "$session" 'cc "Load the Palantir Foundry OpenAPI spec at $LFDE_SPEC. It is 42 MB, so search its paths with python and do not read it whole. Check x-ontz-tested before using an endpoint. Auth: source ~/.zshrc.local gives PALANTIR_API_KEY, host ontologize.palantirfoundry.com. Then wait for my question."' Enter
  fi

  if [[ -n "${TMUX:-}" ]]; then
    tmux switch-client -t "$session"
  else
    tmux attach -t "$session"
  fi
}

if command -v starship >/dev/null 2>&1; then
  eval "$(starship init zsh)"
fi

[[ -f "$HOME/.zshrc.local" ]] && source "$HOME/.zshrc.local"

# Foundry token/hostname aliases — set PALANTIR_* in ~/.zshrc.local and the
# FOUNDRY_* names some tooling expects are derived automatically (same value).
# Must run after ~/.zshrc.local is sourced. Only fills a name that is unset.
[[ -n "${PALANTIR_API_KEY:-}"  && -z "${FOUNDRY_API_TOKEN:-}" ]] && export FOUNDRY_API_TOKEN="$PALANTIR_API_KEY"
[[ -n "${PALANTIR_API_KEY:-}"  && -z "${FOUNDRY_TOKEN:-}" ]]     && export FOUNDRY_TOKEN="$PALANTIR_API_KEY"
[[ -n "${PALANTIR_HOSTNAME:-}" && -z "${FOUNDRY_HOSTNAME:-}" ]]  && export FOUNDRY_HOSTNAME="$PALANTIR_HOSTNAME"

