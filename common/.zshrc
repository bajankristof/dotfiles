# zmodload zsh/zprof

export LANG='en_US.UTF-8'
export CLICOLOR='auto'
export HISTFILE="$HOME/.zsh_history"
export HISTSIZE='10000'
export SAVEHIST='10000'

autoload -Uz compinit
() {
  if (( $# )); then
    compinit && touch ~/.zcompdump
  else
    compinit -C
  fi
} ~/.zcompdump(N.mh+24)
autoload -Uz add-zsh-hook

setopt APPEND_HISTORY
setopt AUTO_CD
setopt AUTO_MENU
setopt AUTO_PARAM_SLASH
setopt COMPLETE_IN_WORD
setopt EXTENDED_GLOB
setopt HIST_IGNORE_DUPS
setopt HIST_REDUCE_BLANKS
setopt HIST_SAVE_NO_DUPS
setopt HIST_VERIFY
setopt NO_BEEP
setopt RM_STAR_WAIT
setopt SHARE_HISTORY

zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'
zstyle ':completion:*' special-dirs true

alias nohist=' '
function zsh-ignore-nohist() {
  [[ $1 =~ '^[[:space:]]*nohist([[:space:]]|$)' ]] && return 1
  return 0
}
add-zsh-hook zshaddhistory zsh-ignore-nohist

source $HOME/.config/zsh/brew.zsh
for entry in $HOME/.config/zsh/^brew.zsh; do
  if [[ -d $entry ]]; then
    local file="$entry/$(basename $entry).zsh"
    if [[ -f $file ]]; then
      source $file
    fi
  elif [[ $entry == *.zsh ]]; then
    source $entry
  fi
done

if [[ -d $HOME/.zsh.d ]]; then
  for entry in $HOME/.zsh.d/*.zsh; do
    source $entry
  done
fi

bindkey -v
bindkey -M viins 'jj' vi-cmd-mode
bindkey -M viins 'jk' vi-cmd-mode

function vi-cmd-reset-cursor() {
  case $KEYMAP in
    vicmd)              print -n '\e[2 q' ;;
    viins|main|*)       print -n '\e[5 q' ;;
  esac
}

function zle-keymap-select { vi-cmd-reset-cursor }
function zle-line-init     { vi-cmd-reset-cursor }
zle -N zle-keymap-select
zle -N zle-line-init

bindkey '^p' history-search-backward
bindkey '^n' history-search-forward
bindkey '^f' autosuggest-accept

eval "$(starship init zsh)"

# zprof
