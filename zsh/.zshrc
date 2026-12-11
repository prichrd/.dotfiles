#!/bin/zsh

function _x { >&2 echo "\e[90m>> $@\033[0m"; "$@"; }

export EDITOR="nvim"
export VISUAL="nvim"

eval "$(/opt/homebrew/bin/brew shellenv)"
export PATH="$HOME/.local/bin:$PATH"
export PATH="$HOME/go/bin:$PATH"
export PATH="$HOME/bin:$PATH"
export PATH="$HOME/.rd/bin:$PATH"
export PATH="$HOME/.cargo/env:$PATH"
export PATH="/usr/local/bin:$PATH"
export PATH="/usr/local/go/bin:$PATH"
export PATH="/opt/homebrew/opt/coreutils/libexec/gnubin:$PATH"

# History: large, shared across sessions, no duplicates
HISTFILE="$HOME/.zsh_history"
HISTSIZE=50000
SAVEHIST=50000
setopt share_history extended_history hist_ignore_all_dups hist_ignore_space hist_reduce_blanks

# Completion (brew formulas, Docker Desktop and kubectl)
fpath=("$(brew --prefix)/share/zsh/site-functions" $fpath)
[ -d "$HOME/.docker/completions" ] && fpath=("$HOME/.docker/completions" $fpath)
autoload -Uz compinit && compinit
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'
command -v kubectl >/dev/null && source <(kubectl completion zsh)

# Vi mode: beam cursor in insert, block in normal
bindkey -v
KEYTIMEOUT=1
bindkey -M viins '^?' backward-delete-char '^H' backward-delete-char
# Emacs-style line ends in insert mode (Rex prefix is C-a, so press C-a twice)
bindkey -M viins '^A' beginning-of-line '^E' end-of-line
_vi_cursor() { [[ $KEYMAP == vicmd ]] && printf '\e[2 q' || printf '\e[6 q'; }
zle-keymap-select() { _vi_cursor; }
zle-line-init() { _vi_cursor; }
zle -N zle-keymap-select
zle -N zle-line-init

# Prompt: robbyrussell look, with git branch and dirty marker.
# The branch is read synchronously (cheap); the dirty check runs git status in
# the background and redraws the prompt when it finishes, so a large repo never
# blocks the prompt. The last dirty state is kept while in the same repo so the
# marker doesn't flicker on every prompt.
setopt prompt_subst
typeset -g _gp_ref= _gp_top= _gp_dirty= _gp_fd= _gp_info=

_gp_render() {
  if [[ -z $_gp_ref ]]; then
    _gp_info=
    return
  fi
  local mark=
  [[ -n $_gp_dirty ]] && mark=' %F{yellow}✗'
  _gp_info="%B%F{blue}git:(%F{red}${_gp_ref//\%/%%}%F{blue})${mark}%f%b "
}

_gp_async_done() {
  local fd=$1 out=
  [[ -z $2 ]] && read -r -u $fd out
  zle -F $fd
  exec {fd}<&-
  _gp_fd=
  [[ -n $out ]] && _gp_dirty=1 || _gp_dirty=
  _gp_render
  zle && zle reset-prompt
}

_gp_precmd() {
  if [[ -n $_gp_fd ]]; then
    zle -F $_gp_fd 2>/dev/null
    exec {_gp_fd}<&-
    _gp_fd=
  fi

  local top
  top=$(git rev-parse --show-toplevel 2>/dev/null)
  if [[ -z $top ]]; then
    _gp_ref= _gp_top= _gp_dirty=
    _gp_render
    return
  fi
  _gp_ref=$(git symbolic-ref --short HEAD 2>/dev/null || git rev-parse --short HEAD 2>/dev/null)
  [[ $top != $_gp_top ]] && _gp_dirty=
  _gp_top=$top
  _gp_render

  exec {_gp_fd}< <(git status --porcelain --ignore-submodules=dirty 2>/dev/null | head -n 1)
  zle -F $_gp_fd _gp_async_done
}

autoload -Uz add-zsh-hook
add-zsh-hook precmd _gp_precmd
PROMPT='%B%(?:%F{green}:%F{red})➜  %F{cyan}%c%f%b ${_gp_info}'

source $(brew --prefix)/Cellar/fzf/$(fzf --version | cut -d ' ' -f 1)/shell/key-bindings.zsh

alias v="nvim"
alias vi="nvim"
alias vim="nvim"

alias k="kubectl"
alias kdp="kubectl describe pods"
alias kgp="kubectl get pods"

alias g="git"

alias ls="gls -h --color=always --group-directories-first"

setopt globdots

if [ -f $HOME/.work/.zshrc ]; then
  source $HOME/.work/.zshrc
fi
