# Run in the target login shell, after its mise and XDG paths have been set.
emulate -L zsh
# An alias from a startup file must not replace a command below.
setopt no_aliases
set -eu
setopt pipefail
# A startup file can wrap cd or print from a directory hook.
builtin cd -q -- "$HOME"

# A local assignment in .zshenv is invisible to the mise subprocess.
for name in XDG_CONFIG_HOME MISE_CONFIG_DIR MISE_GLOBAL_CONFIG_FILE MISE_CONFIG_FILE MISE_TILDE_HOME; do
  [[ ${(tP)name-} == *export* ]] || unset "$name"
done
default_config_home="$HOME/.config"
config_home="${XDG_CONFIG_HOME:-$default_config_home}"
managed="$default_config_home/mise/config.toml"
config_dir="${MISE_CONFIG_DIR:-$config_home/mise}"
global_file="${MISE_GLOBAL_CONFIG_FILE:-${MISE_CONFIG_FILE:-}}"
config="${global_file:-$config_dir/config.toml}"
# mise expands a leading ~/ even when the variable was set literally.
tilde_home="${MISE_TILDE_HOME:-$HOME}"
[[ "$tilde_home" == /* ]] || tilde_home="$HOME"
if [[ "$config" == '~/'* && "$tilde_home" != "$HOME" ]]; then
  # Probes can run before mise is installed. When present, use the same
  # executable as the runtime step, even under the doctor's clean PATH.
  mise_bin="$1"
  if [[ "$1" == --* ]]; then mise_bin="${2-}"; fi
  if [[ -n "$mise_bin" ]]; then
    mise_version="$(MISE_OFFLINE=1 "$mise_bin" --version)"
    autoload -Uz is-at-least
    is-at-least 2026.12.6 "${mise_version%% *}" || tilde_home="$HOME"
  fi
fi
config="${config/#\~\//$tilde_home/}"
# Compare the physical paths even when neither file has been created yet.
# Quote the path as one line so a newline in its name survives the probe.
if [[ "$1" == --config-path ]]; then
  builtin print -r -- $'\n'"config=${(qqqq)${config:P:a}}"
  exit 0
fi
layout=custom
# Resolving .. before a symlink can hide a distinct config directory.
[[ "${config:a}" != "${managed:a}" || "${config:P:a}" != "${managed:P:a}" ]] || layout=default
if [[ "$1" == --layout ]]; then
  if (( ${+ZDOTDIR} )) && [[ ! "$ZDOTDIR" -ef "$HOME" ]]; then
    print -u2 -r -- 'Note: ZDOTDIR selects a different startup directory. Check that its .zprofile and .zshrc load the managed files in your home.'
  fi
  if [[ "$config_home" == /* && "${config_home:P:a}" != "${default_config_home:P:a}" ]]; then
    print -u2 -r -- 'Note: devsetup manages ~/.config/git/ignore and ~/.config/ghostty/config.ghostty. With a custom XDG_CONFIG_HOME, check the active files as described in docs/manual-setup.md.'
  fi
  # A startup file may have left an unfinished line on standard output.
  print -r -- $'\n'"$layout"
  exit 0
fi

active_configs() {
  "$1" config ls --json | command jq -j '.[] | .path, "\u0000"'
}

seed_mise_config() {
  local mise_bin="$1" source_config="$2" loaded file
  [[ "$layout" == custom && ! -e "$config" && ! -L "$config" ]] || return 0
  if [[ -z "$global_file" ]]; then
    local -a entries=("${config:h}"/*(DN[1]))
    if (( ${#entries} )); then
      # Ask mise which files are active in this profile. A backup or an
      # inactive config.<env>.toml can share the same directory.
      loaded="$(active_configs "$mise_bin")" || return 1
      for file in "${(@0)loaded}"; do
        [[ -n "$file" ]] || continue
        if [[ "${file:h}" -ef "${config:h}" || "${file:a}" == "${config:h:a}/conf.d/"* ]]; then
          return 0
        fi
      done
    fi
  elif [[ "$config" != *.toml ]]; then
    print -u2 -r -- "error: create the selected mise config in its own format before installing: $config"
    return 1
  fi

  # Publish a complete seed without replacing a concurrently created file.
  # Shell functions from login files can still wrap commands with aliases off.
  /bin/mkdir -p -- "${config:h}"
  local temp
  temp="$(/usr/bin/mktemp "${config:h}/.devsetup-mise.XXXXXX")"
  {
    # ERR_EXIT ends the shell before the always block, so failures clean up first.
    /bin/cat -- "$source_config" > "$temp" || { /bin/rm -f -- "$temp"; return 1 }
    if /bin/link "$temp" "$config"; then
      # Let mise resolve ignored paths, profiles and globs. Other active
      # files can still provide all required tools, so only report a note.
      if loaded="$(active_configs "$mise_bin")"; then
        for file in "${(@0)loaded}"; do
          [[ ! "$file" -ef "$config" ]] || return 0
        done
        print -u2 -r -- "Note: mise did not load $config. Check mise config ls and MISE_IGNORED_CONFIG_PATHS."
      fi
    else
      [[ -f "$config" ]] || { /bin/rm -f -- "$temp"; return 1 }
    fi
  } always {
    /bin/rm -f -- "$temp"
  }
}

seed_mise_config "$1" "$2"
exec "$1" install "${@:3}"
