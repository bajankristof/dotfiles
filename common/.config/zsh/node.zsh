export npm_config_cache="$HOME/.cache/npm"

export PNPM_HOME="$HOME/.local/share/pnpm"
export pnpm_config_store_dir="$HOME/.cache/pnpm"
case ":$PATH:" in
  *":$PNPM_HOME:"*) ;;
  *) export PATH="$PNPM_HOME:$PATH" ;;
esac
