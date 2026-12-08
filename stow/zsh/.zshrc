# Dynamite Desktop — Zsh Configuration
# Fast, modular interactive shell without heavy frameworks

# ----- Environment & Paths -----
typeset -U path PATH
path=(
  "$HOME/.local/bin"
  "$HOME/dotfiles/scripts"
  "$HOME/.cargo/bin"
  $path
)
export PATH

export EDITOR="nvim"
export VISUAL="nvim"
export SUDO_EDITOR="nvim"
export PAGER="less -F -X"

# Fast NVM PATH resolution + lazy-loaded nvm command for instant startup
export NVM_DIR="$HOME/.config/nvm"
if [[ -d "$NVM_DIR/versions/node" ]]; then
  local _latest_node
  _latest_node=("$NVM_DIR"/versions/node/*(N[-1]))
  [[ -n "${_latest_node[1]}" && -d "${_latest_node[1]}/bin" ]] && path=("${_latest_node[1]}/bin" $path)
fi
if [[ -s "$NVM_DIR/nvm.sh" ]]; then
  nvm() {
    unfunction nvm 2>/dev/null
    source "$NVM_DIR/nvm.sh"
    [[ -s "$NVM_DIR/bash_completion" ]] && source "$NVM_DIR/bash_completion"
    nvm "$@"
  }
fi

# ----- Persistent History -----
HISTFILE="${HISTFILE:-$HOME/.histfile}"
HISTSIZE=50000
SAVEHIST=50000

setopt APPEND_HISTORY
setopt INC_APPEND_HISTORY
setopt SHARE_HISTORY
setopt HIST_IGNORE_DUPS
setopt HIST_IGNORE_ALL_DUPS
setopt HIST_FIND_NO_DUPS
setopt HIST_IGNORE_SPACE
setopt HIST_REDUCE_BLANKS
setopt HIST_VERIFY
setopt EXTENDED_HISTORY
setopt INTERACTIVE_COMMENTS
setopt AUTO_CD

# ----- Kitty Shell Integration -----
if [[ -n "$KITTY_INSTALLATION_DIR" && -r "$KITTY_INSTALLATION_DIR/shell-integration/zsh/kitty-integration" ]]; then
  export KITTY_SHELL_INTEGRATION="no-cursor"
  autoload -Uz -- "$KITTY_INSTALLATION_DIR/shell-integration/zsh/kitty-integration"
  kitty-integration
  unfunction kitty-integration
fi

# Keep terminal window title updated with current directory/command
autoload -Uz add-zsh-hook
_dynamite_precmd_title() { print -Pn "\e]0;%n@%m: %~\a" }
_dynamite_preexec_title() { print -Pn "\e]0;${1%% *} — %~\a" }
add-zsh-hook precmd _dynamite_precmd_title
add-zsh-hook preexec _dynamite_preexec_title

# ----- Completion System (with visual menu) -----
local _zsh_cache="${XDG_CACHE_HOME:-$HOME/.cache}/zsh"
[[ -d "$_zsh_cache" ]] || mkdir -p "$_zsh_cache"

autoload -Uz compinit
if [[ -n "$_zsh_cache/zcompdump"(#qN.mh-24) ]]; then
  compinit -C -d "$_zsh_cache/zcompdump"
else
  compinit -d "$_zsh_cache/zcompdump"
fi

zmodload zsh/complist
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|[._-]=* r:|=*' 'l:|=* r:|=*'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' group-name ''
zstyle ':completion:*:descriptions' format '%F{8}── %d ──%f'
zstyle ':completion:*' use-cache on
zstyle ':completion:*' cache-path "$_zsh_cache/compcache"

# ----- Keybindings & Practical History Search -----
bindkey -e
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search

# Up/Down arrows search history matching current prefix
[[ -n "${terminfo[kcuu1]}" ]] && bindkey "${terminfo[kcuu1]}" up-line-or-beginning-search
[[ -n "${terminfo[kcud1]}" ]] && bindkey "${terminfo[kcud1]}" down-line-or-beginning-search
bindkey '^[[A' up-line-or-beginning-search
bindkey '^[[B' down-line-or-beginning-search
bindkey '^P'   up-line-or-beginning-search
bindkey '^N'   down-line-or-beginning-search
bindkey '^R'   history-incremental-search-backward

# Word navigation & editing in Kitty/Xterm
bindkey '^[[1;5C' forward-word
bindkey '^[[1;5D' backward-word
bindkey '^[[H'    beginning-of-line
bindkey '^[[F'    end-of-line
bindkey '^[[3~'   delete-char

# Menu selection navigation
bindkey -M menuselect '^[[Z' reverse-menu-complete

# ----- Useful Aliases -----
alias ls='ls --color=auto -F'
alias ll='ls -lah --color=auto'
alias la='ls -A --color=auto'
alias grep='grep --color=auto'
alias vim='nvim'

# ----- Plugins (System -> User XDG fallback) -----
ZSH_AUTOSUGGEST_STRATEGY=(history completion)
ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE=30
ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=8'

for _autosug in \
  /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh \
  "$HOME/.local/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh"; do
  if [[ -r "$_autosug" ]]; then
    source "$_autosug"
    bindkey '^J' autosuggest-accept
    break
  fi
done
unset _autosug

# ----- Prompt (Starship) & Optional Navigation -----
export STARSHIP_CONFIG="${XDG_STATE_HOME:-$HOME/.local/state}/dynamite/current/starship.toml"
if command -v starship >/dev/null 2>&1; then
  eval "$(starship init zsh)"
fi

if command -v zoxide >/dev/null 2>&1; then
  eval "$(zoxide init zsh --cmd cd)"
fi

# Syntax highlighting must be sourced last
for _synhl in \
  /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh \
  "$HOME/.local/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"; do
  if [[ -r "$_synhl" ]]; then
    source "$_synhl"
    break
  fi
done
unset _synhl

# ----- macOS-compatible & Personal Aliases -----
alias pbcopy="wl-copy"
alias pbpaste="wl-paste"
alias open="xdg-open"
alias cls="clear"
alias ..="cd .."
alias ...="cd ../.."
alias gs="git status -sb"
alias ga="git add"
alias gc="git commit"
alias gp="git push"
alias gl="git log --oneline -n 15"
alias airdrop="/home/dan/dotfiles/scripts/airdrop.sh"
alias server-mode="/home/dan/dotfiles/scripts/power-mode.sh server"
alias notebook-mode="/home/dan/dotfiles/scripts/power-mode.sh notebook"
alias settings="/home/dan/.local/bin/dynamite-settings &"

# ----- Tree folder view (macOS style; uses eza / tree / Python fallback) -----
tree() {
  if command -v eza >/dev/null 2>&1; then
    eza --tree --icons --group-directories-first "$@"
  elif command -v /usr/bin/tree >/dev/null 2>&1; then
    /usr/bin/tree -C -F --dirsfirst "$@"
  else
    python3 - "${1:-.}" "${2:-3}" << 'PY'
import os, sys
root = os.path.abspath(sys.argv[1])
max_d = int(sys.argv[2]) if str(sys.argv[2]).isdigit() else 3
print(os.path.basename(root) or root)
def walk(d, prefix="", depth=0):
    if depth >= max_d: return
    try:
        entries = sorted(os.listdir(d), key=lambda x: (not os.path.isdir(os.path.join(d, x)), x.lower()))
    except PermissionError:
        return
    entries = [e for e in entries if e not in (".git", "node_modules", "__pycache__")]
    for i, name in enumerate(entries):
        last = (i == len(entries) - 1)
        p = os.path.join(d, name)
        is_d = os.path.isdir(p)
        print(f"{prefix}{"└── " if last else "├── "}{name}{"/" if is_d else ""}")
        if is_d:
            walk(p, prefix + ("    " if last else "│   "), depth + 1)
walk(root)
PY
  fi
}

# ----- Terminal Startup (kotofetch) -----
if [[ -o interactive ]] && [[ -z "${KOTOFETCH_SHOWN:-}" ]] && command -v kotofetch >/dev/null 2>&1; then
  export KOTOFETCH_SHOWN=1
  kotofetch
fi
