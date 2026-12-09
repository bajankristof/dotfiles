function gmb {
  git rev-parse --git-dir &>/dev/null || return

  local ref
  for ref in refs/{heads,remotes/{origin,upstream}}/{main,trunk,mainline,default,stable,master}; do
    if git show-ref -q --verify $ref; then
      echo ${ref:t}
      return 0
    fi
  done

  echo master
  return 1
}

function gff {
  git log --graph --color=always \
      --format="%C(auto)%h%d %s %C(black)%C(bold)%cr" "$@" |
  fzf --ansi --no-sort --reverse --tiebreak=index --bind=ctrl-s:toggle-sort \
      --bind "ctrl-m:execute:
                (grep -o '[a-f0-9]\{7\}' | head -1 |
                xargs -I % sh -c 'git show --color=always % | less -R') << 'FZF-EOF'
                {}
FZF-EOF"
}

# Delete local branches whose upstream was deleted on the remote (e.g. merged PRs).
function gbp {
  git rev-parse --git-dir >/dev/null || return

  local main=$(gmb) head=$(git symbolic-ref -q --short HEAD) b s up
  local -a gone
  local -A tip=(${=$(git for-each-ref --format='%(refname) %(objectname)' refs/remotes)})

  (
    for r in ${(u)${(f)"$(git for-each-ref --format='%(upstream:remotename)' refs/heads)"}:#.}; do
      git remote prune $r >/dev/null &
    done
    wait
  )

  for b s up in ${=$(git for-each-ref refs/heads --format='%(if:equals=[gone])%(upstream:track)%(then)%(refname:short) %(objectname) %(upstream)%(end)')}; do
    [[ $b == $main ]] && continue
    if [[ $s == $tip[$up] ]] || {
      git merge-base --is-ancestor $s $main@{u} ||
      [[ $(git cherry $main@{u} $(git commit-tree "$s^{tree}" -p $(git merge-base $main@{u} $s) -m _)) == -* ]]
    } 2>/dev/null; then
      gone+=($b)
    else
      print -u2 "warning: skipping branch '$b': not fully merged into '$main'"
    fi
  done

  if [[ -n $head ]] && (( ${gone[(Ie)$head]} )) && ! git diff --quiet HEAD; then
    print -u2 "warning: skipping branch '$head': you have uncommitted changes"
    gone=(${gone:#$head})
  fi
  (( $#gone )) || return 0

  print "The following branches will be deleted:"; print -l "\t"${^gone}
  read -q "?Delete these branches? [y/N] " || { echo; return 1 }
  echo
  if (( ${gone[(Ie)$head]} )); then
    git switch $main || return
  fi
  git branch -D $gone
}

alias g='git'
alias ga='git add'
alias gaa='git add .'
alias gai='git add -i'
alias gb='git branch'
alias gbd='git branch -d'
alias gbD='git branch -D'
alias gbm='git branch -m'
alias gbs='git bisect'
alias gbsb='git bisect bad'
alias gbsg='git bisect good'
alias gc='git commit'
alias gco='git checkout'
alias gcb='git checkout -b'
alias gcm='git checkout $(gmb)'
alias gcl='git clone --recurse-submodules'
alias gd='git diff'
alias gdx='git diff --no-ext-diff'
alias gds='git diff --staged'
alias gdsx='git diff --staged --no-ext-diff'
alias gf='git fetch'
alias gl='git pull'
alias glg='git log --stat'
alias glgp='git log -p --stat --ext-diff'
alias glgs='git log -s --oneline'
alias gp='git push'
alias gpf='git push --force-with-lease'
alias gpt='git push --tags'
alias grb='git rebase'
alias grba='git rebase --abort'
alias grbc='git rebase --continue'
alias grbi='git rebase -i'
alias grbm='git rebase $(gmb)'
alias grbo='git rebase --onto'
alias grh='git reset'
alias grhh='git reset --hard'
alias grhs='git reset --soft'
alias grs='git restore'
alias grst='git restore --staged'
alias grev='git revert'
alias greva='git revert --abort'
alias grevc='git revert --continue'
alias grm='git rm'
alias grmc='git rm --cached'
alias gsh='git show --ext-diff'
alias gst='git status'
alias gsta='git stash'
alias gstc='git stash clear'
alias gstd='git stash drop'
alias gsti='git stash -p'
alias gstl='git stash list'
alias gstp='git stash pop'
alias gsua='git submodule add'
alias gsus='git submodule sync --recursive'
alias gsuu='git submodule update --init --recursive'
alias gt='git tag'
alias gwt='git worktree'
alias gwta='git worktree add'
alias gwtl='git worktree list'
alias gwtrm='git worktree remove'
