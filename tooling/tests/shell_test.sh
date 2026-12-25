#!/usr/bin/env bash
set -euo pipefail

unset CDPATH GREP_OPTIONS
SCRIPT_DIR="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" && /bin/pwd -P)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd -P)"
fail() { echo "test failed: $*" >&2; exit 1; }
command -v zsh >/dev/null 2>&1 || { echo 'skip: zsh startup scenarios (zsh is not installed)'; exit 0; }
zsh -n "$REPO_ROOT/home/dot_zprofile"
zsh -n "$REPO_ROOT/home/dot_zshrc"
# Bash 3.2 accepts cd "". Stop on mktemp failure before arming cleanup.
scratch="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/devsetup-shell-test.XXXXXX")" || exit 1
TEST_ROOT="$(cd -P -- "${scratch:?}" && /bin/pwd -P)" || exit 1
[[ "$TEST_ROOT" -ef "$scratch" && ! "$TEST_ROOT" -ef . ]] || exit 1
trap 'rm -rf -- "${TEST_ROOT:?}"' EXIT

# Each scenario gets its own home and its own stand-in Homebrew prefix, so the
# tools installed on this machine do not decide the result.
new_home() {
  home="$TEST_ROOT/$1/home"
  prefix="$TEST_ROOT/$1/brew"
  mkdir -p "$home" "$prefix/bin"
  cp "$REPO_ROOT/home/dot_zprofile" "$home/.zprofile"
  cp "$REPO_ROOT/home/dot_zshrc" "$home/.zshrc"
}
stub() {
  printf '#!/bin/sh\n%s\n' "$2" > "$1"
  chmod +x "$1"
}
# start_zsh FLAGS COMMAND starts zsh as a new terminal would: nothing inherited.
start_zsh() {
  env -i HOME="$home" HOMEBREW_PREFIX="$prefix" TERM=dumb PATH=/usr/bin:/bin:/usr/sbin:/sbin zsh "$1" "$2" 2> "$TEST_ROOT/stderr"
}
path_lines() { sed -n 's/^PATH=//p' <<< "$1" | tr ':' '\n'; }
count_in_path() { path_lines "$1" | grep -c -x -F -- "$2" || true; }
position_in_path() { path_lines "$1" | grep -n -x -F -- "$2" | cut -d: -f1; }
report='print -r -- "PATH=$PATH"; print -r -- "brew=${commands[brew]-} gh=${commands[gh]-} mise=${MISE_SHELL-} bun=${BUN_INSTALL-}:${BUN_COMPLETION-} rc=${LOCAL_RC-} profile=${LOCAL_PROFILE-}"'

echo 'scenario: login and non-login shells find Homebrew tools and set PATH once'
new_home full
stub "$prefix/bin/brew" "[ \"\$1\" = shellenv ] || exit 64
echo 'export HOMEBREW_PREFIX=\"$prefix\";'
echo 'export PATH=\"$prefix/bin:$prefix/sbin\${PATH+:\$PATH}\";'"
stub "$prefix/bin/gh" 'exit 0'
stub "$prefix/bin/mise" "echo \"\$*\" >> \"$TEST_ROOT/full/mise.log\"
case \"\$*\" in
  'activate zsh --shims') echo 'export PATH=\"\$HOME/.local/share/mise/shims:\$PATH\"' ;;
  'activate zsh') echo 'export MISE_SHELL=zsh' ;;
esac"
toolbox="$home/Library/Application Support/JetBrains/Toolbox/scripts"
mkdir -p "$home/.local/bin" "$home/.bun/bin" "$home/.kimi-code/bin" "$toolbox"
for flags in -lic -ic -lc; do
  output="$(start_zsh "$flags" "$report")"
  for dir in "$home/.local/bin" "$home/.bun/bin" "$home/.kimi-code/bin" "$toolbox"; do
    [[ "$(count_in_path "$output" "$dir")" == 1 ]] || fail "zsh $flags should add $dir once"
  done
done
printf '%s\n' 'export BUN_COMPLETION=loaded' > "$home/.bun/_bun"
printf '%s\n' 'export LOCAL_RC=read' > "$home/.zshrc.local"
printf '%s\n' 'export LOCAL_PROFILE=read' > "$home/.zprofile.local"
for flags in -lic -ic; do
  : > "$TEST_ROOT/full/mise.log"
  output="$(start_zsh "$flags" "$report")" || fail "zsh $flags did not start"
  [[ ! -s "$TEST_ROOT/stderr" ]] || fail "zsh $flags wrote errors: $(head -n 3 "$TEST_ROOT/stderr")"
  grep -q "brew=$prefix/bin/brew gh=$prefix/bin/gh " <<< "$output" || fail "zsh $flags does not find brew and gh"
  grep -q ' mise=zsh ' <<< "$output" || fail "zsh $flags did not activate mise"
  grep -q " bun=$home/.bun:loaded " <<< "$output" || fail "zsh $flags did not set up Bun and its completion"
  grep -q ' rc=read ' <<< "$output" || fail "zsh $flags did not read ~/.zshrc.local"
  for keymap in emacs viins; do
    grep -Fxq '"^[[13;2u" accept-line' <<< "$(start_zsh "$flags" "bindkey -M $keymap '^[[13;2u'")" ||
      fail "Shift+Enter from Ghostty is not Enter in the $keymap keymap of zsh $flags"
  done
  [[ "$(count_in_path "$output" "$home/.local/bin")" == 1 ]] || fail "zsh $flags does not have ~/.local/bin on PATH once"
  [[ -z "$(path_lines "$output" | sort | uniq -d)" ]] || fail "zsh $flags repeats a PATH entry"
  bun_at="$(position_in_path "$output" "$home/.bun/bin")"
  local_at="$(position_in_path "$output" "$home/.local/bin")"
  brew_at="$(position_in_path "$output" "$prefix/bin")"
  [[ -n "$bun_at" && -n "$local_at" && -n "$brew_at" && "$bun_at" -lt "$local_at" && "$local_at" -lt "$brew_at" ]] \
    || fail "zsh $flags does not order PATH as Bun, ~/.local/bin, Homebrew"
  grep -Fxq 'activate zsh' "$TEST_ROOT/full/mise.log" || fail "zsh $flags did not run mise activate"
  if [[ "$flags" == -lic ]]; then
    grep -q ' profile=read$' <<< "$output" || fail 'the login shell did not read ~/.zprofile.local'
    grep -Fxq 'activate zsh --shims' "$TEST_ROOT/full/mise.log" || fail 'the login shell did not add mise shims'
    [[ "$(count_in_path "$output" "$home/.local/share/mise/shims")" == 1 ]] || fail 'the login shell does not have the shims on PATH once'
  else
    grep -q ' profile=$' <<< "$output" || fail 'the non-login shell read ~/.zprofile.local'
    ! grep -Fxq 'activate zsh --shims' "$TEST_ROOT/full/mise.log" || fail 'the non-login shell added shims'
  fi
