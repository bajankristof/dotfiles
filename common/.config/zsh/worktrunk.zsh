(( $+commands[wt] )) || return

() {
  local cache="${XDG_CACHE_HOME:-$HOME/.cache}/worktrunk/init.zsh"
  if [[ ! -s $cache || ${commands[wt]:A} -nt $cache ]]; then
    mkdir -p "${cache:h}" && command wt config shell init zsh >| "$cache"
  fi
  source "$cache"
}

alias wtls='wt list'
alias wts='wt switch'
alias wta='wt switch --create'
alias wtrm='wt remove'
