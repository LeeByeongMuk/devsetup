# Run in the target login shell, after its mise and XDG paths have been set.
emulate -L zsh
set -eu
cd -- "$HOME"

managed="$HOME/.config/mise/config.toml"
config_dir="${MISE_CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/mise}"
config="${MISE_GLOBAL_CONFIG_FILE:-$config_dir/config.toml}"
# mise expands a leading ~/ even when the variable was set literally.
config="${config/#\~\//$HOME/}"
layout=custom
[[ "${config:a}" != "${managed:a}" ]] || layout=default
if [[ "$1" == --layout ]]; then
  print -r -- "$layout"
  exit 0
fi

seed_mise_config() {
  [[ "$layout" == custom && ! -e "$config" && ! -L "$config" ]] || return 0
  if [[ -z "${MISE_GLOBAL_CONFIG_FILE:-}" ]]; then
    # Respect alternate global files and conf.d fragments the user already uses.
    local -a existing=("${config:h}"/*.toml(N) "${config:h}"/conf.d/*.toml(N))
    (( ${#existing} == 0 )) || return 0
  elif [[ "$config" != *.toml ]]; then
    print -u2 -r -- "error: create the selected mise config in its own format before installing: $config"
    return 1
  fi

  # Publish a complete seed without replacing a concurrently created file.
  mkdir -p -- "${config:h}"
  local temp
  temp="$(mktemp "${config:h}/.devsetup-mise.XXXXXX")"
  {
    cat -- "$1" > "$temp"
    /bin/link "$temp" "$config" || [[ -f "$config" ]]
  } always {
    rm -f -- "$temp"
  }
}

seed_mise_config "$2"
exec "$1" install