done

echo 'scenario: zsh array options preserve PATH entries with spaces and all command lookups'
for options in KSH_ARRAYS SH_WORD_SPLIT 'KSH_ARRAYS SH_WORD_SPLIT'; do
  printf 'setopt %s\n' "$options" > "$home/.zshenv"
  for flags in -lic -ic -lc; do
    output="$(start_zsh "$flags" "$report")" || fail "zsh $flags did not start with $options"
    [[ ! -s "$TEST_ROOT/stderr" ]] || fail "zsh $flags wrote errors with $options"
    for dir in "$prefix/bin" "$home/.local/bin" "$home/.bun/bin" "$home/.kimi-code/bin" "$toolbox" /usr/bin /bin; do
      [[ "$(count_in_path "$output" "$dir")" == 1 ]] || fail "zsh $flags lost or split $dir with $options"
    done
    grep -Fq "gh=$prefix/bin/gh" <<< "$output" || fail "zsh $flags could not find Homebrew commands with $options"
  done
done
rm "$home/.zshenv"

echo 'scenario: non-interactive login shells run mise shims ahead of Homebrew'
mkdir -p "$home/.local/share/mise/shims"
stub "$home/.local/share/mise/shims/node" 'echo node-shim'
stub "$prefix/bin/node" 'exit 1'
output="$(start_zsh -lc '[[ ${LOCAL_PROFILE-} == read && -z ${LOCAL_RC-} ]] && node')" || fail 'zsh -lc failed to run Node using only the login profile'
[[ ! -s "$TEST_ROOT/stderr" ]] || fail 'zsh -lc wrote errors'
[[ "$output" == node-shim ]] || fail 'zsh -lc did not use the Node shim'

echo 'scenario: a terminal opened from a login environment does not repeat PATH entries'
output="$(start_zsh -lic 'zsh -ic "print -r -- PATH=\$PATH"')" || fail 'the nested shell did not start'
[[ ! -s "$TEST_ROOT/stderr" ]] || fail "the nested shell wrote errors: $(head -n 3 "$TEST_ROOT/stderr")"
[[ "$(count_in_path "$output" "$home/.local/bin")" == 1 ]] || fail 'the nested shell does not have ~/.local/bin on PATH once'
[[ "$(count_in_path "$output" "$prefix/bin")" == 1 ]] || fail 'the nested shell does not have Homebrew on PATH once'
[[ -z "$(path_lines "$output" | sort | uniq -d)" ]] || fail 'the nested shell repeats a PATH entry'

echo 'scenario: an explicit Bun installation supplies the executable and its completion'
mkdir -p "$home/custom bun/bin"
stub "$home/custom bun/bin/bun" 'exit 0'
printf '%s\n' 'export BUN_COMPLETION=custom' > "$home/custom bun/_bun"
printf '%s\n' 'export BUN_INSTALL="$HOME/custom bun"' > "$home/.zshenv"
output="$(start_zsh -ic 'print -r -- "${commands[bun]-}:${BUN_COMPLETION-}"')"
[[ "$output" == "$home/custom bun/bin/bun:custom" ]] || fail 'zsh ignored the custom Bun installation'

echo 'scenario: a Mac without Homebrew, mise, Bun or local files still opens a shell'
new_home bare
for flags in -lic -ic; do
  output="$(start_zsh "$flags" "$report")" || fail "zsh $flags did not start on a bare home"
  [[ ! -s "$TEST_ROOT/stderr" ]] || fail "zsh $flags wrote errors on a bare home: $(head -n 3 "$TEST_ROOT/stderr")"
  [[ "$(count_in_path "$output" "$home/.local/bin")" == 1 ]] || fail "zsh $flags does not have ~/.local/bin on PATH once on a bare home"
  grep -q ' bun=: ' <<< "$output" || fail "zsh $flags set up Bun without ~/.bun"
  [[ "$(count_in_path "$output" "$prefix/bin")" == 0 ]] || fail "zsh $flags added a Homebrew that is not installed"
done

echo 'All shell scenarios passed.'
