#!/usr/bin/env bash
set -euo pipefail

unset CDPATH GREP_OPTIONS
SCRIPT_DIR="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" && /bin/pwd -P)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd -P)"
# Bash 3.2 accepts cd "". Stop on mktemp failure before arming cleanup.
scratch="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/devsetup-cli-test.XXXXXX")" || exit 1
TEST_ROOT="$(cd -P -- "${scratch:?}" && /bin/pwd -P)" || exit 1
[[ "$TEST_ROOT" -ef "$scratch" && ! "$TEST_ROOT" -ef . ]] || exit 1
trap 'rm -rf -- "${TEST_ROOT:?}"' EXIT
fail() { echo "test failed: $*" >&2; exit 1; }
devsetup="$REPO_ROOT/devsetup"
bash -n "$devsetup"
# Each scenario states its own settings; nothing leaks in from the caller.
real_chezmoi="${CHEZMOI_BIN:-}"
unset BASH_ENV CHEZMOI_BIN BREW HOMEBREW_PREFIX HOMEBREW_NO_AUTO_UPDATE HOMEBREW_XDG_CONFIG_HOME DEVSETUP_HOME DEVSETUP_BREW_INSTALLER ZDOTDIR
unset GIT_CONFIG_GLOBAL
unset HOMEBREW_BUNDLE_BREW_SKIP HOMEBREW_BUNDLE_CASK_SKIP HOMEBREW_BUNDLE_MAS_SKIP BUN_INSTALL VSCODE_IPC_HOOK_CLI
for inherited in ${!MISE_@} ${!XDG_@}; do unset "$inherited"; done
export HOME="$TEST_ROOT/caller-home"
mkdir "$HOME"
# The system PATH alone, as on a new Mac. It also selects the bash macOS ships.
clean_path='/usr/bin:/bin:/usr/sbin:/sbin'
nowhere="$TEST_ROOT/no-homebrew"
export DEVSETUP_TEST_ARGS="$TEST_ROOT/args"
has_argument() { grep -Fxq -- "$1" "$DEVSETUP_TEST_ARGS"; }
has_apps_file() { grep -Eq '^--file=.*/Brewfile\.apps$' "$DEVSETUP_TEST_ARGS"; }
mode_of() { stat -f '%Lp' "$1"; }

echo 'scenario: help lists the commands and an unknown command fails'
# Output is captured before it is searched: a reader that stops early would
# otherwise fail the writer under pipefail.
output="$("$devsetup" help)"
grep -Fq 'home/dot_config/mise/config.toml' <<< "$output" || fail 'help does not show the runtime version file'
grep -q 'packages check' <<< "$output" || fail 'help does not list packages check'
output="$("$devsetup")"
grep -q '^Usage:' <<< "$output" || fail 'running without a command did not print the usage'
if "$devsetup" frobnicate > /dev/null 2>&1; then fail 'an unknown command was accepted'; fi

echo 'scenario: unsupported apply arguments are rejected before opening the home or state'
argument_home="$TEST_ROOT/argument-home"
mkdir "$argument_home"
# defaults ignores HOME, so redirecting both variables is still another home.
for caller_home in "$HOME" "$argument_home"; do
  if HOME="$caller_home" DEVSETUP_HOME="$argument_home" "$devsetup" macos check > /dev/null 2> "$TEST_ROOT/error"; then
    fail 'macos accepted another home'
  fi
  grep -Fq "macos only supports the current user's home" "$TEST_ROOT/error" || fail 'macos did not stop at the home check'
done
if "$devsetup" macos invalid > /dev/null 2>&1; then fail 'macos accepted an unsupported operation'; fi
if env DEVSETUP_HOME="$argument_home" XDG_STATE_HOME="$TEST_ROOT/argument-state" CHEZMOI_BIN=/usr/bin/true \
    "$devsetup" apply --dry-run > /dev/null 2> "$TEST_ROOT/error"; then
  fail 'apply ignored --dry-run'
fi
grep -Fq './devsetup diff' "$TEST_ROOT/error" || fail 'apply did not explain how to preview'
[[ -z "$(ls -A "$argument_home")" && ! -e "$TEST_ROOT/argument-state" ]] || fail 'invalid apply arguments caused writes'

echo 'scenario: defaults accepts each preference that macos apply writes'
# Write to a scratch file: the real domains belong to the person running this.
preferences="$TEST_ROOT/macos-preferences.plist"
written=0
while IFS='"' read -r _ _ _ key _ type _ value _ expected _; do
  /usr/bin/defaults write "$preferences" "$key" "$type" "$value" > /dev/null 2>&1 || fail "defaults rejected $type $value for $key"
  [[ "$(/usr/bin/defaults read "$preferences" "$key")" == "$expected" ]] || fail "$key does not read back as $expected"
  written=$((written + 1))
done < <(grep -E '^ +\("[^"]+", "[^"]+", "-[a-z]+", "[^"]+", "[^"]+"\),$' "$REPO_ROOT/tooling/scripts/macos.swift")
[[ "$written" -eq 4 ]] || fail 'expected four preferences in macos.swift'

echo 'scenario: a first-Mac snapshot reports the originals for manual recovery'
for snapshot_state in "$argument_home/.local/state" "$TEST_ROOT/custom-state"; do
  snapshot_name="before-apply.20000101-010203.${snapshot_state##*/}"
  snapshot_dir="$snapshot_state/devsetup/backups/$snapshot_name"
  mkdir -p "$snapshot_dir/files"
  echo 'before apply' > "$snapshot_dir/files/.zshrc"
  printf '%s\n' '.zprofile' > "$snapshot_dir/initially-absent.txt"
  echo 'later edit' > "$argument_home/.zshrc"
  if env DEVSETUP_HOME="$argument_home" XDG_STATE_HOME="$snapshot_state" \
      "$devsetup" restore "$snapshot_name" > /dev/null 2> "$TEST_ROOT/error"; then
    fail 'restore reported that it applied a snapshot without an overwrite manifest'
  fi
  grep -Fq "$snapshot_dir/files/" "$TEST_ROOT/error" || fail 'restore omitted the saved originals path'
  [[ "$(cat "$argument_home/.zshrc")" == 'later edit' ]] || fail 'restore overwrote a later edit'
done

# Never drive an editor installed on the Mac running these tests.
export DEVSETUP_APPS_DIR="$TEST_ROOT/System Applications"
export DEVSETUP_TEST_EXTENSIONS="$TEST_ROOT/extensions"
export DEVSETUP_TEST_CODE_LOG="$TEST_ROOT/code.log"
for app in Slack 'Google Chrome' ChatGPT Claude iTerm Docker 'JetBrains Toolbox' WebStorm 'Visual Studio Code'; do
  mkdir -p "$DEVSETUP_APPS_DIR/$app.app/Contents"
  touch "$DEVSETUP_APPS_DIR/$app.app/Contents/Info.plist"
done
vscode="$DEVSETUP_APPS_DIR/Visual Studio Code.app"
launcher="$vscode/Contents/Resources/app/bin/code"
mkdir -p "${launcher%/*}"
awk -F'"' '/^vscode / {print $2}' "$REPO_ROOT/Brewfile.apps" > "$TEST_ROOT/wanted"
cp "$TEST_ROOT/wanted" "$DEVSETUP_TEST_EXTENSIONS"
export DEVSETUP_TEST_CASKS="$TEST_ROOT/casks"
sed '/^vscode /d' "$REPO_ROOT/Brewfile.apps" > "$DEVSETUP_TEST_CASKS"
cat > "$launcher" <<'STUB'
#!/bin/sh
set -eu
# The macOS launcher can delegate to a remote CLI in a remote terminal.
if [ -n "${VSCODE_IPC_HOOK_CLI:-}" ]; then exec code "$@"; fi
echo "$*" >> "$DEVSETUP_TEST_CODE_LOG"
if [ "$1" = --list-extensions ]; then
  [ "$2" = --show-versions ] || exit 1
  [ -z "${DEVSETUP_TEST_LIST_FAIL:-}" ] || exit 1
  sed 's/$/@1.0.0/' "$DEVSETUP_TEST_EXTENSIONS"
  exit 0
fi
[ -z "${DEVSETUP_TEST_EXTENSION_FAIL:-}" ] || exit 1
while [ "$#" -gt 0 ]; do
  [ "$1" = --install-extension ] || exit 1
  echo "$2" >> "$DEVSETUP_TEST_EXTENSIONS"
  shift 2
done
STUB
chmod +x "$launcher"
stub_brew="$TEST_ROOT/stub-brew"
cat > "$stub_brew" <<'STUB'
#!/bin/sh
if [ "$1" = --prefix ]; then echo "${0%/*}/brew-prefix"; exit 0; fi
printf '%s\n' "$@" > "$DEVSETUP_TEST_ARGS"
printf '%s\n' "auto-update=${HOMEBREW_NO_AUTO_UPDATE-unset}" >> "$DEVSETUP_TEST_ARGS"
printf '%s\n' "bin=${PATH%%:*}" >> "$DEVSETUP_TEST_ARGS"
printf '%s\n' "path=$PATH" >> "$DEVSETUP_TEST_ARGS"
printf '%s\n' "skip=${HOMEBREW_BUNDLE_CASK_SKIP:-}" >> "$DEVSETUP_TEST_ARGS"
printf '%s\n' "brew-skip=${HOMEBREW_BUNDLE_BREW_SKIP:-}" >> "$DEVSETUP_TEST_ARGS"
for last do :; done
if [ "${last##*/}" = Brewfile.apps ]; then
  file="${last#--file=}"
  if grep -q '^vscode ' "$file"; then echo 'Bundle could target another editor' >&2; exit 1; fi
  cmp "$DEVSETUP_TEST_CASKS" "$file" || exit 1
  if [ "$2" = install ] && [ -n "${DEVSETUP_TEST_PROVISION_CODE:-}" ]; then
    mv "$DEVSETUP_TEST_PROVISION_CODE" "$DEVSETUP_APPS_DIR/Visual Studio Code.app" || exit 1
  fi
  [ -z "${DEVSETUP_TEST_CASK_FAIL:-}" ] || exit 1
fi
if [ "${last##*/}" = Brewfile.optional ] && [ "$2" = install ] && [ -n "${DEVSETUP_TEST_PROVISION_GHOSTTY:-}" ]; then
  mv "$DEVSETUP_TEST_PROVISION_GHOSTTY" "$DEVSETUP_APPS_DIR/Ghostty.app" || exit 1
fi
if [ -n "${DEVSETUP_TEST_MOVE_RECTANGLE:-}" ]; then
  mv "$DEVSETUP_APPS_DIR/Rectangle.app" "$DEVSETUP_TEST_MOVE_RECTANGLE" || exit 1
fi
if [ "$1" = bundle ] && [ "$2" = install ]; then
  [ -z "${HOMEBREW_BUNDLE_INSTALL_CLEANUP+x}${HOMEBREW_BUNDLE_FORCE_INSTALL_CLEANUP+x}" ] || exit 1
fi
if [ "$1" = --version ]; then echo 'Homebrew test'; fi
STUB
chmod +x "$stub_brew"

echo 'scenario: package commands select the Brewfile and pass --no-upgrade; check disables auto-update'
env PATH="$clean_path" BREW="$stub_brew" HOMEBREW_BUNDLE_BREW_SKIP=bun HOMEBREW_BUNDLE_CASK_SKIP=codex "$devsetup" packages check
for value in bundle check --no-upgrade "--file=$REPO_ROOT/Brewfile" auto-update=1 skip= brew-skip=; do
  has_argument "$value" || fail "packages check did not pass $value"
done
env PATH="$clean_path" BREW="$stub_brew" HOMEBREW_BUNDLE_BREW_SKIP=bun "$devsetup" packages install apps
for value in bundle install --no-upgrade auto-update=unset brew-skip=bun; do
  has_argument "$value" || fail "packages install apps did not pass $value"
done
has_apps_file || fail 'packages install apps used the wrong Brewfile'
grep -Fq "$TEST_ROOT/brew-prefix/bin:$clean_path" "$DEVSETUP_TEST_ARGS" || fail 'Bundle did not get the Homebrew prefix'
if has_argument check; then fail 'packages install ran a check'; fi
app_home="$TEST_ROOT/apps-home"
mkdir -p "$app_home/Applications/WebStorm.app/Contents"
touch "$app_home/Applications/WebStorm.app/Contents/Info.plist"
mv "$DEVSETUP_APPS_DIR/WebStorm.app" "$TEST_ROOT/saved-webstorm"
mv "$launcher" "$launcher.saved"
if env HOME="$app_home" PATH="$clean_path" BREW="$stub_brew" "$devsetup" packages install apps > "$TEST_ROOT/error" 2>&1; then
  fail 'a broken VS Code bundle could send extensions to another editor'
fi
grep -Fq 'missing its code launcher' "$TEST_ROOT/error" || fail 'missing code launcher was not explained'
mv "$launcher.saved" "$launcher"
: > "$DEVSETUP_TEST_CODE_LOG"
env HOME="$app_home" PATH="$clean_path" BREW="$stub_brew" "$devsetup" packages check apps
grep -q '^skip=.* webstorm' "$DEVSETUP_TEST_ARGS" || fail 'did not recognize Toolbox WebStorm'
grep -q '^--list-extensions' "$DEVSETUP_TEST_CODE_LOG" || fail 'the installed VS Code launcher was not used'
mv "$TEST_ROOT/saved-webstorm" "$DEVSETUP_APPS_DIR/WebStorm.app"

echo 'scenario: only the real VS Code launcher may handle extensions, even on the first install'
mkdir "$TEST_ROOT/other-editors"
for tool in code cursor codium code-insiders; do
  printf '%s\n' '#!/bin/sh' 'touch "$DEVSETUP_TEST_CODE_LOG.wrong"' 'exit 1' > "$TEST_ROOT/other-editors/$tool"
  chmod +x "$TEST_ROOT/other-editors/$tool"
done
run_apps() {
  env PATH="$TEST_ROOT/other-editors:$clean_path" VSCODE_IPC_HOOK_CLI="$TEST_ROOT/remote.sock" \
    BREW="$stub_brew" "$devsetup" packages "$1" apps
}
if DEVSETUP_APPS_DIR=. run_apps install > "$TEST_ROOT/error" 2>&1; then fail 'accepted a relative app directory'; fi
mv "$vscode" "$TEST_ROOT/new-editor"
: > "$DEVSETUP_TEST_CODE_LOG"
: > "$DEVSETUP_TEST_EXTENSIONS"
if run_apps check > "$TEST_ROOT/error" 2>&1; then fail 'check accepted an absent editor'; fi
if DEVSETUP_TEST_CASK_FAIL=1 run_apps install > "$TEST_ROOT/error" 2>&1; then fail 'missing editor was ignored'; fi
[[ ! -s "$DEVSETUP_TEST_CODE_LOG" ]] || fail 'looked up extensions before VS Code was available'
DEVSETUP_TEST_PROVISION_CODE="$TEST_ROOT/new-editor" run_apps install || fail 'new VS Code was not discovered'
cmp "$TEST_ROOT/wanted" "$DEVSETUP_TEST_EXTENSIONS" || fail 'new VS Code did not get every extension'
run_apps install || fail 'repeat installation failed'
cmp "$TEST_ROOT/wanted" "$DEVSETUP_TEST_EXTENSIONS" || fail 'repeat install upgraded existing extensions'
sed '1d' "$TEST_ROOT/wanted" > "$DEVSETUP_TEST_EXTENSIONS"
if run_apps check > "$TEST_ROOT/error" 2>&1; then fail 'missing extension was ignored'; fi
grep -Fq "$(head -1 "$TEST_ROOT/wanted")" "$TEST_ROOT/error" || fail 'check did not name the missing extension'
if DEVSETUP_TEST_EXTENSION_FAIL=1 run_apps install > "$TEST_ROOT/error" 2>&1; then fail 'extension failure was lost'; fi
if DEVSETUP_TEST_CASK_FAIL=1 run_apps install > "$TEST_ROOT/error" 2>&1; then fail 'an unrelated cask failure was lost'; fi
run_apps check || fail 'a cask failure prevented a safe extension install'
if DEVSETUP_TEST_LIST_FAIL=1 run_apps install > "$TEST_ROOT/error" 2>&1; then fail 'failed extension query was ignored'; fi
[[ ! -e "$DEVSETUP_TEST_CODE_LOG.wrong" ]] || fail 'an unrelated editor was used'
cp "$TEST_ROOT/wanted" "$DEVSETUP_TEST_EXTENSIONS"

echo 'scenario: an app must exist even when Bundle reports a successful check'
custom_apps="$TEST_ROOT/custom apps"
receipt="$TEST_ROOT/brew-prefix/Caskroom/slack/.metadata"
mkdir -p "$custom_apps" "$receipt"
mv "$DEVSETUP_APPS_DIR/Slack.app" "$custom_apps/"
if run_apps check > "$TEST_ROOT/error" 2>&1; then fail 'a receipt hid a missing app'; fi
grep -Fq 'Slack.app' "$TEST_ROOT/error" || fail 'check did not identify the missing app'
if HOMEBREW_BUNDLE_CASK_SKIP=slack run_apps install > "$TEST_ROOT/error" 2>&1; then
  fail 'an installation opt-out hid a missing required app'
fi
printf '{"explicit":{"appdir":"%s"},"env":{"appdir":"/unused"}}\n' "$custom_apps" > "$receipt/config.json"
run_apps check || fail 'the explicit Homebrew app directory was ignored'
printf '{"env":{"appdir":"%s"}}\n' "$custom_apps" > "$receipt/config.json"
run_apps check || fail 'the Homebrew app directory from the environment was ignored'
mv "$custom_apps/Slack.app" "$DEVSETUP_APPS_DIR/"
echo 'scenario: optional apps are verified independently of cask receipts, including after installation'
for app in Ghostty 'GitHub Desktop' Rectangle; do
  mkdir -p "$DEVSETUP_APPS_DIR/$app.app/Contents"
  touch "$DEVSETUP_APPS_DIR/$app.app/Contents/Info.plist"
done
mv "$DEVSETUP_APPS_DIR/Ghostty.app" "$TEST_ROOT/new-ghostty"
for action in check install; do
  if env PATH="$clean_path" BREW="$stub_brew" "$devsetup" packages "$action" optional > "$TEST_ROOT/error" 2>&1; then
    fail "packages $action optional accepted a missing Ghostty.app"
  fi
  grep -Fqx 'error: missing app bundles: Ghostty.app' "$TEST_ROOT/error" || fail "optional $action missed Ghostty"
done
echo 'scenario: only optional installation honors explicit app opt-outs'
optional_packages() {
  env PATH="$clean_path" BREW="$stub_brew" "$devsetup" packages "$1" optional > "$TEST_ROOT/error" 2>&1
}
HOMEBREW_BUNDLE_CASK_SKIP=ghostty optional_packages install || fail 'install rejected a skipped optional app'
if HOMEBREW_BUNDLE_CASK_SKIP=ghostty optional_packages check; then fail 'an opt-out hid a missing optional app'; fi
if HOMEBREW_BUNDLE_CASK_SKIP=ghostty-beta optional_packages install; then fail 'an unrelated opt-out hid Ghostty'; fi
mkdir -p "$HOME/.homebrew"
echo 'HOMEBREW_BUNDLE_CASK_SKIP+= ghostty' > "$HOME/.homebrew/brew.env"
optional_packages install || fail 'install ignored an optional app opt-out in brew.env'
if optional_packages check; then fail 'brew.env hid a missing optional app'; fi
echo 'HOMEBREW_BUNDLE_CASK_SKIP=github rectangle' > "$HOME/.homebrew/brew.env"
if HOMEBREW_BUNDLE_CASK_SKIP=ghostty optional_packages install; then fail 'a superseded opt-out hid Ghostty'; fi
rm "$HOME/.homebrew/brew.env"

env PATH="$clean_path" BREW="$stub_brew" DEVSETUP_TEST_PROVISION_GHOSTTY="$TEST_ROOT/new-ghostty" \
  "$devsetup" packages install optional 2> /dev/null || fail 'install did not recheck newly installed optional apps'
env PATH="$clean_path" BREW="$stub_brew" "$devsetup" packages check optional 2> /dev/null
has_argument "--file=$REPO_ROOT/Brewfile.optional" || fail 'optional group selected the wrong file'
has_argument 'skip= ghostty github rectangle ' || fail 'did not keep existing optional apps'
if DEVSETUP_TEST_MOVE_RECTANGLE="$TEST_ROOT/moved-rectangle" optional_packages install; then
  fail 'the automatic Bundle skip hid an app that disappeared during installation'
fi
grep -Fqx 'error: missing app bundles: Rectangle.app' "$TEST_ROOT/error" || fail 'install did not recheck a kept app'
mv "$TEST_ROOT/moved-rectangle" "$DEVSETUP_APPS_DIR/Rectangle.app"

echo 'scenario: custom Brewfiles use the command name and reject unmapped app bundles'
custom_repo="$TEST_ROOT/custom packages"
mkdir -p "$custom_repo"
cp "$devsetup" "$custom_repo/"
echo 'brew "neovim"' > "$custom_repo/Brewfile"
mkdir -p "$HOME/.local/bin"
ln -s /usr/bin/true "$HOME/.local/bin/nvim"
env PATH="$clean_path" BREW="$stub_brew" "$custom_repo/devsetup" packages check 2> /dev/null
has_argument 'brew-skip= neovim ' || fail 'neovim did not resolve to nvim'
echo 'cask "example-app"' > "$custom_repo/Brewfile.optional"
: > "$DEVSETUP_TEST_ARGS"
if env PATH="$clean_path" BREW="$stub_brew" "$custom_repo/devsetup" packages install optional > "$TEST_ROOT/error" 2>&1; then
  fail 'an unmapped app cask passed silently'
fi
grep -Fq 'unknown app cask: example-app' "$TEST_ROOT/error" || fail 'missing cask mapping had no diagnostic'
[[ ! -s "$DEVSETUP_TEST_ARGS" ]] || fail 'installed a package before checking the app name'
: > "$DEVSETUP_TEST_ARGS"
if env PATH="$clean_path" BREW="$stub_brew" "$devsetup" packages upgrade > /dev/null 2>&1; then fail 'an unknown package action was accepted'; fi
if env PATH="$clean_path" BREW="$stub_brew" "$devsetup" packages check games > /dev/null 2>&1; then fail 'an unknown package group was accepted'; fi
if env PATH="$clean_path" BREW="$stub_brew" "$devsetup" packages install apps --dry-run > /dev/null 2>&1; then fail 'packages install ignored --dry-run'; fi
[[ ! -s "$DEVSETUP_TEST_ARGS" ]] || fail 'a rejected package command reached brew'
if env PATH="$clean_path" HOMEBREW_PREFIX="$nowhere" "$devsetup" packages check > /dev/null 2> "$TEST_ROOT/error"; then
  fail 'packages check passed without Homebrew'
fi
grep -q 'devsetup bootstrap' "$TEST_ROOT/error" || fail 'a missing Homebrew does not point to bootstrap'

echo 'scenario: installing one package group cannot clean up the rest of the Mac'
for group in base apps optional; do
  env BREW="$stub_brew" HOMEBREW_BUNDLE_INSTALL_CLEANUP=1 HOMEBREW_BUNDLE_FORCE_INSTALL_CLEANUP=1 \
    "$devsetup" packages install "$group" || fail "inherited cleanup reached Bundle for $group"
done
for config in "$HOME/.homebrew" "$TEST_ROOT/brew-prefix/etc/homebrew" "$TEST_ROOT/user config/homebrew"; do
  mkdir -p "$config"
  printf 'HOMEBREW_BUNDLE_FORCE_INSTALL_CLEANUP=1\n' > "$config/brew.env"
  : > "$DEVSETUP_TEST_ARGS"
  (
    if [[ "$config" == "$TEST_ROOT/user config/homebrew" ]]; then export XDG_CONFIG_HOME="$TEST_ROOT/user config"; fi
    if BREW="$stub_brew" "$devsetup" packages install > "$TEST_ROOT/error" 2>&1; then fail "accepted cleanup from $config"; fi
    grep -Fq "$config/brew.env" "$TEST_ROOT/error" || fail 'missing cleanup setting location'
    [[ ! -s "$DEVSETUP_TEST_ARGS" ]] || fail 'unsafe install reached Bundle'
    echo 'HOMEBREW_BUNDLE_INSTALL_CLEANUP=false' > "$config/brew.env"
    BREW="$stub_brew" "$devsetup" packages install || fail 'rejected disabled cleanup'
    echo 'HOMEBREW_BUNDLE_BREW_SKIP+=bun' > "$config/brew.env"
    if BREW="$stub_brew" "$devsetup" packages check > "$TEST_ROOT/error" 2>&1; then fail 'brew.env hid missing tools'; fi
    grep -Fq "$config/brew.env" "$TEST_ROOT/error" || fail 'missing skip setting location'
    BREW="$stub_brew" "$devsetup" packages check apps || fail 'an unrelated skip prevented an app check'
  )
  rm "$config/brew.env"
done

prefix_env="$TEST_ROOT/brew-prefix/etc/homebrew/brew.env"
user_env="$TEST_ROOT/user config/homebrew/brew.env"
printf 'HOMEBREW_XDG_CONFIG_HOME=%s\n' "$TEST_ROOT/user config" > "$prefix_env"
echo 'HOMEBREW_BUNDLE_FORCE_INSTALL_CLEANUP=1' > "$user_env"
if BREW="$stub_brew" "$devsetup" packages install > "$TEST_ROOT/error" 2>&1; then fail 'ignored a redirected brew.env'; fi
grep -Fq "$user_env" "$TEST_ROOT/error" || fail 'missing redirected cleanup setting location'
XDG_CONFIG_HOME="$TEST_ROOT/other" BREW="$stub_brew" "$devsetup" packages install || fail 'XDG_CONFIG_HOME lost precedence'
echo 'HOMEBREW_BUNDLE_CASK_SKIP=slack' > "$user_env"
for action in check install; do
  if HOME="$app_home" BREW="$stub_brew" "$devsetup" packages "$action" apps > "$TEST_ROOT/error" 2>&1; then
    fail "brew.env dropped existing apps during $action"
  fi
  grep -Fq "$user_env" "$TEST_ROOT/error" || fail 'missing redirected skip setting location'
done
echo 'HOMEBREW_BUNDLE_MAS_SKIP=KakaoTalk' > "$user_env"
if BREW="$stub_brew" "$devsetup" packages check optional >/dev/null 2>&1; then fail 'brew.env hid an App Store app'; fi
echo 'HOMEBREW_BUNDLE_CASK_SKIP=co' >> "$prefix_env"
echo 'HOMEBREW_BUNDLE_CASK_SKIP+=dex' > "$user_env"
if BREW="$stub_brew" "$devsetup" packages check >/dev/null 2>&1; then fail 'brew.env hid a missing CLI cask'; fi
rm "$prefix_env" "$user_env"

for setting in 'false\r\n' '0\nHOMEBREW_BUNDLE_FORCE_INSTALL_CLEANUP+=0\n'; do
  printf 'HOMEBREW_BUNDLE_FORCE_INSTALL_CLEANUP=%b' "$setting" > "$HOME/.homebrew/brew.env"
  if BREW="$stub_brew" "$devsetup" packages install >/dev/null 2>&1; then fail 'accepted ambiguous cleanup value'; fi
done
rm "$HOME/.homebrew/brew.env"

echo 'scenario: tools found outside Homebrew are kept unless a person at a terminal asks for another copy'
tool_home="$TEST_ROOT/tools-home"
tool_prefix="$TEST_ROOT/brew-prefix"
mkdir -p "$tool_home/.local/bin" "$tool_home/.bun/bin" "$tool_home/.kimi-code/bin" "$tool_prefix/bin"
for path in .local/bin/claude .local/bin/herdr .local/bin/mise .local/bin/uv .bun/bin/bun .kimi-code/bin/kimi; do
  ln -s /usr/bin/true "$tool_home/$path"
done
# Homebrew has the uv formula. For codex only a formula stands in for the cask.
for tool in uv codex; do
  mkdir -p "$tool_prefix/Cellar/$tool/1/bin"
  ln -s /usr/bin/true "$tool_prefix/Cellar/$tool/1/bin/$tool"
  ln -s "../Cellar/$tool/1/bin/$tool" "$tool_prefix/bin/$tool"
done
# npm can own a command in the prefix. Homebrew then installs the package
# without linking it and fails again on every later run.
ln -s /usr/bin/true "$tool_prefix/bin/eas"
mkdir "$tool_prefix/Cellar/eas-cli"
run_tools() { env PATH="$clean_path" BREW="$stub_brew" DEVSETUP_HOME="$tool_home" "$devsetup" packages "$@"; }
for action in check install; do
  run_tools "$action" < /dev/null 2> "$TEST_ROOT/error" || fail "packages $action failed with existing tools"
  # Homebrew already has uv, and devsetup itself runs the mise Homebrew installs.
  has_argument 'brew-skip= bun eas-cli kimi-code ' && has_argument 'skip= claude-code codex ' || fail "packages $action did not keep the existing tools"
  grep -Fqx 'Existing claude kept: ~/.local/bin/claude' "$TEST_ROOT/error" || fail "packages $action did not name a kept tool"
  grep -Fqx "Existing eas kept: $tool_prefix/bin/eas (remove it before installing the Homebrew package)" "$TEST_ROOT/error" ||
    fail "packages $action did not explain a command that blocks the Homebrew link"
done
run_tools check optional < /dev/null 2> /dev/null || fail 'packages check optional failed with an existing tool'
has_argument 'brew-skip= herdr ' || fail 'packages check optional did not keep the existing tool'

echo 'scenario: package decisions use the same Bun directory and search order as zsh'
custom_bun="$tool_home/custom bun"
mkdir -p "$custom_bun/bin"
for action in check install; do
  HOME="$tool_home" BUN_INSTALL="$custom_bun" run_tools "$action" </dev/null 2> "$TEST_ROOT/error"
  has_argument 'brew-skip= eas-cli kimi-code ' || fail "$action kept an inactive ~/.bun/bin/bun"
done
ln -s /usr/bin/true "$custom_bun/bin/bun"
ln -s /usr/bin/true "$tool_home/.local/bin/bun"
HOME="$tool_home" BUN_INSTALL="$custom_bun" run_tools check 2> "$TEST_ROOT/error"
grep -Fxq 'Existing bun kept: ~/custom bun/bin/bun' "$TEST_ROOT/error" || fail 'Bun should precede ~/.local/bin'
rm "$tool_home/.local/bin/bun"
mv "$tool_home/.bun/bin/bun" "$tool_home/.bun/bin/saved-bun"
HOME="$tool_home" BUN_INSTALL="$custom_bun" run_tools install </dev/null 2> "$TEST_ROOT/error"
has_argument 'brew-skip= bun eas-cli kimi-code ' || fail 'custom Bun was scheduled for duplicate installation'
BUN_INSTALL="$custom_bun" run_tools check 2> "$TEST_ROOT/error"
has_argument 'brew-skip= eas-cli kimi-code ' || fail 'another home inherited the caller Bun directory'
mv "$tool_home/.bun/bin/saved-bun" "$tool_home/.bun/bin/bun"

echo 'HOMEBREW_BUNDLE_BREW_SKIP=jq' > "$HOME/.homebrew/brew.env"
if run_tools install < /dev/null > "$TEST_ROOT/error" 2>&1; then fail 'brew.env dropped existing tools'; fi
grep -Fq "cannot preserve existing apps or tools; check HOMEBREW_BUNDLE_BREW_SKIP in $HOME/.homebrew/brew.env" "$TEST_ROOT/error" ||
  fail 'missing tool skip setting location'
echo 'HOMEBREW_BUNDLE_BREW_SKIP+= jq' > "$HOME/.homebrew/brew.env"
run_tools install < /dev/null 2> /dev/null || fail 'an appended skip prevented the installation'
rm "$HOME/.homebrew/brew.env"
if command -v zsh > /dev/null 2>&1 && zsh -fc 'zmodload zsh/zpty' 2> /dev/null; then
  # A pseudo-terminal stands in for the person: yes to bun, Return for kimi, no to claude.
  cat > "$TEST_ROOT/terminal.zsh" <<'ZSH'
zmodload zsh/zpty || exit 1
devsetup=$1
shift
zpty -b session '"$devsetup" packages install'
# Poll for up to ten seconds. Without text to wait for, read until the command ends.
read_until() {
  local chunk seen=
  repeat 200; do
    if zpty -r session chunk; then
      seen+=$chunk
      print -rn -- "$chunk"
      [[ -z $1 || $seen != *"$1" ]] || return 0
    elif ! zpty -t session; then
      [[ -z $1 ]]
      return
    else
      sleep 0.05
    fi
  done
  return 1
}
for answer in "$@"; do
  read_until '[y/N] ' || exit 1
  zpty -w -n session "$answer"$'\n'
done
read_until ''
ZSH
  env PATH="$clean_path" BREW="$stub_brew" DEVSETUP_HOME="$tool_home" zsh -f "$TEST_ROOT/terminal.zsh" "$devsetup" y '' n \
    > "$TEST_ROOT/terminal.out" 2>&1 || fail 'packages install did not ask about each existing tool'
  # The managed shells search the Kimi directory only after Homebrew.
  for question in 'bun is already installed at ~/.bun/bin/bun and stays first on PATH.' 'kimi is already installed at ~/.kimi-code/bin/kimi.'; do
    grep -Fq "$question Install the Homebrew package too? [y/N]" "$TEST_ROOT/terminal.out" || fail "the prompt did not say: $question"
  done
  has_argument 'brew-skip= eas-cli kimi-code ' && has_argument 'skip= claude-code codex ' || fail 'packages install ignored the answers'
else
  echo 'skip: terminal prompt scenario (zsh with zpty is not available)'
fi
rm -r "$tool_prefix/bin" "$tool_prefix/Cellar"

echo 'scenario: unsupported platforms stop before setup even with Homebrew installed'
platform_bin="$TEST_ROOT/platform-bin"
platform_home="$TEST_ROOT/platform-home"
mkdir "$platform_bin" "$platform_home"
printf '%s\n' '#!/bin/sh' 'echo "$TEST_PLATFORM"' > "$platform_bin/uname"
chmod +x "$platform_bin/uname"
: > "$DEVSETUP_TEST_ARGS"
for platform in 'Darwin x86_64' 'Linux arm64'; do
  for action in bootstrap install; do
    if env PATH="$platform_bin:$clean_path" TEST_PLATFORM="$platform" BREW="$stub_brew" \
        DEVSETUP_HOME="$platform_home" XDG_STATE_HOME="$platform_home/state" \
        "$devsetup" "$action" > /dev/null 2> "$TEST_ROOT/error"; then
      fail "$action accepted $platform"
    fi
    grep -Fq 'Apple Silicon macOS' "$TEST_ROOT/error" || fail "$action did not identify the supported platform"
  done
done
[[ ! -s "$DEVSETUP_TEST_ARGS" && -z "$(ls -A "$platform_home")" ]] || fail 'unsupported platform reached Homebrew or changed home'

echo 'scenario: bootstrap leaves an installed Homebrew alone and installs a missing one'
if [[ "$(uname -s)" == Darwin && "$(uname -m)" == arm64 ]]; then
  output="$(env PATH="$clean_path" BREW="$stub_brew" "$devsetup" bootstrap)"
  grep -q 'already installed' <<< "$output" || fail 'bootstrap did not notice the installed Homebrew'
  new_prefix="$TEST_ROOT/new-prefix"
  cat > "$TEST_ROOT/installed-brew" <<'STUB'
#!/bin/sh
case "$1" in
  shellenv) echo 'export DEVSETUP_TEST_SHELLENV=applied;' ;;
  --version) echo "Homebrew test shellenv=${DEVSETUP_TEST_SHELLENV-missing}" ;;
esac
STUB
  chmod +x "$TEST_ROOT/installed-brew"
  printf '#!/bin/bash\nmkdir -p "%s/bin"\ncp "%s" "%s/bin/brew"\n' "$new_prefix" "$TEST_ROOT/installed-brew" "$new_prefix" > "$TEST_ROOT/installer"
  if env PATH="$clean_path" BREW="$new_prefix/missing" HOMEBREW_PREFIX="$new_prefix" DEVSETUP_BREW_INSTALLER="$TEST_ROOT/installer" "$devsetup" bootstrap > /dev/null 2>&1; then
    fail 'bootstrap accepted a missing BREW override'
  fi
  [[ ! -e "$new_prefix" ]] || fail 'bootstrap ran the installer despite an invalid BREW override'
  output="$(env PATH="$clean_path" HOMEBREW_PREFIX="$new_prefix" DEVSETUP_BREW_INSTALLER="$TEST_ROOT/installer" "$devsetup" bootstrap)" \
    || fail 'bootstrap failed with a working installer'
  [[ -x "$new_prefix/bin/brew" ]] || fail 'bootstrap did not run the installer'
  grep -q 'Homebrew is ready: Homebrew test shellenv=applied' <<< "$output" || fail 'bootstrap did not apply brew shellenv in the same run'
  printf '#!/bin/bash\nexit 0\n' > "$TEST_ROOT/broken-installer"
  if env PATH="$clean_path" HOMEBREW_PREFIX="$nowhere" DEVSETUP_BREW_INSTALLER="$TEST_ROOT/broken-installer" "$devsetup" bootstrap > /dev/null 2>&1; then
    fail 'bootstrap reported success although Homebrew is still missing'
  fi
  for broken in shellenv --version; do
    rm "$new_prefix/bin/brew"
    printf '#!/bin/sh\n[ "$1" != "%s" ]\n' "$broken" > "$TEST_ROOT/installed-brew"
    if env PATH="$clean_path" HOMEBREW_PREFIX="$new_prefix" DEVSETUP_BREW_INSTALLER="$TEST_ROOT/installer" "$devsetup" bootstrap > "$TEST_ROOT/bootstrap.out" 2>&1; then
      fail "bootstrap reported success after brew $broken failed"
    fi
    if env PATH="$clean_path" HOMEBREW_PREFIX="$new_prefix" "$devsetup" bootstrap > "$TEST_ROOT/bootstrap.out" 2>&1; then
      fail "bootstrap accepted an installed brew with a broken $broken"
    fi
  done
  if BREW=/usr/bin/true "$devsetup" bootstrap > /dev/null 2>&1; then fail 'bootstrap accepted empty version output'; fi
else
  echo 'skip: bootstrap installer scenario (Apple Silicon macOS only)'
fi

echo 'scenario: home commands hand chezmoi separate source, home and state paths'
stub_chezmoi="$TEST_ROOT/stub-chezmoi"
cat > "$stub_chezmoi" <<'STUB'
#!/bin/sh
printf '%s\n' "$@" > "$DEVSETUP_TEST_ARGS"
for arg do
  [ "$arg" != --exclude=dirs ] || echo '.zshrc'
done
STUB
chmod +x "$stub_chezmoi"
mkdir "$TEST_ROOT/stub-home"
env PATH="$clean_path" DEVSETUP_HOME="$TEST_ROOT/stub-home" XDG_STATE_HOME="$TEST_ROOT/stub-state" CHEZMOI_BIN="$stub_chezmoi" "$devsetup" diff
state_path="$(awk '$0 == "--persistent-state" { getline; print; exit }' "$DEVSETUP_TEST_ARGS")"
[[ "$state_path" == "$TEST_ROOT/stub-state/devsetup/"*/state.boltdb ]] || fail 'chezmoi state is outside the chosen state directory'
chezmoi_state_dir="${state_path%/*}"
for value in --source "$REPO_ROOT" --destination "$TEST_ROOT/stub-home" \
  /dev/null --config-format toml "$chezmoi_state_dir/cache" --less-interactive --no-tty diff; do
  has_argument "$value" || fail "diff did not pass $value to chezmoi"
done
if has_argument apply; then fail 'diff ran apply'; fi
[[ -z "$(ls -A "$TEST_ROOT/stub-home")" ]] || fail 'diff wrote into the home directory'
if env PATH="$clean_path" DEVSETUP_HOME=relative/home CHEZMOI_BIN="$stub_chezmoi" "$devsetup" status > /dev/null 2>&1; then
  fail 'a relative home directory was accepted'
fi
if env PATH="$clean_path" HOMEBREW_PREFIX="$nowhere" DEVSETUP_HOME="$TEST_ROOT/stub-home" XDG_STATE_HOME="$TEST_ROOT/stub-state" "$devsetup" status > /dev/null 2> "$TEST_ROOT/error"; then
  fail 'status passed without chezmoi'
fi
grep -q 'packages install' "$TEST_ROOT/error" || fail 'a missing chezmoi does not point to packages install'

echo 'scenario: a startup file that ends the shell is reported for the target home'
mkdir "$TEST_ROOT/exit-home"
echo 'exit 71' > "$TEST_ROOT/exit-home/.zshenv"
for action in status diff apply; do
  if env PATH="$clean_path" DEVSETUP_HOME="$TEST_ROOT/exit-home" XDG_STATE_HOME="$TEST_ROOT/stub-state" CHEZMOI_BIN="$stub_chezmoi" \
      "$devsetup" "$action" < /dev/null > /dev/null 2> "$TEST_ROOT/error"; then
    fail "$action accepted a home whose .zshenv ends the shell"
  fi
  grep -Fq 'check its .zshenv' "$TEST_ROOT/error" || fail "$action ended without naming the startup file"
done
[[ "$(ls -A "$TEST_ROOT/exit-home")" == .zshenv ]] || fail 'a failed layout check wrote into the home directory'

echo 'scenario: unfinished output and a wrapped cd in a startup file do not hide the mise layout'
mkdir "$TEST_ROOT/noisy-home"
printf '%s\n' 'print -n title' 'chpwd() { print -n moved }' 'alias cd=missing-command' > "$TEST_ROOT/noisy-home/.zshenv"
env PATH="$clean_path" DEVSETUP_HOME="$TEST_ROOT/noisy-home" XDG_STATE_HOME="$TEST_ROOT/stub-state" CHEZMOI_BIN="$stub_chezmoi" \
  "$devsetup" status < /dev/null > /dev/null 2> "$TEST_ROOT/error" || fail "startup output hid the mise layout: $(cat "$TEST_ROOT/error")"

echo 'scenario: relative invocation and home aliases resolve to the requested directories'
mkdir -p "$TEST_ROOT/physical/inner" "$TEST_ROOT/logical" "$TEST_ROOT/other/checkout"
ln -s ../physical/inner "$TEST_ROOT/logical/link"
ln -s "$REPO_ROOT" "$TEST_ROOT/checkout"
(
  cd "$TEST_ROOT"
  env CDPATH="$TEST_ROOT/other" DEVSETUP_HOME="$TEST_ROOT/logical/link/.." \
    CHEZMOI_BIN="$stub_chezmoi" XDG_STATE_HOME="$TEST_ROOT/stub-state" checkout/devsetup diff
)
has_argument "$TEST_ROOT/physical" || fail 'a symlink followed by .. selected the wrong home'
has_argument "$REPO_ROOT" || fail 'CDPATH changed the checkout directory'
mkdir "$TEST_ROOT/physical"$'\n'
if env DEVSETUP_HOME="$TEST_ROOT/physical"$'\n' CHEZMOI_BIN="$stub_chezmoi" \
    "$devsetup" status > /dev/null 2> "$TEST_ROOT/error"; then
  fail 'a trailing newline selected the adjacent home'
fi
grep -Fq 'safely resolve' "$TEST_ROOT/error" || fail 'an ambiguous home had no diagnostic'

[[ -n "$real_chezmoi" ]] || real_chezmoi="$(command -v chezmoi || true)"
if [[ -z "$real_chezmoi" ]]; then
  echo 'skip: apply, backup and restore scenarios (set CHEZMOI_BIN to an existing chezmoi)'
  exit 0
fi
real_chezmoi="$(command -v "$real_chezmoi")" || fail 'CHEZMOI_BIN is not executable'
run_home() {
  env PATH="$clean_path" HOMEBREW_PREFIX="$nowhere" DEVSETUP_HOME="$home" XDG_STATE_HOME="${test_state_home:-$home/.local/state}" CHEZMOI_BIN="$real_chezmoi" "$devsetup" "$@"
}
keybindings='Library/Application Support/Code/User/keybindings.json'
settings="${keybindings%/*}/settings.json"
managed=(".config/ghostty/themes/Herdr Paper" ".config/ghostty/themes/Herdr Graphite" .zprofile .zshrc .config/devsetup/mobile.zsh .config/ghostty/config.ghostty .config/mise/config.toml .config/git/ignore "$keybindings" "$settings")

echo 'scenario: a permissive umask cannot expose writable startup files'
for mask in 000 077; do
  home="$TEST_ROOT/mask-$mask"
  mkdir "$home"
  (umask "$mask"; run_home apply < /dev/null > /dev/null) || fail "apply failed under umask $mask"
  if [[ "$mask" == 000 ]]; then file_mode=644; dir_mode=755; else file_mode=600; dir_mode=700; fi
  [[ "$(mode_of "$home/.zshrc")" == "$file_mode" && "$(mode_of "$home/.config")" == "$dir_mode" ]] \
    || fail "wrong startup file or directory permissions under umask $mask"
  [[ -z "$(umask "$mask"; run_home status)" ]] || fail "status disagreed with apply under umask $mask"
done

echo "scenario: an empty home is filled once and then has nothing left to change ($("$real_chezmoi" --version | cut -d, -f1))"
home="$TEST_ROOT/empty home"
mkdir "$home"
[[ -n "$(run_home diff)" ]] || fail 'diff is empty for an empty home'
[[ -n "$(run_home status)" ]] || fail 'status is empty for an empty home'
[[ ! -e "$home/.zshrc" ]] || fail 'diff or status wrote a home file'
run_home apply < /dev/null > /dev/null || fail 'apply to an empty home failed'
for path in "${managed[@]}"; do
  [[ -f "$home/$path" && ! -L "$home/$path" ]] || fail "apply did not create $path as a file"
done
cmp -s "$REPO_ROOT/home/dot_zshrc" "$home/.zshrc" || fail '.zshrc differs from its source'
cmp -s "$REPO_ROOT/home/private_Library/private_Application Support/private_Code/User/keybindings.json" "$home/$keybindings" \
  || fail 'a fresh home did not get the VS Code keybinding seed'
cmp -s "$REPO_ROOT/home/private_Library/private_Application Support/private_Code/User/settings.json" "$home/$settings" \
  || fail 'a fresh home did not get the VS Code settings seed'
if command -v jq >/dev/null 2>&1; then
  jq -e '."files.autoSave" == "afterDelay" and ."editor.minimap.enabled" == false and
    ."workbench.iconTheme" == "vscode-icons" and ."terminal.integrated.fontFamily" == "JetBrains Mono" and
    (."editor.fontFamily" | contains("JetBrains Mono"))' "$home/$settings" >/dev/null || fail 'invalid VS Code defaults'
  # Check only the seed in a new home. Existing shortcuts may be JSONC.
  # VS Code evaluates competing shortcuts from the bottom of the file.
  jq -es '
    length == 1 and (.[0] |
      type == "array" and
      all(.[]; (.key | type == "string") and (.command | type == "string")) and
      any(.[]; .key == "ctrl+n" and .command == "explorer.newFile" and .when == "filesExplorerFocus && !inputFocus") and
      any(.[]; .key == "ctrl+shift+n" and .command == "explorer.newFolder" and .when == "filesExplorerFocus && !inputFocus") and
      ([.[] | select((.key | ascii_downcase) == "shift+enter" and
                     (.when == null or .when == "terminalFocus"))] | last |
        .when == "terminalFocus" and
        .command == "workbench.action.terminal.sendSequence" and
        .args.text == "\u001b\r"))
  ' "$home/$keybindings" >/dev/null || fail 'invalid Shift+Enter shortcut for the VS Code terminal'
else
  echo 'skip: VS Code settings and shortcut semantics (jq is not installed)'
fi
# Only home/ is the source: nothing else from the checkout may land in a home.
[[ "$(ls -A "$home" | LC_ALL=C sort | tr '\n' ' ')" == '.config .local .zprofile .zshrc Library ' ]] \
  || fail "apply wrote entries beyond the managed home files: $(ls -A "$home" | tr '\n' ' ')"
[[ -z "$(run_home diff)" && -z "$(run_home status)" ]] || fail 'the second diff is not empty'
output="$(run_home apply < /dev/null)"
grep -q 'already match' <<< "$output" || fail 'the second apply did not report a matching home'
[[ -z "$(run_home backups)" ]] || fail 'apply to an empty home made a backup'
for path in .agents .claude .codex .gemini; do
  [[ ! -e "$home/$path" ]] || fail "apply created $path, which dotagents owns"
done
[[ "$(mode_of "$home/Library")" == 700 && "$(mode_of "$home/Library/Application Support")" == 700 ]] || fail 'Library was not created private'
[[ "$(mode_of "$home/.config/git")" == 700 && "$(mode_of "$home/.config/git/ignore")" == 600 ]] || fail 'the Git ignore file was not created private'

fixture_env=(env -i HOME="$home" XDG_CONFIG_HOME="$home/.config" PATH="$clean_path")

echo 'scenario: Git ignores machine-local settings and keeps shared settings visible'
git_repo="$TEST_ROOT/git-repo"
fixture_git() { "${fixture_env[@]}" GIT_CONFIG_NOSYSTEM=1 git -C "$git_repo" "$@"; }
mkdir "$git_repo"
fixture_git init -q
for path in nested/.claude/settings.local.json nested/mise.local.toml; do
  fixture_git check-ignore -q -- "$path" || fail "Git did not ignore $path"
done
for path in nested/.claude/settings.json nested/mise.toml; do
  if fixture_git check-ignore -q -- "$path"; then fail "Git ignored shared settings at $path"; fi
done

ghostty="$(command -v ghostty || true)"
[[ -n "$ghostty" ]] || ghostty=/Applications/Ghostty.app/Contents/MacOS/ghostty
if [[ -x "$ghostty" ]]; then
  echo 'scenario: Ghostty loads the theme, font and terminal shortcuts'
  # Core Foundation uses this override when Ghostty checks Application Support.
  "${fixture_env[@]}" CFFIXED_USER_HOME="$home" "$ghostty" +validate-config
  "${fixture_env[@]}" CFFIXED_USER_HOME="$home" "$ghostty" +show-config --no-pager > "$TEST_ROOT/ghostty.conf"
  grep -Fxq 'font-size = 14' "$TEST_ROOT/ghostty.conf" || fail 'unexpected Ghostty font size'
  grep -Eq '^background = #(ffffff|17191d)$' "$TEST_ROOT/ghostty.conf" || fail 'Ghostty did not resolve a Herdr palette'
  grep -Fxq 'theme = light:Herdr Paper,dark:Herdr Graphite' "$TEST_ROOT/ghostty.conf" || fail 'Ghostty did not load the configured theme'
  grep -Fxq 'font-family = JetBrains Mono' "$TEST_ROOT/ghostty.conf" || fail 'Ghostty did not load JetBrains Mono'
  "${fixture_env[@]}" CFFIXED_USER_HOME="$home" "$ghostty" +list-keybinds > "$TEST_ROOT/ghostty.keys"
  grep -Fxq 'keybind = shift+enter=csi:13;2u' "$TEST_ROOT/ghostty.keys" || fail 'Ghostty lost Shift+Enter'
  grep -Fxq 'keybind = super+v=paste_from_clipboard' "$TEST_ROOT/ghostty.keys" || fail 'Ghostty lost Command+V'
else
  echo 'skip: Ghostty configuration (Ghostty is not installed)'
fi

echo 'scenario: existing files survive a skip, are backed up before an overwrite and come back on restore'
home="$TEST_ROOT/existing home"
mkdir -p "$home/.config/git" "$home/Library/Application Support"
mkdir -p "$home/${keybindings%/*}"
printf '%s\n' '// My VS Code shortcuts' '[{"key":"ctrl+k","command":"editor.action.commentLine"},]' > "$TEST_ROOT/custom-keybindings"
cp "$TEST_ROOT/custom-keybindings" "$home/$keybindings"
chmod 600 "$home/$keybindings"
chmod 700 "$home/.config" "$home/.config/git" "$home/Library" "$home/Library/Application Support"
printf '%s\n' 'export EXISTING=kept' > "$home/.zshrc"
chmod 600 "$home/.zshrc"
xattr -w devsetup.test old "$home/.zshrc"
printf '%s\n' '# my own ignore rules' > "$home/.config/git/ignore"
chmod 600 "$home/.config/git/ignore"
printf '%s\n' '# linked profile' > "$home/profile-source"
ln -s profile-source "$home/.zprofile"
cp -p "$home/.zshrc" "$TEST_ROOT/zshrc-before"

# One answer per existing file that chezmoi has never written.
printf 'skip\nskip\nskip\n' | run_home apply > "$TEST_ROOT/apply.out" 2>&1 || fail "apply with skipped conflicts failed: $(tail -n 2 "$TEST_ROOT/apply.out")"
cmp -s "$TEST_ROOT/zshrc-before" "$home/.zshrc" || fail 'skip changed the existing .zshrc'
[[ "$(mode_of "$home/.zshrc")" == 600 ]] || fail 'skip changed the mode of .zshrc'
[[ -L "$home/.zprofile" && "$(readlink "$home/.zprofile")" == profile-source ]] || fail 'skip replaced the linked .zprofile'
[[ "$(cat "$home/.config/git/ignore")" == '# my own ignore rules' ]] || fail 'skip changed the existing Git ignore file'
[[ -f "$home/.config/ghostty/config.ghostty" && -f "$home/.config/mise/config.toml" ]] || fail 'skipping conflicts kept apply from adding new files'
[[ -z "$(run_home backups)" ]] || fail 'apply published an undo backup containing only skipped files'

# Exercise restore of changed files alongside a newly added file.
rm "$home/.config/ghostty/config.ghostty"
printf 'all-overwrite\n' | run_home apply > "$TEST_ROOT/apply.out" 2>&1 || fail "apply with overwrite failed: $(tail -n 2 "$TEST_ROOT/apply.out")"
cmp -s "$REPO_ROOT/home/dot_zshrc" "$home/.zshrc" || fail 'overwrite did not install the managed .zshrc'
cmp -s "$TEST_ROOT/custom-keybindings" "$home/$keybindings" || fail 'apply replaced existing VS Code shortcuts'
[[ "$(mode_of "$home/$keybindings")" == 600 ]] || fail 'apply changed the VS Code shortcuts mode'
[[ ! -L "$home/.zprofile" ]] || fail 'overwrite left the linked .zprofile'
[[ -z "$(run_home status)" ]] || fail 'status is not empty after overwriting'
[[ "$(mode_of "$home/Library")" == 700 && "$(mode_of "$home/.config")" == 700 && "$(mode_of "$home/.config/git")" == 700 ]] || fail 'apply loosened a private directory'
backup_name="$(run_home backups)"
[[ -n "$backup_name" && "$backup_name" != *$'\n'* ]] || fail 'the overwrite did not record exactly one backup'
backup_dir="$(find "$home/.local/state/devsetup" -name "$backup_name" -type d)"
[[ "$(mode_of "$backup_dir")" == 700 ]] || fail 'the backup directory is readable by others'

echo 'scenario: restore preserves files and dangling links edited after apply'
echo 'edited after apply' > "$home/.zshrc"
chmod 640 "$home/.zshrc"
rm "$home/.zprofile"
ln -s 'missing new profile' "$home/.zprofile"
run_home restore > "$TEST_ROOT/restore.out" || fail 'restore of the latest backup failed'
recovery="$(sed -n 's/^Pre-restore files: //p' "$TEST_ROOT/restore.out")"
[[ -d "$recovery" && "$(mode_of "$recovery")" == 700 ]] || fail 'restore did not report a private recovery directory'
[[ "$(cat "$recovery/.zshrc")" == 'edited after apply' && "$(mode_of "$recovery/.zshrc")" == 640 ]] || fail 'restore lost the later edit or its permissions'
[[ -L "$recovery/.zprofile" && "$(readlink "$recovery/.zprofile")" == 'missing new profile' ]] || fail 'restore lost the changed link'
cmp -s "$TEST_ROOT/zshrc-before" "$home/.zshrc" || fail 'restore did not bring back the content of .zshrc'
[[ "$(mode_of "$home/.zshrc")" == 600 ]] || fail 'restore did not bring back the mode of .zshrc'
[[ -L "$home/.zprofile" && "$(readlink "$home/.zprofile")" == profile-source ]] || fail 'restore did not bring back the linked .zprofile'
[[ "$(cat "$home/.config/git/ignore")" == '# my own ignore rules' ]] || fail 'restore did not bring back the Git ignore file'
grep -q '^restored: .zshrc$' "$TEST_ROOT/restore.out" || fail 'restore did not list .zshrc'
output="$(run_home restore "$backup_name")"
[[ "$output" != *'Pre-restore files:'* ]] || fail 'repeat restore made a redundant recovery directory'
grep -Fxq 'left in place (added by apply): .config/ghostty/config.ghostty' <<< "$output" || fail 'restore did not name the files apply added'
[[ -f "$home/.config/ghostty/config.ghostty" ]] || fail 'restore removed a file apply added'
if run_home restore ../backups > /dev/null 2>&1; then fail 'restore accepted a path'; fi
if run_home restore 19700101-000000 > /dev/null 2>&1; then fail 'restore accepted an unknown backup'; fi

echo 'scenario: restore preserves metadata-only edits and puts back the saved attributes'
xattr -w devsetup.test new "$home/.zshrc"
chmod +a 'everyone allow readattr' "$home/.config/git/ignore"
touch -ht 200001020304.05 "$home/.zprofile"
edited_time="$(stat -f '%Fm' "$home/.zprofile")"
output="$(run_home restore "$backup_name")"
recovery="$(sed -n 's/^Pre-restore files: //p' <<< "$output")"
[[ -d "$recovery" ]] || fail 'restore skipped metadata-only edits'
[[ "$(xattr -p devsetup.test "$recovery/.zshrc")" == new && "$(xattr -p devsetup.test "$home/.zshrc")" == old ]] || fail 'restore lost a file xattr'
saved_acl="$(ls -den "$recovery/.config/git/ignore")"
restored_acl="$(ls -den "$home/.config/git/ignore")"
[[ "$saved_acl" == *'allow readattr'* ]] || fail 'restore discarded the edited ACL'
[[ "$restored_acl" != *'allow readattr'* ]] || fail 'restore kept the edited ACL'
[[ "$(stat -f '%Fm' "$recovery/.zprofile")" == "$edited_time" &&
   "$(stat -f '%Fm' "$home/.zprofile")" == "$(stat -f '%Fm' "$backup_dir/files/.zprofile")" ]] || fail 'restore lost a link modification time'

echo 'scenario: interrupted snapshots are visible and cannot be mistaken for the latest undo'
pending="$(dirname "$backup_dir")/.pending.crash"
mkdir -p "$pending/files"
echo 'interrupted original' > "$pending/files/.zshrc"
echo 'partially applied' > "$home/.zshrc"
output="$(run_home backups 2> "$TEST_ROOT/error")"
[[ "$output" == "$backup_name" ]] || fail 'interrupted snapshots changed the completed backup list'
grep -Fq "$pending/files/" "$TEST_ROOT/error" || fail 'backups omitted the interrupted recovery path'
if run_home restore > /dev/null 2> "$TEST_ROOT/error"; then fail 'restore selected an older backup after an interruption'; fi
grep -Fq "$pending/files/" "$TEST_ROOT/error" || fail 'restore omitted the interrupted recovery path'
[[ "$(cat "$home/.zshrc")" == 'partially applied' ]] || fail 'default restore changed the home after an interruption'
run_home restore "$backup_name" > /dev/null
cmp -s "$TEST_ROOT/zshrc-before" "$home/.zshrc" || fail 'explicit restore could not select a completed backup'

# A concurrent writer holds the same lock throughout its conflict prompts.
state_root="$(dirname "$(dirname "$backup_dir")")"
env PATH="$clean_path" DEVSETUP_HOME="$home" XDG_STATE_HOME="$home/.local/state" \
  /usr/bin/perl -MFcntl=:flock -e '
    open my $lock, ">>", shift or die $!;
    flock($lock, LOCK_EX | LOCK_NB) or die $!;
    system(@ARGV);
    exit($? >> 8);
  ' "$state_root/home.lock" "$devsetup" backups > "$TEST_ROOT/list" 2> "$TEST_ROOT/error"
[[ "$(cat "$TEST_ROOT/list")" == "$backup_name" && ! -s "$TEST_ROOT/error" ]] || fail 'backups reported a live snapshot as interrupted'

echo 'scenario: restore leaves later edits to skipped files alone'
home="$TEST_ROOT/mixed"
mkdir -p "$home/.config/ghostty"
echo 'original ghostty' > "$home/.config/ghostty/config.ghostty"
echo 'original zshrc' > "$home/.zshrc"
# Probing the layout must leave both answers for the conflict prompts.
echo 'read -r unused || true' > "$home/.zshenv"
printf 'skip\noverwrite\n' | run_home apply > "$TEST_ROOT/apply.out" 2>&1 || fail 'mixed skip and overwrite failed'
[[ "$(cat "$home/.config/ghostty/config.ghostty")" == 'original ghostty' ]] || fail 'apply changed a skipped file'
cmp -s "$REPO_ROOT/home/dot_zshrc" "$home/.zshrc" || fail 'apply missed the accepted change'
echo 'edit after skip' > "$home/.config/ghostty/config.ghostty"
run_home restore > /dev/null
[[ "$(cat "$home/.config/ghostty/config.ghostty")" == 'edit after skip' ]] || fail 'restore erased a later edit to the skipped file'
[[ "$(cat "$home/.zshrc")" == 'original zshrc' ]] || fail 'restore missed the overwritten file'

echo 'scenario: a partial apply can undo the files it changed before an unanswered prompt'
if printf 'overwrite\n' | run_home apply > "$TEST_ROOT/apply.out" 2>&1; then
  fail 'apply accepted an unanswered second conflict'
fi
cmp -s "$REPO_ROOT/home/dot_config/ghostty/config.ghostty" "$home/.config/ghostty/config.ghostty" || fail 'partial apply missed its accepted change'
echo 'untouched after partial apply' > "$home/.zshrc"
run_home restore > /dev/null
[[ "$(cat "$home/.config/ghostty/config.ghostty")" == 'edit after skip' ]] || fail 'partial apply lost the original file'
[[ "$(cat "$home/.zshrc")" == 'untouched after partial apply' ]] || fail 'restore changed the unanswered file'

echo 'scenario: restore preserves inherited and link ACLs without granting new access'
(
  home="$TEST_ROOT/acl home"
  mkdir "$home"
  chmod +a 'everyone allow read,readattr,file_inherit,directory_inherit' "$home"
  mkdir -p "$home/.config/ghostty"
  echo private > "$home/.config/ghostty/config.ghostty"
  chmod -N "$home/.config/ghostty/config.ghostty"
  chmod 600 "$home/.config/ghostty/config.ghostty"
  echo original > "$home/.zshrc"
  chmod +a 'group:staff deny execute' "$home/.zshrc"
  ln -s 'missing profile' "$home/.zprofile"
  chmod -h +a 'everyone allow readattr' "$home/.zprofile"
  acl_of() { LC_ALL=C /bin/ls -bden "$1" | tail -n +2; }
  file_acl="$(acl_of "$home/.zshrc")"
  link_acl="$(acl_of "$home/.zprofile")"
  [[ "$file_acl" == *'inherited allow'* && -n "$link_acl" ]] || fail 'ACL fixture is incomplete'
  printf 'all-overwrite\n' | run_home apply > "$TEST_ROOT/apply.out" 2>&1 || fail 'could not back up home ACLs'
  manifest="$(find "$home/.local/state" -name manifest.tsv)"
  [[ -f "$manifest" && "$(acl_of "${manifest%/*}/files/.zshrc")" == "$file_acl" ]] || fail 'backup dropped inherited permissions'
  chmod +a 'group:staff allow writeattr' "$home/.zshrc"
  edited_acl="$(acl_of "$home/.zshrc")"
  output="$(run_home restore)"
  recovery="$(sed -n 's/^Pre-restore files: //p' <<< "$output")"
  [[ "$(acl_of "$recovery/.zshrc")" == "$edited_acl" ]] || fail 'recovery lost the edited ACL'
  [[ "$(acl_of "$home/.zshrc")" == "$file_acl" ]] || fail 'restore changed the original ACL'
  [[ "$(acl_of "$home/.zprofile")" == "$link_acl" && "$(readlink "$home/.zprofile")" == 'missing profile' ]] || fail 'restore changed the link or its ACL'
  [[ -z "$(acl_of "$home/.config/ghostty/config.ghostty")" && "$(cat "$home/.config/ghostty/config.ghostty")" == private ]] || fail 'restore granted access to a private file'
  output="$(run_home restore)"
  [[ "$output" != *'Pre-restore files:'* ]] || fail 'restored ACLs did not match the backup'
)

echo 'scenario: files protected by a lock or ACL can be skipped without leaving a pending backup'
(
  home="$TEST_ROOT/locked"
  mkdir "$home"
  echo 'locked' > "$home/.zshrc"
  echo 'protected' > "$home/.zprofile"
  trap 'chflags -R nouchg "$home"; chmod -RN "$home"' EXIT
  chflags uchg "$home/.zshrc"
  chmod +a 'everyone deny delete' "$home/.zprofile"
  printf 'skip\nskip\n' | run_home apply > "$TEST_ROOT/apply.out" 2>&1 || fail 'could not skip protected files'
  [[ "$(cat "$home/.zshrc")" == locked && "$(stat -f %Sf "$home/.zshrc")" == *uchg* ]] || fail 'skip changed the locked original'
  [[ "$(cat "$home/.zprofile")" == protected && "$(ls -den "$home/.zprofile")" == *'deny delete'* ]] || fail 'skip changed the ACL-protected original'
  output="$(run_home backups 2>&1)"
  [[ -z "$output" ]] || fail 'skip left a backup for a protected file'
)

echo 'scenario: edits, interrupts and directory swaps during a copy stop the next write'
mkdir "$TEST_ROOT/apply-bin"
cat > "$TEST_ROOT/apply-bin/cp" <<'STUB'
#!/bin/sh
set -eu
/bin/cp "$@"
case "${3:-$2}" in
  */.pending.*/files/.zprofile)
    # Only intervene on the accepted overwrite, after the conflict probe.
    marker="$DEVSETUP_HOME/first-copy"
    if [ ! -e "$marker" ]; then touch "$marker"; exit 0; fi
    case "$DEVSETUP_TEST_RACE" in
      edit) echo saved > "$DEVSETUP_HOME/.zprofile" ;;
      interrupt) kill -TERM "$PPID" ;;
      partial) printf 'orig' > "$3"; exit 1 ;;
    esac ;;
  .devsetup-vscode.*/seed)
    if [ "$DEVSETUP_TEST_RACE" = seed ]; then
      parent="$DEVSETUP_HOME/Library/Application Support/Code/User"
      mv "$parent" "$DEVSETUP_HOME/moved-user"
      mkdir "$parent"
    fi ;;
esac
STUB
chmod +x "$TEST_ROOT/apply-bin/cp"
for race in edit interrupt partial seed; do
  home="$TEST_ROOT/copy-$race"
  mkdir -p "$home/.config/ghostty"
  echo original > "$home/.config/ghostty/config.ghostty"
  [[ "$race" == seed ]] || echo original > "$home/.zprofile"
  code=0
  printf 'all-overwrite\n' | env PATH="$TEST_ROOT/apply-bin:$clean_path" DEVSETUP_TEST_RACE="$race" DEVSETUP_HOME="$home" \
    XDG_STATE_HOME="$home/.local/state" CHEZMOI_BIN="$real_chezmoi" "$devsetup" apply > "$TEST_ROOT/apply.out" 2>&1 || code=$?
  [[ "$code" -ne 0 && ! -e "$home/$keybindings" ]] || fail "apply continued after $race"
  case "$race" in
    edit) [[ "$(cat "$home/.zprofile")" == saved ]] || fail 'apply erased an edit during backup' ;;
    interrupt) [[ "$code" == 143 && "$(cat "$home/.zprofile")" == original ]] || fail 'apply wrote after TERM' ;;
    partial) [[ "$(cat "$home/.zprofile")" == original ]] || fail 'apply wrote after a short copy' ;;
    seed) [[ -d "$home/moved-user" && ! -e "$home/moved-user/keybindings.json" ]] || fail 'apply seeded a moved directory' ;;
  esac
  [[ -z "$(find "$home/.local/state" -name .zprofile)" ]] || fail "apply kept an unused snapshot after $race"
  run_home restore > /dev/null
  [[ "$(cat "$home/.config/ghostty/config.ghostty")" == original ]] || fail "apply lost the earlier overwrite after $race"
done

echo 'scenario: TERM ends a blocked conflict prompt and publishes earlier changes'
(
  home="$TEST_ROOT/prompt-interrupt"
  mkdir -p "$home/.config/ghostty"
  echo original > "$home/.config/ghostty/config.ghostty"
  echo profile > "$home/.zprofile"
  mkfifo "$TEST_ROOT/answers"
  exec 7<>"$TEST_ROOT/answers"
  env PATH="$clean_path" DEVSETUP_HOME="$home" CHEZMOI_BIN="$real_chezmoi" \
    "$devsetup" apply <&7 7>&- > "$TEST_ROOT/prompt.out" 2>&1 &
  writer=$!
  printf 'overwrite\n' >&7
  for ((attempt=0; attempt<200; attempt++)); do
    grep -Fq '.zprofile differs' "$TEST_ROOT/prompt.out" && break
    sleep 0.05
  done
  kill -TERM "$writer"
  # Keep the input open. A trap that resumes read would otherwise see EOF.
  for ((attempt=0; attempt<100; attempt++)); do
    kill -0 "$writer" 2>/dev/null || break
    sleep 0.05
  done
  exec 7>&-
  code=0
  wait "$writer" || code=$?
  [[ "$attempt" -lt 100 && "$code" == 143 ]] || fail 'TERM did not interrupt the pending read'
  [[ "$(cat "$home/.zprofile")" == profile ]] || fail 'apply wrote after the interrupted prompt'
  run_home restore > /dev/null
  [[ "$(cat "$home/.config/ghostty/config.ghostty")" == original ]] || fail 'lost the earlier overwrite on TERM'
)

echo 'scenario: an apply error after writing still preserves the original'
home="$TEST_ROOT/write-error"
mkdir "$home"
echo 'original profile' > "$home/.zprofile"
cat > "$TEST_ROOT/fail-after-write" <<'STUB'
#!/bin/sh
"$DEVSETUP_TEST_CHEZMOI" "$@" || exit
for arg do
  [ "$arg" != apply ] || applying=1
  last=$arg
done
if [ "${applying:-}" = 1 ] && [ "${last##*/}" = .zprofile ]; then
  echo 'simulated error after writing' >&2
  exit 1
fi
STUB
chmod +x "$TEST_ROOT/fail-after-write"
if printf 'overwrite\n' | env DEVSETUP_HOME="$home" XDG_STATE_HOME="$home/.local/state" \
    CHEZMOI_BIN="$TEST_ROOT/fail-after-write" DEVSETUP_TEST_CHEZMOI="$real_chezmoi" \
    "$devsetup" apply > "$TEST_ROOT/apply.out" 2>&1; then fail 'apply ignored the failure after a write'; fi
cmp -s "$REPO_ROOT/home/dot_zprofile" "$home/.zprofile" || fail 'fixture failed to write the profile'
run_home restore > /dev/null
[[ "$(cat "$home/.zprofile")" == 'original profile' ]] || fail 'restore lost the original after a write error'

echo 'scenario: a silent error after writing is not a conflict'
cat > "$TEST_ROOT/silent-error" <<'STUB'
#!/bin/sh
for arg do
  [ "$arg" != apply ] || applying=1
  last=$arg
done
if [ "${applying:-}" = 1 ] && [ "${last##*/}" = .zprofile ]; then
  echo 'partial write' > "$last"
  exit 1
fi
exec "$DEVSETUP_TEST_CHEZMOI" "$@"
STUB
chmod +x "$TEST_ROOT/silent-error"
echo 'latest profile' > "$home/.zprofile"
if printf 'skip\n' | env DEVSETUP_HOME="$home" XDG_STATE_HOME="$home/.local/state" \
    CHEZMOI_BIN="$TEST_ROOT/silent-error" DEVSETUP_TEST_CHEZMOI="$real_chezmoi" \
    "$devsetup" apply > "$TEST_ROOT/apply.out" 2>&1; then fail 'apply treated a failed write as a skip'; fi
grep -Fq 'chezmoi apply failed for .zprofile' "$TEST_ROOT/apply.out" || fail 'missing error for a silent write failure'
run_home restore > /dev/null
[[ "$(cat "$home/.zprofile")" == 'latest profile' ]] || fail 'silent failure discarded the original'

echo 'scenario: apply preserves a directory occupying a managed file path'
home="$TEST_ROOT/leaf-directory"
mkdir -p "$home/.zshrc/nested"
echo 'original' > "$home/.zshrc/nested/config"
if printf 'all-overwrite\n' | run_home apply > "$TEST_ROOT/apply.out" 2>&1; then
  fail 'apply accepted a directory where .zshrc should be a file'
fi
[[ "$(cat "$home/.zshrc/nested/config")" == original ]] || fail 'apply removed the contents of a conflicting directory'

echo 'scenario: apply and restore refuse to write through a symlinked parent'
home="$TEST_ROOT/parent-link"
outside="$TEST_ROOT/separate-config"
mkdir -p "$home" "$outside/git"
echo 'external ignore' > "$outside/git/ignore"
ln -s "$outside" "$home/.config"
if printf 'all-overwrite\n' | run_home apply > "$TEST_ROOT/apply.out" 2>&1; then
  fail 'apply accepted a symlink in the managed parent path'
fi
[[ -L "$home/.config" && "$(cat "$outside/git/ignore")" == 'external ignore' ]] || fail 'apply changed the linked configuration'
[[ -z "$(run_home backups)" ]] || fail 'apply published an incomplete backup for a linked parent'
rm "$home/.config"
mkdir -p "$home/.config/git"
echo 'local ignore' > "$home/.config/git/ignore"
printf 'all-overwrite\n' | run_home apply > "$TEST_ROOT/apply.out" 2>&1 || fail 'apply did not back up the existing ignore file'
mv "$home/.config" "$home/saved-config"
ln -s "$outside" "$home/.config"
if run_home restore > "$TEST_ROOT/restore.out" 2>&1; then fail 'restore accepted a symlinked parent'; fi
[[ -L "$home/.config" && "$(cat "$outside/git/ignore")" == 'external ignore' ]] || fail 'restore wrote through the parent link'

echo 'scenario: two destination homes can safely share XDG_STATE_HOME'
test_state_home="$TEST_ROOT/shared-state"
mkdir "$test_state_home"
chmod +a 'everyone allow read,readattr,search,file_inherit,directory_inherit' "$test_state_home"
for label in alpha beta; do
  home="$TEST_ROOT/$label"
  mkdir "$home"
  echo "$label original" > "$home/.zshrc"
  [[ -z "$(run_home backups)" ]] || fail 'backups listed a backup from another destination'
  printf 'all-overwrite\n' | run_home apply > "$TEST_ROOT/apply.out" 2>&1 || fail 'apply failed with a shared XDG state directory'
done
if [[ "$TEST_ROOT/ALPHA" -ef "$TEST_ROOT/alpha" ]]; then
  home="$TEST_ROOT/ALPHA"
  [[ -n "$(run_home backups)" ]] || fail 'changing the spelling of the same home hid its backup'
fi
for label in alpha beta; do
  home="$TEST_ROOT/$label"
  run_home restore > /dev/null
  [[ "$(cat "$home/.zshrc")" == "$label original" ]] || fail 'restore used a backup from another destination'
done
permissions="$(find "$test_state_home" \( -path '*/backups/*' -o -name 'before-restore.*' -o -name .zshrc \) -exec ls -bden {} +)"
[[ -n "$permissions" && "$permissions" != *'inherited allow'* ]] || fail 'a shared ACL exposed a private snapshot'
[[ "$(ls -bden "$test_state_home")" == *file_inherit* ]] || fail 'apply changed the shared state ACL'
unset test_state_home

echo 'scenario: default restore selects the latest completed backup across time zones'
home="$TEST_ROOT/travel"
mkdir "$home"
echo first > "$home/.zprofile"
printf 'overwrite\n' | TZ=Asia/Seoul run_home apply > "$TEST_ROOT/apply.out" 2>&1 || fail 'first apply failed'
first="$(run_home backups)"
echo second > "$home/.zprofile"
printf 'overwrite\n' | TZ=America/Los_Angeles run_home apply > "$TEST_ROOT/apply.out" 2>&1 || fail 'second apply failed'
second="$(sed -n 's/^Undo with: .\/devsetup restore //p' "$TEST_ROOT/apply.out")"
travel_backups="$(find "$home/.local/state" -name backups -type d)"
mkdir "$travel_backups/unrelated"
cp -R "$travel_backups/$first" "$travel_backups/$first copy"
touch "$travel_backups/$first/manifest.tsv"
[[ -n "$second" && "$(run_home backups)" == "$first"$'\n'"$second" ]] || fail 'backup list is not in creation order'
run_home restore > /dev/null
[[ "$(cat "$home/.zprofile")" == second ]] || fail 'restore selected an older backup after a time zone change'

echo 'scenario: a missing manifest cannot silently select an older backup'
mv "$travel_backups/$second/manifest.tsv" "$travel_backups/$second/saved.tsv"
output="$(run_home backups 2> "$TEST_ROOT/error")"
[[ "$output" == "$first" ]] || fail 'backups listed an incomplete or copied backup'
grep -Fq "$travel_backups/$second" "$TEST_ROOT/error" || fail 'backups did not report the missing manifest'
if run_home restore > /dev/null 2>&1; then fail 'restore fell back to an older backup'; fi
[[ "$(cat "$home/.zprofile")" == second ]] || fail 'restore replaced a file despite an incomplete backup'
run_home restore "$first copy" > /dev/null
[[ "$(cat "$home/.zprofile")" == first ]] || fail 'explicit restore could not select a renamed backup'
mv "$travel_backups/$second/saved.tsv" "$travel_backups/$second/manifest.tsv"

echo 'scenario: a valid manifest cannot hide a missing or mismatched original'
snapshot="$travel_backups/20260101-010101"
mkdir -p "$snapshot/files/subdir"
printf 'file\t0600\tsubdir/original\nlink\t-\tshortcut\ndir\t755\tother\nnew\t-\tadded\n' > "$snapshot/manifest.tsv"
saved="$snapshot/files/subdir/original"
for defect in missing-file wrong-mode missing-link changed-type; do
  case "$defect" in
    missing-file) ;;
    wrong-mode) echo original > "$saved"; chmod 644 "$saved" ;;
    missing-link) chmod 600 "$saved" ;;
    changed-type) echo replaced > "$snapshot/files/shortcut" ;;
  esac
  output="$(run_home backups 2> "$TEST_ROOT/error")"
  [[ "$output" == "$first"$'\n'"$second" ]] || fail "backups listed a damaged snapshot ($defect)"
  grep -Fq "Incomplete backup: inspect $snapshot" "$TEST_ROOT/error" || fail "no warning for $defect"
  if run_home restore > /dev/null 2>&1; then fail "restore ignored $defect"; fi
  [[ "$(cat "$home/.zprofile")" == first ]] || fail "restore fell back to a different snapshot ($defect)"
done
mv "$snapshot/files/shortcut" "$snapshot/replaced"
ln -s missing-target "$snapshot/files/shortcut"
run_home backups | grep -Fx '20260101-010101' >/dev/null || fail 'a saved dangling link is a complete original'
mv "$snapshot" "$TEST_ROOT/checked-snapshot"

echo 'scenario: an editor saves while restore prepares the replacement'
mkdir "$TEST_ROOT/restore-bin"
cat > "$TEST_ROOT/restore-bin/cp" <<'STUB'
#!/bin/sh
/bin/cp "$@" || exit 1
case "$3" in
  */.devsetup-restore.*/entry)
    if [ -n "${DEVSETUP_TEST_SWAP:-}" ]; then
      mv "${3%/*}" "${3%/*}.saved" || exit 1
      ln -s "$DEVSETUP_TEST_SWAP" "${3%/*}" || exit 1
      exit 1
    fi
    echo 'concurrent save' > "$DEVSETUP_HOME/.zprofile" ;;
esac
STUB
chmod +x "$TEST_ROOT/restore-bin/cp"
for state in existing absent; do
  if [[ "$state" == existing ]]; then echo 'before restore' > "$home/.zprofile"; else rm "$home/.zprofile"; fi
  if env PATH="$TEST_ROOT/restore-bin:$clean_path" DEVSETUP_HOME="$home" \
      "$devsetup" restore > "$TEST_ROOT/restore.out" 2>&1; then fail "restore replaced a concurrent save ($state)"; fi
  grep -Fq '.zprofile changed during restore' "$TEST_ROOT/restore.out" || fail 'restore did not identify the edited file'
  [[ "$(cat "$home/.zprofile")" == 'concurrent save' ]] || fail 'restore erased a concurrent save'
done

echo 'scenario: failed restore cleanup cannot follow a replacement directory link'
mkdir "$TEST_ROOT/other-dir"
echo unrelated > "$TEST_ROOT/other-dir/entry"
if env PATH="$TEST_ROOT/restore-bin:$clean_path" DEVSETUP_HOME="$home" DEVSETUP_TEST_SWAP="$TEST_ROOT/other-dir" \
    "$devsetup" restore > "$TEST_ROOT/restore.out" 2>&1; then fail 'restore accepted a directory swap'; fi
[[ -n "$(find "$home" -type l -name '.devsetup-restore.*')" ]] || fail 'the fixture never replaced the directory'
[[ "$(cat "$TEST_ROOT/other-dir/entry")" == unrelated ]] || fail 'restore cleanup followed a directory link'
[[ "$(cat "$home/.zprofile")" == 'concurrent save' ]] || fail 'restore replaced the home file after a swap'

echo 'scenario: an explicit legacy backup in the local state directory remains usable'
home="$TEST_ROOT/legacy"
legacy_name=20000101-010203
legacy_dir="$home/.local/state/devsetup/backups/$legacy_name"
mkdir -p "$legacy_dir/files"
echo 'legacy zshrc' > "$legacy_dir/files/.zshrc"
chmod 644 "$legacy_dir/files/.zshrc"
printf 'file\t644\t.zshrc\n' > "$legacy_dir/manifest.tsv"
if run_home restore > /dev/null 2>&1; then fail 'restore selected an unscoped legacy backup automatically'; fi
if run_home restore "$legacy_name" --unexpected > /dev/null 2>&1; then fail 'restore ignored extra arguments'; fi
output="$(run_home restore "$legacy_name" --dry-run)"
grep -Fxq 'would restore missing file: .zshrc' <<< "$output" || fail 'no restore preview for a legacy backup'
[[ ! -e "$home/.zshrc" ]] || fail 'preview or invalid arguments wrote a home file'
run_home restore "$legacy_name" > /dev/null
[[ "$(cat "$home/.zshrc")" == 'legacy zshrc' ]] || fail 'explicit restore could not read the old backup format'
printf 'file\t0644\t.zshrc\n' > "$legacy_dir/manifest.tsv"
[[ "$(run_home restore "$legacy_name")" == 'already restored: .zshrc' ]] || fail 'a leading zero caused a repeat restore'
mv "$legacy_dir/files" "$legacy_dir/originals"
ln -s originals "$legacy_dir/files"
echo 'later edit' > "$home/.zshrc"
if run_home restore "$legacy_name" > /dev/null 2>&1; then fail 'restore followed a linked backup files directory'; fi
[[ "$(cat "$home/.zshrc")" == 'later edit' ]] || fail 'invalid backup replaced an edit'
rm "$legacy_dir/files"
mv "$legacy_dir/originals" "$legacy_dir/files"
test_state_home="$home/.local/state"
home="$TEST_ROOT/other-legacy-home"
mkdir "$home"
if run_home restore "$legacy_name" > /dev/null 2>&1; then fail 'restore accepted a legacy backup from another home'; fi
[[ ! -e "$home/.zshrc" ]] || fail 'an unscoped legacy backup modified another home'
unset test_state_home

echo 'scenario: a damaged manifest is rejected before the first restore or recovery copy'
home="$TEST_ROOT/legacy"
echo 'legacy profile' > "$legacy_dir/files/.zprofile"
chmod 644 "$legacy_dir/files/.zprofile"
ln -s missing "$legacy_dir/files/.legacy-link"
echo 'external profile' > "$TEST_ROOT/external-profile"
ln -s "$TEST_ROOT/external-profile" "$home/.zprofile"
for defect in empty truncated extra-tab duplicate invalid-mode changed-mode link-mode new-mode repeated-link; do
  {
    [[ "$defect" == empty ]] || printf 'file\t644\t.zprofile\n'
    case "$defect" in
      truncated) printf 'file\t644\t.zshrc' ;;
      extra-tab) printf 'file\t\t644\t.zshrc\n' ;;
      duplicate) printf 'file\t644\t.zprofile\n' ;;
      invalid-mode) printf 'file\t888\t.zshrc\n' ;;
      changed-mode) printf 'file\t600\t.zshrc\n' ;;
      link-mode) printf 'link\t644\t.legacy-link\n' ;;
      new-mode) printf 'new\t644\t.legacy-link\n' ;;
      # A second recovery copy could follow the link saved by the first.
      repeated-link) printf 'file\t600\t.zprofile\n' ;;
    esac
  } > "$legacy_dir/manifest.tsv"
  if run_home restore "$legacy_name" > "$TEST_ROOT/restore.out" 2>&1; then fail "restore accepted $defect"; fi
  [[ -L "$home/.zprofile" && "$(cat "$home/.zshrc")" == 'later edit' ]] || fail "restore changed the home before rejecting $defect"
  [[ "$(cat "$TEST_ROOT/external-profile")" == 'external profile' ]] || fail "restore followed a recovery link ($defect)"
  if grep -q '^Pre-restore files:' "$TEST_ROOT/restore.out"; then fail "recovery started before rejecting $defect"; fi
done

echo 'scenario: legacy paths can start with a dash or an AppleDouble prefix'
mkdir -p "$legacy_dir/files/-folder" "$home/-folder"
echo original > "$legacy_dir/files/-folder/._settings"
chmod 600 "$legacy_dir/files/-folder/._settings"
chmod +a 'everyone allow readattr' "$legacy_dir/files/-folder/._settings"
echo current > "$home/-folder/._settings"
printf 'file\t600\t-folder/._settings\n' > "$legacy_dir/manifest.tsv"
output="$(run_home restore "$legacy_name")"
recovery="$(sed -n 's/^Pre-restore files: //p' <<< "$output")"
[[ "$(cat "$recovery/-folder/._settings")" == current ]] || fail 'restore missed a dash-prefixed recovery path'
[[ "$(cat "$home/-folder/._settings")" == original ]] || fail 'restore skipped the AppleDouble name'
[[ "$(ls -bden "$home/-folder/._settings")" == *'allow readattr'* ]] || fail 'restore lost the AppleDouble name ACL'

echo 'scenario: a file edited after apply is not replaced without an answer'
home="$TEST_ROOT/empty home"
cp "$TEST_ROOT/custom-keybindings" "$home/$keybindings"
printf '%s\n' '// local settings' '{"files.autoSave":"off",}' > "$TEST_ROOT/custom-settings"
cp "$TEST_ROOT/custom-settings" "$home/$settings"
[[ -z "$(run_home status)" && -z "$(run_home diff)" ]] || fail 'locally edited VS Code files were treated as drift'
rm "$home/$keybindings"
run_home apply < /dev/null > /dev/null
cmp -s "$TEST_ROOT/custom-settings" "$home/$settings" || fail 'seeding shortcuts replaced local settings'
[[ -f "$home/$keybindings" ]] || fail 'existing settings prevented seeding shortcuts'
# A profile manager may create its target later. Preserve even a dangling link.
rm "$home/$keybindings"
ln -s profile-shortcuts.json "$home/$keybindings"
printf '%s\n' '# edited by hand' >> "$home/.config/ghostty/config.ghostty"
cp "$home/.config/ghostty/config.ghostty" "$TEST_ROOT/ghostty-edited"
if run_home apply < /dev/null > /dev/null 2>&1; then fail 'apply replaced an edited file without asking'; fi
cmp -s "$TEST_ROOT/ghostty-edited" "$home/.config/ghostty/config.ghostty" || fail 'an unanswered conflict changed the edited file'
printf 'overwrite\n' | run_home apply > /dev/null 2>&1 || fail 'apply did not accept an overwrite answer'
[[ -z "$(run_home status)" ]] || fail 'status is not empty after resolving the edit'
[[ -L "$home/$keybindings" && ! -e "$home/$keybindings" ]] || fail 'apply replaced a linked VS Code profile'

echo 'scenario: shortcuts created by an editor while apply waits belong to the editor'
home="$TEST_ROOT/shortcuts-race"
shortcut_parent="$home/${keybindings%/*}"
mkdir -p "$shortcut_parent" "$home/.config/ghostty"
echo 'original ghostty' > "$home/.config/ghostty/config.ghostty"
answer_after_prompt() {
  local answer="$1" attempt
  shift
  for ((attempt=0; attempt<200; attempt++)); do
    if [[ -s "$TEST_ROOT/race.out" ]] && grep -Fq 'all-overwrite' "$TEST_ROOT/race.out"; then
      "$@" || return 1
      echo "$answer"
      return 0
    fi
    sleep 0.05
  done
  fail 'timed out waiting for the conflict prompt'
}
chmod 600 "$TEST_ROOT/custom-keybindings"
save_vscode_files() {
  cp -p "$TEST_ROOT/custom-keybindings" "$home/$keybindings" && cp "$TEST_ROOT/custom-settings" "$home/$settings"
}
answer_after_prompt all-overwrite save_vscode_files |
  run_home apply > "$TEST_ROOT/race.out" 2>&1 || fail 'apply failed after the editor saved its shortcuts'
cmp -s "$TEST_ROOT/custom-keybindings" "$home/$keybindings" || fail 'apply replaced the concurrent edit'
cmp -s "$TEST_ROOT/custom-settings" "$home/$settings" || fail 'apply replaced settings created during a prompt'
[[ "$(mode_of "$home/$keybindings")" == 600 ]] || fail 'apply changed the mode of the concurrent edit'
race_manifest="$(find "$home/.local/state" -name manifest.tsv)"
[[ -f "$race_manifest" ]] || fail 'the accepted .config/ghostty/config.ghostty overwrite was not backed up'
if grep -Fq "$keybindings" "$race_manifest"; then fail "apply claimed the editor's shortcuts in its backup"; fi
if grep -Fq "$settings" "$race_manifest"; then fail "apply claimed the editor's settings in its backup"; fi

echo 'scenario: a home has one writer across path aliases and state directories'
(
  home="$TEST_ROOT/lock-home"
  mkdir -p "$home/.config/ghostty"
  ln -s "$home" "$TEST_ROOT/lock-alias"
  echo original > "$home/.config/ghostty/config.ghostty"
  competing_writers() {
    local action home="$TEST_ROOT/lock-alias" test_state_home="$TEST_ROOT/other-state"
    for action in apply restore; do
      if run_home "$action" </dev/null > "$TEST_ROOT/competing.out" 2>&1; then fail "concurrent $action succeeded"; fi
      grep -Fq 'cannot lock' "$TEST_ROOT/competing.out" || fail "concurrent $action missed the home lock"
    done
    if run_home restore --dry-run > "$TEST_ROOT/competing.out" 2>&1; then fail 'preview raced a home writer'; fi
    grep -Fq 'cannot lock' "$TEST_ROOT/competing.out" || fail 'preview missed an active home lock'
  }
  : > "$TEST_ROOT/race.out"
  answer_after_prompt skip competing_writers | run_home apply > "$TEST_ROOT/race.out" 2>&1 || fail 'could not serialize home writers'
  test_state_home="$TEST_ROOT/other-state"
  printf 'overwrite\n' | run_home apply > "$TEST_ROOT/apply.out" 2>&1 || fail 'the home stayed locked after apply'
  trap 'chmod 700 "$home"' EXIT
  chmod 300 "$home"
  if [[ ! -r "$home" ]]; then
    if run_home restore > "$TEST_ROOT/competing.out" 2>&1; then fail 'restore proceeded without the home lock'; fi
    grep -Fq 'cannot lock' "$TEST_ROOT/competing.out" || fail 'restore missed a home lock permission error'
  fi
  chmod 700 "$home"
  run_home restore > /dev/null
  [[ "$(cat "$home/.config/ghostty/config.ghostty")" == original ]] || fail 'restore failed after the home lock was released'
)

echo 'scenario: restore recovers the versions that existed when overwrite was accepted'
(
  home="$TEST_ROOT/overwrite-race"
  mkdir -p "$home/.config/ghostty"
  echo 'before the prompt' > "$home/.config/ghostty/config.ghostty"
  save_at_prompt() {
    echo 'saved while waiting' > "$home/.config/ghostty/config.ghostty"
    echo 'created while waiting' > "$home/.zshrc"
    chmod 600 "$home/.zshrc"
  }
  : > "$TEST_ROOT/race.out"
  answer_after_prompt all-overwrite save_at_prompt |
    run_home apply > "$TEST_ROOT/race.out" 2>&1 || fail 'apply failed after concurrent edits'
  cmp -s "$home/.zshrc" "$REPO_ROOT/home/dot_zshrc" || fail 'the accepted overwrite was not applied'
  run_home restore > /dev/null
  [[ "$(cat "$home/.config/ghostty/config.ghostty")" == 'saved while waiting' ]] || fail 'restore lost the last save to the conflicting file'
  [[ "$(cat "$home/.zshrc")" == 'created while waiting' && "$(mode_of "$home/.zshrc")" == 600 ]] || fail 'restore lost a file created during an earlier prompt'
)

echo 'scenario: shortcuts stay inside the target home when an editor replaces a parent with a link'
echo 'another ghostty edit' > "$home/.config/ghostty/config.ghostty"
rm "$home/$keybindings"
mkdir "$TEST_ROOT/external-shortcuts"
swap_shortcut_parent() {
  mv "$shortcut_parent" "$home/original-user-dir" && ln -s "$TEST_ROOT/external-shortcuts" "$shortcut_parent"
}
: > "$TEST_ROOT/race.out"
if answer_after_prompt all-overwrite swap_shortcut_parent | run_home apply > "$TEST_ROOT/race.out" 2>&1; then
  fail 'apply accepted a newly symlinked VS Code parent'
fi
[[ -L "$shortcut_parent" && -z "$(ls -A "$TEST_ROOT/external-shortcuts")" ]] || fail 'the seed wrote through a new symlink'

echo 'scenario: a VS Code directory that goes missing during apply is an error, not a skip'
# Remove the directory after chezmoi has applied and before the seed.
cat > "$TEST_ROOT/vanishing-chezmoi" <<'STUB'
#!/bin/sh
"$DEVSETUP_TEST_CHEZMOI" "$@" || exit
for arg do
  [ "$arg" != apply ] || applying=1
  last=$arg
done
if [ "${applying:-}" = 1 ] && [ "${last##*/}" = .zshrc ]; then rm -r "$DEVSETUP_TEST_VANISH"; fi
exit 0
STUB
chmod +x "$TEST_ROOT/vanishing-chezmoi"
for kind in 'created by this apply' 'present before the apply'; do
  home="$TEST_ROOT/shortcuts-vanish ${kind%% *}"
  mkdir -p "$home/.config/ghostty"
  [[ "$kind" == created* ]] || mkdir -p "$home/${keybindings%/*}"
  echo 'original ghostty' > "$home/.config/ghostty/config.ghostty"
  if printf 'all-overwrite\n' | env PATH="$clean_path" HOMEBREW_PREFIX="$nowhere" DEVSETUP_HOME="$home" \
      XDG_STATE_HOME="$home/.local/state" CHEZMOI_BIN="$TEST_ROOT/vanishing-chezmoi" \
      DEVSETUP_TEST_CHEZMOI="$real_chezmoi" DEVSETUP_TEST_VANISH="$home/${keybindings%/*}" \
      "$devsetup" apply > "$TEST_ROOT/apply.out" 2>&1; then
    fail "apply ignored a missing VS Code directory ($kind)"
  fi
  grep -Fq 'went missing during apply' "$TEST_ROOT/apply.out" || fail "apply did not name the missing VS Code directory ($kind)"
  [[ -n "$(run_home backups)" ]] || fail "the failed seed dropped the backup of the accepted overwrite ($kind)"
done

if ! command -v zsh >/dev/null 2>&1; then
  echo 'skip: doctor scenario (zsh is not installed)'
  echo 'All devsetup scenarios passed.'
  exit 0
fi
echo 'scenario: doctor passes on an applied home and names what is missing'
home="$TEST_ROOT/empty home"
prefix="$TEST_ROOT/doctor-prefix"
mkdir -p "$prefix/bin"
cat > "$prefix/bin/brew" <<STUB
#!/bin/sh
case "\$1" in
  shellenv) echo 'export HOMEBREW_PREFIX="$prefix"; export PATH="$prefix/bin\${PATH+:\$PATH}";' ;;
  --version) echo 'Homebrew test' ;;
  --prefix) echo '$prefix' ;;
  bundle)
    [ "\$2" != install ] || printf '%s\n' "\$@" >> "\$DEVSETUP_TEST_ARGS"
    for last do :; done
    # Homebrew handles Ctrl-C itself and exits with an ordinary status.
    if [ "\${last##*/}" = "\${DEVSETUP_TEST_INTERRUPTED_BREWFILE:-}" ]; then trap '' INT; kill -INT 0; exit 130; fi
    [ "\${last##*/}" != "\${DEVSETUP_TEST_FAILING_BREWFILE:-}" ] || exit 1
    [ -z "\${DEVSETUP_TEST_REQUIRED_SKIP:-}" ] ||
      case " \${HOMEBREW_BUNDLE_CASK_SKIP:-} " in *" \$DEVSETUP_TEST_REQUIRED_SKIP "*) ;; *) exit 1 ;; esac
    [ -z "\${DEVSETUP_TEST_REQUIRE_BUN:-}" ] ||
      case " \${HOMEBREW_BUNDLE_BREW_SKIP:-} " in *" bun "*) ;; *) exit 1 ;; esac
    exit 0 ;;
esac
STUB
cat > "$prefix/bin/git" <<'STUB'
#!/bin/sh
[ "$HOME" -ef "$PWD" ] || exit 1
export GIT_CONFIG_NOSYSTEM=1
case "$*" in
  config\ *) exec /usr/bin/git "$@" ;;
  'lfs install --skip-repo')
    [ ! -e "$HOME/lfs-broken" ] || exit 1
    touch "$HOME/lfs-installed" || exit 1
    [ ! -e "$HOME/lfs-no-write" ] || exit 0
    /usr/bin/git config --global filter.lfs.process synthetic ;;
  *) exit 1 ;;
esac
STUB
chmod +x "$prefix/bin/git"
cat > "$prefix/bin/mise" <<'STUB'
#!/bin/sh
tools="${MISE_DATA_DIR:-${XDG_DATA_HOME:-$HOME}}/test-runtimes"
config="${MISE_GLOBAL_CONFIG_FILE:-${MISE_CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/mise}/config.toml}"
case "${0##*/}" in node|pnpm|java|javac) exec "$tools/${0##*/}" "$@" ;; esac
case "$1" in
  --version) echo '2026.12.16' ;;
  activate) echo 'export PATH="${MISE_DATA_DIR:-${XDG_DATA_HOME:-$HOME}}/test-runtimes:$PATH"' ;;
  install)
    [ "$PWD" = "$HOME" ] && [ -f "$config" ] && [ -x "$tools/node" ] || exit 1
    [ -z "${MISE_NODE_VERSION:-}${MISE_PYTHON_VERSION:-}" ] || exit 1
    [ -z "${MISE_ENV:-}${MISE_PROFILE:-}${MISE_ENVIRONMENT:-}" ] || exit 1
    if [ -n "${DEVSETUP_TEST_LOCKS:-}" ]; then
      /usr/bin/perl -MFcntl=:flock -e '
        for (@ARGV) {
          open my $fd, "<", $_ or die $!;
          flock($fd, LOCK_EX | LOCK_NB) or die "still locked during runtime installation: $_";
        }
      ' "$HOME" "$DEVSETUP_TEST_LOCKS/devsetup/homes/"*/home.lock || exit 1
    fi
    touch "$HOME/mise-installed" ;;
  which)
    [ "$PWD" = "$HOME" ] && [ -f "$config" ] && [ "$MISE_OFFLINE" = 1 ] && [ "$MISE_AUTO_INSTALL" = 0 ] || exit 1
    [ ! -e "$HOME/mise.toml" ] || [ "${MISE_IGNORED_CONFIG_PATHS:-}" = "$HOME/mise.toml" ] || exit 1
    bin="$tools/$2"
    [ -x "$bin" ] || exit 1
    printf '%s\n' "$bin"
    ;;
  *) exit 1 ;;
esac
STUB
mkdir "$home/test-runtimes"
for tool in node pnpm; do
  printf '#!/bin/sh\n[ "$1" = --version ]\n' > "$home/test-runtimes/$tool"
done
for tool in java javac; do
  printf '#!/bin/sh\n[ "$1" = -version ]\n' > "$home/test-runtimes/$tool"
done
chmod +x "$home"/test-runtimes/*
chmod +x "$prefix/bin/brew" "$prefix/bin/mise"
ln -s "$real_chezmoi" "$prefix/bin/chezmoi"
# Shell checks may resolve these tools, but must never launch an account client.
# Homebrew links each command from the directory of its package.
while read -r package tool; do
  mkdir -p "$prefix/$package/1/bin"
  printf '%s\n' '#!/bin/sh' 'touch "$HOME/unexpected-cli-launch"' 'exit 1' > "$prefix/$package/1/bin/$tool"
  chmod +x "$prefix/$package/1/bin/$tool"
  ln -s "../$package/1/bin/$tool" "$prefix/bin/$tool"
done <<'PACKAGES'
Cellar/jq jq
Cellar/ripgrep rg
Cellar/git-lfs git-lfs
Cellar/gh gh
Cellar/bun bun
Cellar/eas-cli eas
Cellar/pipx pipx
Cellar/uv uv
Cellar/kimi-code kimi
Caskroom/claude-code claude
Caskroom/codex codex
PACKAGES
run_doctor() {
  env PATH="$clean_path" HOMEBREW_PREFIX="$prefix" DEVSETUP_HOME="$home" XDG_STATE_HOME="$home/.local/state" "$devsetup" doctor
}
run_doctor > "$TEST_ROOT/doctor.out" 2>&1 || fail "doctor failed on an applied home: $(grep '^error' "$TEST_ROOT/doctor.out" | head -n 3)"
mv "$DEVSETUP_APPS_DIR/Slack.app" "$TEST_ROOT/saved-slack"
if run_doctor > "$TEST_ROOT/missing.out" 2>&1; then fail 'doctor accepted a missing Slack.app'; fi
grep -Fq 'required apps and extensions are missing' "$TEST_ROOT/missing.out" || fail 'doctor missed the failing group'
mv "$TEST_ROOT/saved-slack" "$DEVSETUP_APPS_DIR/Slack.app"
[[ ! -e "$home/unexpected-cli-launch" ]] || fail 'doctor ran a CLI while checking PATH'
shell_labels=('login shell' 'non-login interactive shell' 'non-interactive login shell')
for label in "${shell_labels[@]}"; do
  grep -Fqx "ok: $label finds Homebrew and all required CLI tools" "$TEST_ROOT/doctor.out" || fail "doctor did not check tools in $label"
  grep -Fqx "ok: $label has ~/.local/bin on PATH once" "$TEST_ROOT/doctor.out" || fail "doctor did not check ~/.local/bin in $label"
done
for tool in node pnpm java javac; do
  for label in "${shell_labels[@]}"; do
    grep -Fxq "ok: $label runs the mise-managed $tool" "$TEST_ROOT/doctor.out" || fail "doctor missed $tool in $label"
  done
done
echo 'scenario: doctor catches missing script interpreters without starting clients'
mv "$prefix/bin/pipx" "$prefix/bin/pipx.saved"
expect_broken_pipx() {
  local label
  if run_doctor > "$TEST_ROOT/doctor.out" 2>&1; then fail 'doctor accepted a broken pipx interpreter'; fi
  for label in "${shell_labels[@]}"; do
    grep -Fqx "error: $label cannot find a working interpreter for pipx" "$TEST_ROOT/doctor.out" || fail "doctor missed a broken pipx in $label"
  done
}
for header in "#!$TEST_ROOT/missing-interpreter" '#!/usr/bin/env missing-devsetup-interpreter' \
    '#!/usr/bin/env' '#!/usr/bin/env --' '#!/usr/bin/env -S' \
    '#!/usr/bin/env -S --' '#!/usr/bin/env -u' '#!/usr/bin/env -u HOME' '#!/usr/bin/env -i' \
    '#!/usr/bin/env -S -- missing-devsetup' '#!/usr/bin/env -u TMPDIR missing-devsetup' \
    '#!/usr/bin/env -- -missing-devsetup' '#!/usr/bin/env -- FOO=bar missing-devsetup' \
    '#!/usr/bin/env FOO=bar' '#!/usr/bin/env FOO=bar DEBUG=1 missing-devsetup' \
    '#!/usr/bin/env -S FOO=bar missing-devsetup' '#!/usr/bin/env -i FOO=bar /missing-devsetup' \
    '#!/usr/bin/env PATH=/bin' '#!/usr/bin/env PATH=/bin ./missing-devsetup' \
    '#!/usr/bin/env -- missing-devsetup-interpreter' '#!/usr/bin/env -S missing-devsetup@1 run' \
    $'#!/usr/bin/env -S\tmissing-devsetup -e' $'#!/usr/bin/env -S sh -e\r' \
    '#!/usr/bin/env missing-devsetup@1' '#!/usr/bin/env @missing-devsetup' \
    '#!/usr/bin/env missing-devsetup@1 run' $'#!/usr/bin/env missing-devsetup@1\t--flag=value' \
    '#!/usr/bin/env ./missing-devsetup-interpreter' '#!/usr/bin/env /missing-devsetup-interpreter' '#!/usr/bin/env /bin' \
    $'#!/usr/bin/env sh\r' $'#!/usr/bin/env sh -e\r' $'#!/bin/sh\r'; do
  printf '%s\n' "$header" > "$prefix/bin/pipx"
  chmod +x "$prefix/bin/pipx"
  expect_broken_pipx
done
printf '%s\n' '#!/usr/bin/env sh' 'touch "$HOME/unexpected-cli-launch"' > "$prefix/bin/pipx"
run_doctor > "$TEST_ROOT/doctor.out" 2>&1 || fail 'doctor rejected a valid env shebang'
echo 'scenario: the target shell IFS does not change how macOS splits a shebang'
printf '%s\n' "IFS=\$'\\n\\t'" > "$home/.zshenv"
for header in '#!/usr/bin/env sh' $'#!/usr/bin/env\tsh' '#!/usr/bin/env sh -e' \
    '#!/usr/bin/env -- sh' '#!/usr/bin/env -S sh -e' $'#!/usr/bin/env -S\tsh -e' \
    '#!/usr/bin/env -S -- sh' '#!/usr/bin/env -u TMPDIR sh' '#!/usr/bin/env -i /bin/sh' \
    '#!/usr/bin/env FOO= DEBUG=1 sh' '#!/usr/bin/env -- FOO=bar sh' '#!/usr/bin/env -v sh' \
    '#!/usr/bin/env PATH=/bin sh' '#!/usr/bin/env -S FOO=bar DEBUG=1 sh' \
    '#!/usr/bin/env -S "sh" -e' '#!/usr/bin/env -S FOO=bar sh'; do
  printf '%s\n' "$header" 'touch "$HOME/unexpected-cli-launch"' > "$prefix/bin/pipx"
  run_doctor > "$TEST_ROOT/doctor.out" 2>&1 || fail 'a custom IFS broke a valid env shebang'
done
rm "$home/.zshenv"

echo 'scenario: ksh-style zsh arrays do not change env parsing or truncate the tool list'
printf '%s\n' 'setopt KSH_ARRAYS' > "$home/.zshenv"
printf '%s\n' '#!/usr/bin/env sh' 'touch "$HOME/unexpected-cli-launch"' > "$prefix/bin/pipx"
run_doctor > "$TEST_ROOT/doctor.out" 2>&1 || fail 'ksh arrays hid tools with valid interpreters'
for label in "${shell_labels[@]}"; do
  grep -Fqx "ok: $label finds Homebrew and all required CLI tools" "$TEST_ROOT/doctor.out" || fail "ksh arrays truncated the list in $label"
done
printf '%s\n' '#!/usr/bin/env -u TMPDIR FOO=bar missing-devsetup' > "$prefix/bin/pipx"
expect_broken_pipx
[[ ! -e "$home/unexpected-cli-launch" ]] || fail 'doctor started a CLI with ksh arrays enabled'
rm "$home/.zshenv"

echo 'scenario: doctor follows relative PATH entries in the target home for tools and env'
mkdir "$home/relative-tools"
printf '%s\n' 'export PATH="relative-tools:$PATH"' > "$home/.zprofile.local"
cp "$home/.zprofile.local" "$home/.zshrc.local"
printf '%s\n' '#!/missing-devsetup-interpreter' > "$home/relative-tools/pipx"
chmod +x "$home/relative-tools/pipx"
expect_broken_pipx
chmod -x "$home/relative-tools/pipx"
printf '%s\n' '#!/bin/sh' 'touch "$HOME/unexpected-cli-launch"' > "$home/relative-tools/devsetup-test-helper"
chmod +x "$home/relative-tools/devsetup-test-helper"
for helper in devsetup-test-helper ./relative-tools/devsetup-test-helper /bin/sh; do
  printf '#!/usr/bin/env %s\n' "$helper" > "$prefix/bin/pipx"
  run_doctor > "$TEST_ROOT/doctor.out" 2>&1 || fail "doctor rejected a valid env command: $helper"
done
echo 'scenario: PATH overrides follow nested scripts but env -P only selects the next utility'
printf '%s\n' '#!/usr/bin/env devsetup-test-helper' > "$home/relative-tools/devsetup-parent"
chmod +x "$home/relative-tools/devsetup-parent"
for helper in 'PATH=relative-tools devsetup-parent' '-P relative-tools devsetup-test-helper' \
    '-Prelative-tools PATH=relative-tools devsetup-parent' '-S-P/bin sh' '-uPATH sh'; do
  printf '#!/usr/bin/env %s\n' "$helper" > "$prefix/bin/pipx"
  run_doctor > "$TEST_ROOT/doctor.out" 2>&1 || fail "doctor rejected a valid search path: $helper"
done
for helper in 'PATH=/bin devsetup-test-helper' '-i devsetup-test-helper' '-u PATH devsetup-test-helper' \
    '-P' '-P /bin devsetup-test-helper' '-P relative-tools PATH=/bin devsetup-parent'; do
  printf '#!/usr/bin/env %s\n' "$helper" > "$prefix/bin/pipx"
  expect_broken_pipx
done
echo 'scenario: env can skip an unlaunchable interpreter but not an env command that started'
printf '%s\n' '#!/usr/bin/env devsetup-fallback' > "$prefix/bin/pipx"
printf '%s\n' '#!/missing-devsetup-interpreter' > "$home/relative-tools/devsetup-fallback"
printf '%s\n' '#!/bin/sh' 'touch "$HOME/unexpected-cli-launch"' > "$prefix/bin/devsetup-fallback"
chmod +x "$home/relative-tools/devsetup-fallback" "$prefix/bin/devsetup-fallback"
run_doctor > "$TEST_ROOT/doctor.out" 2>&1 || fail 'doctor missed a later executable env candidate'
mkdir "$home/alternate-tools"
cp "$prefix/bin/devsetup-fallback" "$home/alternate-tools/"
printf '%s\n' '#!/usr/bin/env -P relative-tools:alternate-tools devsetup-fallback' > "$prefix/bin/pipx"
expect_broken_pipx
printf '%s\n' '#!/usr/bin/env devsetup-fallback' > "$prefix/bin/pipx"
printf '%s\n' '#!/usr/bin/env missing-devsetup' > "$home/relative-tools/devsetup-fallback"
expect_broken_pipx

echo 'scenario: doctor follows nested env commands and stops on interpreter cycles'
printf '%s\n' '#!/usr/bin/env devsetup-helper@1' > "$prefix/bin/pipx"
printf '%s\n' '#!/usr/bin/env devsetup-test-helper' 'touch "$HOME/unexpected-cli-launch"' > "$home/relative-tools/devsetup-helper@1"
chmod +x "$home/relative-tools/devsetup-helper@1"
run_doctor > "$TEST_ROOT/doctor.out" 2>&1 || fail 'doctor rejected a working nested interpreter'
ln -s devsetup-helper@1 "$home/relative-tools/helper-link"
for header in '#!/missing-devsetup-interpreter' '#!/usr/bin/env missing-devsetup' '#!/usr/bin/env helper-link' \
    '#!/usr/bin/env missing-devsetup run'; do
  printf '%s\n' "$header" > "$home/relative-tools/devsetup-test-helper"
  expect_broken_pipx
done
printf '%s\n' '#!/bin/sh' > "$home/relative-tools/devsetup-test-helper"
chmod -x "$home/relative-tools/devsetup-test-helper"
printf '%s\n' '#!/usr/bin/env ./relative-tools/devsetup-test-helper' > "$prefix/bin/pipx"
expect_broken_pipx
rm "$home/.zprofile.local" "$home/.zshrc.local"
[[ ! -e "$home/unexpected-cli-launch" ]] || fail 'doctor executed a CLI while checking its interpreter'
mv "$prefix/bin/pipx.saved" "$prefix/bin/pipx"
if DEVSETUP_TEST_FAILING_BREWFILE=Brewfile run_doctor > "$TEST_ROOT/doctor.out" 2>&1; then fail 'doctor passed without the base packages'; fi
grep -Fqx 'error: base packages are missing; run ./devsetup packages check base' "$TEST_ROOT/doctor.out" || fail 'doctor did not name the missing base packages'

echo 'scenario: doctor accepts a tool kept outside Homebrew that every shell finds'
mkdir -p "$home/.local/bin"
rm "$prefix/bin/claude"
cp "$prefix/Caskroom/claude-code/1/bin/claude" "$home/.local/bin/claude"
env PATH="$clean_path" HOMEBREW_PREFIX="$prefix" DEVSETUP_HOME="$home" XDG_STATE_HOME="$home/.local/state" \
  DEVSETUP_TEST_REQUIRED_SKIP=claude-code "$devsetup" doctor --cli-only > "$TEST_ROOT/doctor.out" 2>&1 ||
  fail "doctor rejected a kept tool: $(grep '^error' "$TEST_ROOT/doctor.out" | head -n 3)"
[[ ! -e "$home/unexpected-cli-launch" ]] || fail 'doctor ran a kept CLI'
rm "$home/.local/bin/claude"
ln -s ../Caskroom/claude-code/1/bin/claude "$prefix/bin/claude"

echo 'scenario: Bundle receipts cannot hide unlinked CLI commands or a missing local path'
mkdir "$home/partial-bin"
for tool in brew mise chezmoi jq git git-lfs gh pipx uv codex; do ln -s "$prefix/bin/$tool" "$home/partial-bin/$tool"; done
cat > "$home/.zprofile.local" <<'EOF'
if [[ ! -o interactive ]]; then path=("$HOME/test-runtimes" "$HOME/partial-bin" /usr/bin /bin); fi
EOF
if run_doctor > "$TEST_ROOT/doctor.out" 2>&1; then fail 'doctor ignored missing CLI tools in a login task'; fi
for tool in rg bun eas kimi claude; do
  grep -Fqx "error: non-interactive login shell does not find $tool" "$TEST_ROOT/doctor.out" || fail "doctor missed $tool"
done
grep -Fqx 'error: non-interactive login shell has ~/.local/bin on PATH 0 times' "$TEST_ROOT/doctor.out" || fail 'doctor missed a login PATH override'
rm "$home/.zprofile.local"

echo 'scenario: different shell selections are advisory and aliases of one executable are equivalent'
mkdir -p "$home/other/test-runtimes"
cp "$home/test-runtimes/node" "$home/other/test-runtimes/"
for tool in pnpm java javac; do ln -s "../../test-runtimes/$tool" "$home/other/test-runtimes/$tool"; done
cat > "$home/.zshrc.local" <<'EOF'
if [[ ! -o login ]]; then
  export MISE_DATA_DIR="$HOME/other"
  path=("$MISE_DATA_DIR/test-runtimes" $path)
fi
EOF
run_doctor > "$TEST_ROOT/doctor.out" 2>&1 || fail 'doctor rejected different shell selections'
grep -Fq 'non-login interactive shell selects a different node' "$TEST_ROOT/doctor.out" || fail 'doctor missed different Node executables'
[[ "$(grep -c 'selects a different' "$TEST_ROOT/doctor.out")" == 1 ]] || fail 'doctor reported an alias as a different executable'
rm "$home/.zshrc.local"

echo 'scenario: a custom startup directory is honored only for its own home'
mkdir "$TEST_ROOT/zsh-config"
if HOME="$home" ZDOTDIR="$TEST_ROOT/zsh-config" run_doctor > "$TEST_ROOT/doctor.out" 2>&1; then
  fail 'doctor ignored the active ZDOTDIR'
fi
grep -Fq 'ZDOTDIR' "$TEST_ROOT/doctor.out" || fail 'doctor did not explain the startup directory mismatch'
echo 'exit 71' > "$TEST_ROOT/zsh-config/.zshenv"
ZDOTDIR="$TEST_ROOT/zsh-config" run_doctor > "$TEST_ROOT/doctor.out" 2>&1 || fail 'another home inherited ZDOTDIR'

echo 'scenario: install sets up required groups and checks runtimes from the destination home'
install_home="$TEST_ROOT/install home"
mkdir "$install_home"
cp -R "$home/test-runtimes" "$install_home/"
in_install_home() {
  env PATH="$clean_path" HOMEBREW_PREFIX="$prefix" DEVSETUP_HOME="$install_home" \
    XDG_STATE_HOME="$install_home/.local/state" "$devsetup" "$@"
}
: > "$DEVSETUP_TEST_ARGS"
DEVSETUP_TEST_LOCKS="$install_home/.local/state" MISE_DATA_DIR="$TEST_ROOT/caller-only-data" XDG_CONFIG_HOME="$TEST_ROOT/caller-only-config" \
  GIT_CONFIG_GLOBAL="$TEST_ROOT/caller-only-gitconfig" in_install_home install < /dev/null > "$TEST_ROOT/install.out"
has_argument "--file=$REPO_ROOT/Brewfile" || fail 'install did not request the base package group'
has_apps_file || fail 'install missed required apps'
if has_argument "--file=$REPO_ROOT/Brewfile.optional"; then fail 'install included optional apps'; fi
grep -Fqx 'All doctor checks passed.' "$TEST_ROOT/install.out" || fail 'full install did not complete doctor'
[[ -f "$install_home/lfs-installed" ]] || fail 'missed Git LFS setup in the target home'
[[ -f "$install_home/mise-installed" ]] || fail 'full install did not install the runtimes'
grep -Fqx 'ok: required apps and extensions are installed' "$TEST_ROOT/install.out" || fail 'doctor missed required apps'
: > "$DEVSETUP_TEST_ARGS"
in_install_home install --cli-only </dev/null > "$TEST_ROOT/install.out"
if has_apps_file || grep -q 'required apps and extensions' "$TEST_ROOT/install.out"; then
  fail '--cli-only included the apps group'
fi
grep -Fqx 'All doctor checks passed.' "$TEST_ROOT/install.out" || fail 'CLI-only install did not complete doctor'

echo 'scenario: confirming the interactive defaults checks the full base, apps, runtimes and home'
: > "$DEVSETUP_TEST_ARGS"
printf '\ny\n' | in_install_home install --interactive > "$TEST_ROOT/install.out" 2>&1 ||
  fail 'install failed with the default selection'
has_apps_file || fail 'interactive defaults skipped the apps group'
if grep -Eq '/Brewfile\.(mobile|optional)$' "$DEVSETUP_TEST_ARGS"; then fail 'interactive defaults included an extra group'; fi
for check in 'base packages are installed' 'required apps and extensions are installed' 'login shell runs the mise-managed java' 'home files match this repository'; do
  grep -Fqx "ok: $check" "$TEST_ROOT/install.out" || fail "interactive defaults missed $check"
done

echo 'scenario: install and doctor honor BUN_INSTALL from the target home'
mkdir -p "$install_home/custom bun/bin"
mv "$prefix/bin/bun" "$prefix/bin/saved-bun"
ln -s /usr/bin/true "$install_home/custom bun/bin/bun"
printf '%s\n' 'print -n startup' 'export BUN_INSTALL="$HOME/custom bun"' > "$install_home/.zshenv"
for action in install doctor; do
  DEVSETUP_TEST_REQUIRE_BUN=1 BUN_INSTALL="$TEST_ROOT/caller-only" in_install_home "$action" --cli-only \
    </dev/null > "$TEST_ROOT/install.out" 2>&1 || fail "$action did not find the target home's custom Bun"
done
rm "$install_home/.zshenv"
mv "$prefix/bin/saved-bun" "$prefix/bin/bun"

echo 'scenario: install finishes the other steps and doctor after one step fails'
rm "$install_home/mise-installed"
if DEVSETUP_TEST_FAILING_BREWFILE=Brewfile.apps in_install_home install < /dev/null > "$TEST_ROOT/install.out" 2>&1; then
  fail 'install reported success after the app installation failed'
fi
[[ -f "$install_home/mise-installed" ]] || fail 'a failed app installation held back the runtimes'
grep -Fqx 'error: required apps and extensions are missing; run ./devsetup packages check apps' "$TEST_ROOT/install.out" ||
  fail 'doctor did not follow a failed app installation'
# The stub mise fails without node, as an outdated mise can for one runtime.
mv "$install_home/test-runtimes/node" "$install_home/hidden-node"
: > "$DEVSETUP_TEST_ARGS"
if in_install_home install < /dev/null > "$TEST_ROOT/install.out" 2>&1; then fail 'install reported success without the runtimes'; fi
has_apps_file || fail 'failed runtimes held back the apps'
grep -Fq 'brew upgrade mise' "$TEST_ROOT/install.out" || fail 'install did not explain the failed runtimes'
grep -Fq 'error: login shell could not run the mise-managed node' "$TEST_ROOT/install.out" || fail 'doctor did not follow the failed runtimes'
mv "$install_home/hidden-node" "$install_home/test-runtimes/node"
target_git() {
  env -i PATH="$clean_path" HOME="$install_home" GIT_CONFIG_NOSYSTEM=1 /usr/bin/git -C "$install_home" "$@"
}
echo 'scenario: the applied login profile selects the Git config used for LFS'
target_git config --global --unset filter.lfs.process
target_git config --file "$install_home/old.gitconfig" filter.lfs.process custom
printf '%s\n' 'export GIT_CONFIG_GLOBAL="$HOME/old.gitconfig"' > "$install_home/.zprofile"
printf 'overwrite\n' | in_install_home install --cli-only > "$TEST_ROOT/install.out" 2>&1 ||
  fail 'install failed when replacing an old login profile'
cmp "$install_home/.zprofile" "$REPO_ROOT/home/dot_zprofile" || fail 'install did not replace the old profile'
[[ "$(target_git config --global --get filter.lfs.process)" == synthetic ]] || fail 'the final login profile is missing Git LFS'
[[ "$(target_git config --file "$install_home/old.gitconfig" --get filter.lfs.process)" == custom ]] ||
  fail 'install replaced the filter used by the old profile'

echo 'scenario: in the current home only the previous login path is dropped after apply'
target_git config --global --unset filter.lfs.process
for config in old override; do
  printf '%s\n' 'export GIT_CONFIG_GLOBAL="$HOME/old.gitconfig"' > "$install_home/.zprofile"
  printf 'overwrite\n' | HOME="$install_home" GIT_CONFIG_GLOBAL="$install_home/$config.gitconfig" \
    in_install_home install --cli-only > "$TEST_ROOT/install.out" 2>&1 ||
    fail "install failed for the current home with $config Git config"
  [[ "$(target_git config --global --get filter.lfs.process)" == synthetic ]] || fail 'install inherited the replaced login profile'
  [[ "$(target_git config --file "$install_home/old.gitconfig" --get filter.lfs.process)" == custom ]] ||
    fail 'install overwrote the previous login filter'
done
[[ "$(target_git config --file "$install_home/override.gitconfig" --get filter.lfs.process)" == synthetic ]] ||
  fail 'install dropped an explicit override that differs from the previous login profile'

echo 'scenario: a replaced profile supplied the old Git config only to interactive logins'
for profile in interactive different zshrc; do
  target_git config --global --unset filter.lfs.process
  profile_home="$install_home"
  startup="$install_home/.zprofile"
  if [[ "$profile" == zshrc ]]; then startup="$install_home/.zshrc"; fi
  printf '%s\n' 'print -rn -- startup' > "$startup"
  if [[ "$profile" == different ]]; then
    profile_home="$TEST_ROOT/home-link"
    ln -s "$install_home" "$profile_home"
    printf '%s\n' 'export GIT_CONFIG_GLOBAL="$HOME/plain.gitconfig"' >> "$startup"
  fi
  printf '%s\n' 'if [[ -o interactive ]]; then export GIT_CONFIG_GLOBAL="$HOME/old.gitconfig"; fi' >> "$startup"
  printf 'overwrite\n' | HOME="$profile_home" GIT_CONFIG_GLOBAL="$profile_home/old.gitconfig" \
    in_install_home install --cli-only > "$TEST_ROOT/install.out" 2>&1 ||
    fail 'install failed when replacing an interactive login profile'
  [[ "$(target_git config --global --get filter.lfs.process)" == synthetic ]] || fail 'install inherited the old interactive login path'
  [[ "$(target_git config --file "$install_home/old.gitconfig" --get filter.lfs.process)" == custom && ! -e "$install_home/plain.gitconfig" ]] ||
    fail 'install changed Git settings from a replaced profile'
done

echo 'scenario: a terminal-only login setting recognizes stdout and stderr without exposing startup output'
target_git config --global --unset filter.lfs.process
cat > "$install_home/.zprofile" <<'ZSH'
if [[ -t 1 && -t 2 ]]; then
  export GIT_CONFIG_GLOBAL="$HOME/old.gitconfig"
  print -r -- startup-marker
  print -r -- startup-marker >&2
  print -r -- startup-marker >/dev/tty
  if [[ -t 0 ]] || read -t 1 -r reply; then touch "$HOME/unexpected-input"; fi
fi
ZSH
env HOME="$install_home" PATH="$clean_path" HOMEBREW_PREFIX="$prefix" \
  GIT_CONFIG_GLOBAL="$install_home/old.gitconfig" XDG_STATE_HOME="$install_home/.local/state" \
  /usr/bin/script -q /dev/null /bin/sh -c 'printf "overwrite\n" | "$@"' sh "$devsetup" install --cli-only \
  </dev/null > "$TEST_ROOT/terminal.out" 2>&1 || fail 'install failed with a terminal-only login setting'
cmp "$install_home/.zprofile" "$REPO_ROOT/home/dot_zprofile" || fail 'the terminal probe consumed the apply answer'
[[ "$(target_git config --global --get filter.lfs.process)" == synthetic ]] || fail 'install kept the terminal-only login setting'
[[ "$(target_git config --file "$install_home/old.gitconfig" --get filter.lfs.process)" == custom ]] || fail 'install modified the old terminal filter'
[[ ! -e "$install_home/unexpected-input" ]] || fail 'login probe allowed interactive input'
if grep -Fq 'startup-marker' "$TEST_ROOT/terminal.out"; then fail 'terminal login probe leaked startup output'; fi

target_git config --global --unset filter.lfs.process
echo 'scenario: an unset terminal Git path is not replaced by a redirected login setting'
printf '%s\n' 'export GIT_CONFIG_GLOBAL="$HOME/.gitconfig"' > "$install_home/.zprofile"
printf '%s\n' 'if [[ ! -t 1 && -z ${GIT_CONFIG_GLOBAL-} ]]; then export GIT_CONFIG_GLOBAL="$HOME/batch.gitconfig"; fi' > "$install_home/.zprofile.local"
env HOME="$install_home" PATH="$clean_path" HOMEBREW_PREFIX="$prefix" \
  GIT_CONFIG_GLOBAL="$install_home/.gitconfig" XDG_STATE_HOME="$install_home/.local/state" \
  /usr/bin/script -q /dev/null /bin/sh -c 'printf "overwrite\n" | "$@"' sh "$devsetup" install --cli-only \
  </dev/null > "$TEST_ROOT/terminal.out" 2>&1 || fail 'install failed with an unset terminal Git setting'
[[ "$(target_git config --global --get filter.lfs.process)" == synthetic ]] || fail 'install missed the terminal default'
[[ ! -e "$install_home/batch.gitconfig" ]] || fail 'install wrote to the redirected login path'
rm "$install_home/.zprofile.local"
target_git config --global --unset filter.lfs.process

echo 'scenario: piping the apply answer does not hide the original terminal login setting'
for config in piped-override old; do
  printf '%s\n' 'if [[ -t 0 && -t 1 && -t 2 ]]; then export GIT_CONFIG_GLOBAL="$HOME/old.gitconfig"; fi' > "$install_home/.zprofile"
  printf '%s\n' 'if [[ -t 0 ]]; then export GIT_CONFIG_GLOBAL="$HOME/piped.gitconfig"; fi' > "$install_home/.zprofile.local"
  env HOME="$install_home" PATH="$clean_path" HOMEBREW_PREFIX="$prefix" \
    GIT_CONFIG_GLOBAL="$install_home/$config.gitconfig" XDG_STATE_HOME="$install_home/.local/state" \
    /usr/bin/script -q /dev/null /bin/sh -c 'printf "overwrite\n" | "$@"' sh "$devsetup" install --cli-only \
    </dev/null > "$TEST_ROOT/terminal.out" 2>&1 || fail 'install failed with a piped apply answer'
  if [[ "$config" == piped-override ]]; then
    [[ ! -e "$install_home/piped.gitconfig" ]] || fail 'the terminal login overrode a direct setting'
    [[ "$(target_git config --file "$install_home/piped-override.gitconfig" --get filter.lfs.process)" == synthetic ]] ||
      fail 'the piped install dropped a direct setting'
  fi
done
[[ "$(target_git config --file "$install_home/piped.gitconfig" --get filter.lfs.process)" == synthetic ]] ||
  fail 'the piped install missed the new terminal login setting'
[[ "$(target_git config --file "$install_home/old.gitconfig" --get filter.lfs.process)" == custom ]] ||
  fail 'the piped install replaced the old filter'
if target_git config --global --get filter.lfs.process >/dev/null; then fail 'the piped install changed the default'; fi
rm "$install_home/.zprofile.local"

echo 'scenario: only the current home uses terminal details to recognize a replaced profile'
cat > "$install_home/.zprofile" <<'ZSH'
if [[ -n "${TERM_SESSION_ID-}${TERM_PROGRAM_EXTRA-}${DEVSETUP_TEST_OTHER-}" ]]; then touch "$HOME/unexpected-variable"; fi
if [[ "${TERM_PROGRAM-}" == Apple_Terminal ]]; then export GIT_CONFIG_GLOBAL="$HOME/old.gitconfig"; fi
ZSH
cat > "$install_home/.zprofile.local" <<'ZSH'
if [[ "${TERM_PROGRAM_VERSION-}" == 500 && "${COLORTERM-}" == truecolor ]]; then
  export GIT_CONFIG_GLOBAL="$HOME/terminal.gitconfig"
fi
ZSH
printf 'overwrite\n' | HOME="$install_home" GIT_CONFIG_GLOBAL="$install_home/old.gitconfig" \
  TERM_PROGRAM=Apple_Terminal TERM_PROGRAM_VERSION=500 COLORTERM=truecolor \
  TERM_SESSION_ID=synthetic TERM_PROGRAM_EXTRA=synthetic DEVSETUP_TEST_OTHER=synthetic \
  in_install_home install --cli-only > "$TEST_ROOT/install.out" 2>&1 || fail 'install failed with a terminal-specific Git setting'
[[ ! -e "$install_home/unexpected-variable" ]] || fail 'login probe passed unrelated environment variables'
[[ "$(target_git config --file "$install_home/terminal.gitconfig" --get filter.lfs.process)" == synthetic ]] ||
  fail 'install missed the terminal-specific replacement path'
[[ "$(target_git config --file "$install_home/old.gitconfig" --get filter.lfs.process)" == custom ]] ||
  fail 'install replaced the old terminal filter'
if target_git config --global --get filter.lfs.process >/dev/null; then fail 'install changed the default instead of the terminal setting'; fi
TERM_PROGRAM=Apple_Terminal TERM_PROGRAM_VERSION=500 COLORTERM=truecolor \
  in_install_home install --cli-only </dev/null > "$TEST_ROOT/install.out" 2>&1 || fail 'install failed in another home'
[[ "$(target_git config --global --get filter.lfs.process)" == synthetic ]] || fail 'another home inherited terminal details'
rm "$install_home/.zprofile.local"
target_git config --global --unset filter.lfs.process

echo 'scenario: a read-only login setting supports both the selected file and a direct override'
printf '%s\n' 'typeset -rx GIT_CONFIG_GLOBAL="$HOME/readonly.gitconfig"' 'setopt ERR_EXIT' > "$install_home/.zlogin"
(
  unset GIT_CONFIG_GLOBAL
  HOME="$install_home" in_install_home install --cli-only
) </dev/null > "$TEST_ROOT/install.out" 2>&1 || fail 'install tried to reassign a read-only Git setting'
[[ "$(target_git config --file "$install_home/readonly.gitconfig" --get filter.lfs.process)" == synthetic ]] ||
  fail 'install missed the read-only Git setting'
rm "$install_home/readonly.gitconfig"
HOME="$install_home" GIT_CONFIG_GLOBAL="$install_home/readonly-override.gitconfig" \
  in_install_home install --cli-only </dev/null > "$TEST_ROOT/install.out" 2>&1 || fail 'install lost a direct override to a read-only setting'
[[ "$(target_git config --file "$install_home/readonly-override.gitconfig" --get filter.lfs.process)" == synthetic ]] ||
  fail 'install did not use the direct override'
[[ ! -e "$install_home/readonly.gitconfig" ]] || fail 'install also wrote the read-only login path'
if target_git config --global --get filter.lfs.process >/dev/null; then fail 'install changed the default despite a read-only login setting'; fi
rm "$install_home/.zlogin"

echo 'scenario: a failed login check cannot select a batch config or turn an inherited setting into an override'
cat > "$install_home/.zprofile.local" <<'ZSH'
if [[ ! -e "$HOME/mise-installed" ]]; then
  if [[ -o interactive ]]; then
    touch "$HOME/probe-ran"
    exit "$(<"$HOME/probe-status")"
  fi
  if [[ -z "${MISE_OFFLINE-}" ]]; then export GIT_CONFIG_GLOBAL="$HOME/batch.gitconfig"; fi
fi
ZSH
for setting in unset inherited; do
  rm -f "$install_home/mise-installed" "$install_home/lfs-installed" "$install_home/probe-ran"
  # A profile can exit successfully without ever returning its setting.
  if [[ "$setting" == unset ]]; then echo 0; else echo 71; fi > "$install_home/probe-status"
  if (
    unset GIT_CONFIG_GLOBAL
    if [[ "$setting" == inherited ]]; then export GIT_CONFIG_GLOBAL="$install_home/inherited.gitconfig"; fi
    HOME="$install_home" in_install_home install --cli-only
  ) </dev/null > "$TEST_ROOT/install.out" 2>&1; then
    fail "install guessed a Git setting after an incomplete login check ($setting)"
  fi
  [[ -e "$install_home/probe-ran" ]] || fail 'install never checked the interactive profile'
  grep -Fq 'could not verify GIT_CONFIG_GLOBAL' "$TEST_ROOT/install.out" || fail 'install did not explain the failed login check'
  [[ ! -e "$install_home/lfs-installed" && ! -e "$install_home/batch.gitconfig" && ! -e "$install_home/inherited.gitconfig" ]] ||
    fail 'install tried to configure LFS with an unverified path'
  [[ -e "$install_home/mise-installed" ]] || fail 'a failed Git check held back runtime installation'
  grep -Fqx 'All doctor checks passed.' "$TEST_ROOT/install.out" || fail 'a failed Git check held back doctor'
done
rm "$install_home/.zprofile.local"

echo 'scenario: login background jobs can outlive LFS setup, runtime checks and doctor'
cat > "$install_home/.zprofile.local" <<'ZSH'
if [[ ! -e "$HOME/job-timeout" ]]; then
  setopt NO_BG_NICE
  (
    repeat 150; do
      [[ -d "$HOME" && ! -e "$HOME/release-jobs" ]] || exit 0
      sleep 0.05
    done
    touch "$HOME/job-timeout"
  ) &!
  touch "$HOME/job-started"
fi
ZSH
HOME="$install_home" in_install_home install --cli-only </dev/null > "$TEST_ROOT/install.out" 2>&1 ||
  fail 'a background job broke the login checks'
touch "$install_home/release-jobs"
[[ -e "$install_home/job-started" && ! -e "$install_home/job-timeout" ]] || fail 'install waited for a login background job'
[[ "$(target_git config --global --get filter.lfs.process)" == synthetic ]] || fail 'install missed the shared LFS filter'
target_git config --global --unset filter.lfs.process
rm "$install_home/.zprofile.local"

echo 'scenario: a blocked login probe times out before Git configuration with or without a terminal'
cat > "$install_home/.zshrc.local" <<'ZSH'
if [[ -t 0 && -t 1 && -t 2 ]]; then
  print -r -- "$$" > "$HOME/terminal-pid"
  exec /bin/sleep 12 </dev/tty 2>/dev/tty
elif [[ ! -t 0 && ! -t 1 && ! -t 2 && ! -e "$HOME/redirected-pid" ]]; then
  print -r -- "$$" > "$HOME/redirected-pid"
  exec /bin/sleep 12
fi
ZSH
for connection in terminal redirected; do
  probe=("$devsetup" install --cli-only)
  if [[ "$connection" == terminal ]]; then probe=(/usr/bin/script -q /dev/null "${probe[@]}"); fi
  if env -u GIT_CONFIG_GLOBAL HOME="$install_home" PATH="$clean_path" HOMEBREW_PREFIX="$prefix" \
    XDG_STATE_HOME="$install_home/.local/state" "${probe[@]}" </dev/null > "$TEST_ROOT/terminal.out" 2>&1; then
    fail "install continued after a blocked $connection login"
  fi
  grep -Fq 'login profile timed out' "$TEST_ROOT/terminal.out" || fail 'install did not explain the login timeout'
  [[ -s "$install_home/$connection-pid" ]] || fail "install did not check the $connection login"
  if kill -0 "$(<"$install_home/$connection-pid")" 2>/dev/null; then fail 'install left a login program running'; fi
  if target_git config --global --get filter.lfs.process >/dev/null; then fail 'install guessed a Git path after a timeout'; fi
done
rm "$install_home/.zshrc.local"

echo 'scenario: an earlier apply can leave an override indistinguishable from one set by the caller'
printf '%s\n' 'export GIT_CONFIG_GLOBAL="$HOME/old.gitconfig"' > "$install_home/.zprofile"
printf 'overwrite\n' | HOME="$install_home" GIT_CONFIG_GLOBAL="$install_home/old.gitconfig" \
  in_install_home apply > "$TEST_ROOT/apply.out" 2>&1 || fail 'standalone apply failed to replace the profile'
for config in old explicit; do
  HOME="$install_home" GIT_CONFIG_GLOBAL="$install_home/$config.gitconfig" \
    in_install_home install --cli-only </dev/null > "$TEST_ROOT/install.out" 2>&1 || fail 'install failed after a standalone apply'
  grep -Fq 'GIT_CONFIG_GLOBAL from this shell' "$TEST_ROOT/install.out" || fail 'install did not explain the inherited Git setting'
  if target_git config --global --get filter.lfs.process >/dev/null; then fail 'install changed the default Git config despite an override'; fi
done
[[ "$(target_git config --file "$install_home/old.gitconfig" --get filter.lfs.process)" == custom ]] || fail 'install changed a custom Git filter'
[[ "$(target_git config --file "$install_home/explicit.gitconfig" --get filter.lfs.process)" == synthetic ]] || fail 'install ignored the explicit Git override'

echo 'scenario: the current home uses the interactive login with or without an inherited setting'
printf '%s\n' 'export GIT_CONFIG_GLOBAL="$HOME/active.gitconfig"' > "$install_home/.zshrc.local"
for config in unset inherited; do
  (
    unset GIT_CONFIG_GLOBAL
    if [[ "$config" == inherited ]]; then export GIT_CONFIG_GLOBAL="$install_home/active.gitconfig"; fi
    HOME="$install_home" in_install_home install --cli-only
  ) </dev/null > "$TEST_ROOT/install.out" 2>&1 || fail "install failed with $config interactive setting"
  [[ "$(target_git config --file "$install_home/active.gitconfig" --get filter.lfs.process)" == synthetic ]] || fail 'install ignored an active login setting'
  if target_git config --global --get filter.lfs.process >/dev/null; then fail 'install changed the default despite an active login setting'; fi
  rm "$install_home/active.gitconfig"
done

echo 'scenario: an explicit override takes precedence over both login settings'
printf '%s\n' 'export GIT_CONFIG_GLOBAL="$HOME/profile.gitconfig"' > "$install_home/.zshenv"
HOME="$install_home" GIT_CONFIG_GLOBAL="$install_home/direct override.gitconfig" \
  in_install_home install --cli-only </dev/null > "$TEST_ROOT/install.out" 2>&1 || fail 'install failed with an explicit Git override'
[[ "$(target_git config --file "$install_home/direct override.gitconfig" --get filter.lfs.process)" == synthetic ]] ||
  fail 'login startup replaced an explicit Git override'
[[ ! -e "$install_home/profile.gitconfig" && ! -e "$install_home/active.gitconfig" ]] || fail 'install changed a login setting despite an override'
if target_git config --global --get filter.lfs.process >/dev/null; then fail 'install changed the default despite an explicit override'; fi
rm "$install_home/.zshenv"

if /bin/zsh -fc 'zmodload zsh/zpty' 2>/dev/null; then
  echo 'scenario: Ctrl-C during interactive profile detection stops install before apply'
  printf '%s\n' 'touch "$HOME/probe-start"' 'sleep 5' > "$install_home/.zshrc"
  env HOME="$install_home" PATH="$clean_path" HOMEBREW_PREFIX="$prefix" XDG_STATE_HOME="$install_home/.local/state" \
    GIT_CONFIG_GLOBAL="$install_home/direct.gitconfig" /bin/zsh -f -s "$devsetup" <<'ZSH' || fail 'Ctrl-C did not stop the installer during profile detection'
zmodload zsh/zpty || exit 1
devsetup=$1
zpty -b session 'trap : INT; "$devsetup" install --cli-only; print -r -- $? > "$HOME/probe-exit"'
repeat 150; do
  [[ ! -e "$HOME/probe-start" ]] || break
  sleep 0.05
done
[[ -e "$HOME/probe-start" ]] || exit 1
zpty -w -n session $'\x03'
repeat 60; do
  [[ ! -s "$HOME/probe-exit" ]] || break
  sleep 0.05
done
[[ -s "$HOME/probe-exit" && "$(<"$HOME/probe-exit")" == 130 ]]
ZSH
fi

echo 'scenario: apply switches Git config without waiting for a background job in the old profile'
cat > "$install_home/.zshrc" <<'ZSH'
export GIT_CONFIG_GLOBAL="$HOME/old.gitconfig"
(
  repeat 100; do
    [[ "$(<"$HOME/.zshrc")" == *probe-timeout* ]] || exit 0
    sleep 0.05
  done
  touch "$HOME/probe-timeout"
) &!
ZSH
printf '%s\n' 'print -rn -- startup' 'export GIT_CONFIG_GLOBAL="$HOME/new path.gitconfig"' > "$install_home/.zshrc.local"
printf 'overwrite\n' | HOME="$install_home" GIT_CONFIG_GLOBAL="$install_home/old.gitconfig" \
  in_install_home install --cli-only > "$TEST_ROOT/install.out" 2>&1 || fail 'install failed with a changed interactive login setting'
[[ ! -e "$install_home/probe-timeout" ]] || fail 'install waited for a background job from the old profile'
[[ "$(target_git config --file "$install_home/new path.gitconfig" --get filter.lfs.process)" == synthetic ]] || fail 'install missed the new login path'
[[ "$(target_git config --file "$install_home/old.gitconfig" --get filter.lfs.process)" == custom ]] || fail 'install changed the old login filter'
if target_git config --global --get filter.lfs.process >/dev/null; then fail 'install wrote the default instead of the new login path'; fi
rm "$install_home/.zshrc.local"

touch "$install_home/lfs-broken"
if in_install_home install --cli-only < /dev/null > "$TEST_ROOT/install.out" 2>&1; then fail 'install reported success without Git LFS'; fi
grep -Fqx 'error: Git LFS was not set up; run git lfs install --skip-repo' "$TEST_ROOT/install.out" || fail 'install did not explain the Git LFS failure'
grep -Fqx 'All doctor checks passed.' "$TEST_ROOT/install.out" || fail 'a Git LFS failure held back the later steps'
rm "$install_home/lfs-broken"
touch "$install_home/lfs-no-write"
if in_install_home install --cli-only < /dev/null > "$TEST_ROOT/install.out" 2>&1; then fail 'install did not verify Git LFS filters'; fi
grep -Fq 'Git LFS was not set up' "$TEST_ROOT/install.out" || fail 'install missed a silent Git LFS failure'
rm "$install_home/lfs-no-write"

echo 'scenario: install leaves Git LFS filters that are already set'
rm "$install_home/lfs-installed"
target_git config --global filter.lfs.smudge kept
in_install_home install --cli-only < /dev/null > "$TEST_ROOT/install.out" 2>&1 || fail 'install failed with existing Git LFS filters'
[[ ! -e "$install_home/lfs-installed" ]] || fail 'install replaced the existing Git LFS filters'
target_git config --global --unset filter.lfs.smudge

echo 'scenario: a filter active only in another checkout keeps its precedence'
project="$install_home/work/project"
rules="$install_home/config rules"
mkdir -p "$project" "$rules"
target_git init -q --template= "$project"
target_git config --global include.path 'config rules/shared'
target_git config --file "$rules/shared" 'includeIf.gitdir:~/work/.path' 'work settings'
target_git config --file "$rules/work settings" filter.lfs.process custom
[[ "$(target_git -C "$project" config --get filter.lfs.process)" == custom ]] || fail 'the work rule did not match'
cp "$install_home/.gitconfig" "$TEST_ROOT/work.gitconfig"
if in_install_home install --cli-only < /dev/null > "$TEST_ROOT/install.out" 2>&1; then
  fail 'install ignored a conditional filter outside the home checkout'
fi
grep -Fq 'Git LFS filters depend on Git includeIf' "$TEST_ROOT/install.out" || fail 'install missed the work filter'
grep -Fqx 'All doctor checks passed.' "$TEST_ROOT/install.out" || fail 'conditional filters held back doctor'
[[ ! -e "$install_home/lfs-installed" ]] || fail 'install tried to override a filter in another checkout'
cmp "$install_home/.gitconfig" "$TEST_ROOT/work.gitconfig" || fail 'install modified conditional Git settings'
[[ "$(target_git -C "$project" config --get filter.lfs.process)" == custom ]] || fail 'the work filter lost precedence'

echo 'scenario: an unrelated conditional setting does not block shared Git LFS setup'
target_git config --file "$rules/work settings" --unset filter.lfs.process
target_git config --file "$rules/work settings" color.ui auto
in_install_home install --cli-only < /dev/null > "$TEST_ROOT/install.out" 2>&1 || fail 'an unrelated includeIf blocked LFS setup'
[[ "$(target_git config --global --get filter.lfs.process)" == synthetic ]] || fail 'shared Git LFS setup was skipped'
target_git config --global --unset include.path
target_git config --global --unset filter.lfs.process

echo 'scenario: a home repository cannot mask missing global LFS setup in the target login shell'
target_git init -q --template=
target_git config --local filter.lfs.process local-only
printf '%s\n' 'export GIT_CONFIG_GLOBAL="$HOME/login gitconfig"' > "$install_home/.zshenv"
in_install_home install --cli-only < /dev/null > "$TEST_ROOT/install.out" 2>&1 || fail 'install failed in a Git checkout'
[[ "$(target_git config --file "$install_home/login gitconfig" --get filter.lfs.process)" == synthetic ]] ||
  fail 'install did not configure LFS in the login shell Git config'
[[ "$(target_git config --local --get filter.lfs.process)" == local-only ]] || fail 'install replaced the local LFS filter'
[[ ! -e "$TEST_ROOT/caller-only-gitconfig" ]] || fail 'install wrote the caller Git config'

echo 'scenario: the home checkout cannot turn conditional LFS filters into shared filters'
login_git="$install_home/login gitconfig"
filter_file="$install_home/checkout filters"
target_git config --file "$login_git" --unset filter.lfs.process
target_git config --file "$filter_file" filter.lfs.process custom
target_git config --file "$login_git" "includeIf.gitdir:$install_home/.git.path" "$filter_file"
cp "$login_git" "$TEST_ROOT/conditional.gitconfig"
rm "$install_home/lfs-installed"
if in_install_home install --cli-only < /dev/null > "$TEST_ROOT/install.out" 2>&1; then
  fail 'install treated a home-only includeIf as shared LFS setup'
fi
grep -Fq 'Git LFS filters depend on Git includeIf' "$TEST_ROOT/install.out" || fail 'install did not identify conditional LFS setup'
grep -Fqx 'All doctor checks passed.' "$TEST_ROOT/install.out" || fail 'conditional LFS setup held back the remaining steps'
[[ ! -e "$install_home/lfs-installed" ]] || fail 'install tried to override a conditional LFS filter'
cmp "$login_git" "$TEST_ROOT/conditional.gitconfig" || fail 'install changed the conditional Git config'
target_git config --file "$login_git" include.path "$filter_file"
in_install_home install --cli-only < /dev/null > "$TEST_ROOT/install.out" 2>&1 || fail 'install rejected an unconditional include'
[[ ! -e "$install_home/lfs-installed" ]] || fail 'install replaced an included shared LFS filter'
rm "$install_home/.zshenv"

echo 'scenario: Ctrl-C ends the installation instead of moving on to the next step'
code=0
# A test started in the background would otherwise pass on an ignored signal.
env PATH="$clean_path" HOMEBREW_PREFIX="$prefix" DEVSETUP_HOME="$install_home" XDG_STATE_HOME="$install_home/.local/state" \
  DEVSETUP_TEST_INTERRUPTED_BREWFILE=Brewfile.apps \
  /usr/bin/perl -e '$SIG{INT} = "DEFAULT"; setpgrp or die $!; exec @ARGV or die $!' "$devsetup" install \
  < /dev/null > "$TEST_ROOT/install.out" 2>&1 || code=$?
[[ "$code" == 130 ]] || fail "install ended with $code after Ctrl-C"
if grep -Fq 'ok: base packages are installed' "$TEST_ROOT/install.out"; then fail 'install went on after Ctrl-C'; fi

echo 'scenario: install and doctor ignore startup output and return home past a cd alias'
cat > "$install_home/.zshenv" <<'EOF'
print -r -- "path=$HOME/.local/bin:$HOME/.local/bin"
print -n title
builtin cd /
alias cd=missing-command
EOF
in_install_home install </dev/null > "$TEST_ROOT/install.out" 2>&1 || fail 'startup output or a cd alias broke install'
in_install_home doctor </dev/null > "$TEST_ROOT/doctor.out" 2>&1 || fail 'startup output or a cd alias broke doctor'
grep -Fqx 'ok: non-login interactive shell has ~/.local/bin on PATH once' "$TEST_ROOT/doctor.out" ||
  fail 'doctor misread the interactive PATH'
rm "$install_home/.zshenv"

echo 'scenario: install uses Homebrew tools ahead of stale caller executables'
mkdir "$TEST_ROOT/old-bin"
ln -s /usr/bin/false "$TEST_ROOT/old-bin/mise"
ln -s /usr/bin/false "$TEST_ROOT/old-bin/chezmoi"
rm "$install_home/mise-installed"
env PATH="$TEST_ROOT/old-bin:$clean_path" HOMEBREW_PREFIX="$nowhere" BREW="$prefix/bin/brew" \
  DEVSETUP_HOME="$install_home" XDG_STATE_HOME="$install_home/.local/state" \
  "$devsetup" install </dev/null > "$TEST_ROOT/install.out" || fail 'install discarded brew shellenv'
[[ -f "$install_home/mise-installed" ]] || fail 'install did not use the Homebrew mise'

echo 'scenario: an alternate home with XDG settings gets its first active mise config'
custom_home="$TEST_ROOT/fresh custom home"
mkdir "$custom_home"
cp -R "$home/test-runtimes" "$custom_home/"
printf '%s\n' 'export XDG_CONFIG_HOME="$HOME/user config"' > "$custom_home/.zshenv"
env PATH="$clean_path" HOMEBREW_PREFIX="$prefix" DEVSETUP_HOME="$custom_home" XDG_STATE_HOME="$custom_home/state" \
  "$devsetup" install </dev/null > "$TEST_ROOT/install.out" || fail 'install failed in a fresh custom home'
cmp "$REPO_ROOT/home/dot_config/mise/config.toml" "$custom_home/user config/mise/config.toml" || fail 'missing XDG config seed'
[[ ! -e "$custom_home/.config/mise/config.toml" ]] || fail 'apply created a competing home project config'

echo 'scenario: install notes a mise path that only login shells export'
login_home="$TEST_ROOT/login only home"
mkdir "$login_home"
cp -R "$home/test-runtimes" "$login_home/"
printf '%s\n' 'export MISE_CONFIG_DIR="$HOME/login config"' > "$login_home/.zprofile.local"
in_login_home() {
  env PATH="$clean_path" HOMEBREW_PREFIX="$prefix" DEVSETUP_HOME="$login_home" XDG_STATE_HOME="$login_home/state" "$devsetup" "$@"
}
in_login_home install < /dev/null > "$TEST_ROOT/install.out" 2>&1 || fail 'install failed when only login shells export a mise path'
grep -Fq 'Note: login shells select a different mise configuration' "$TEST_ROOT/install.out" || fail 'install did not report the login-only mise path'

echo 'scenario: starting devsetup from a login shell cannot hide a login-only mise path'
rm "$login_home/.config/mise/config.toml"
for action in install doctor; do
  env HOME="$login_home" PATH="$clean_path" HOMEBREW_PREFIX="$prefix" XDG_STATE_HOME="$login_home/state" \
    /bin/zsh -lc 'exec "$1" "$2"' zsh "$devsetup" "$action" </dev/null > "$TEST_ROOT/install.out" 2>&1 ||
    fail "$action rejected the inherited login path"
  grep -Fq 'Note: login shells select a different mise configuration' "$TEST_ROOT/install.out" ||
    fail "$action missed the login-only path inherited from the caller"
done
[[ ! -e "$login_home/.config/mise/config.toml" ]] || fail 'checking fresh shell paths changed the active install location'

echo 'scenario: two custom mise paths are compared by the files they select'
mkdir -p "$login_home/xdg/mise"
cp "$REPO_ROOT/home/dot_config/mise/config.toml" "$login_home/xdg/mise/config.toml"
echo 'export XDG_CONFIG_HOME="$HOME/xdg"' > "$login_home/.zshenv"
in_login_home install </dev/null > "$TEST_ROOT/install.out" 2>&1 || fail 'install rejected distinct custom paths'
grep -Fq 'Note: login shells select a different mise configuration' "$TEST_ROOT/install.out" ||
  fail 'install treated two custom mise configs as the same file'
ln -s 'login config' "$login_home/alias"
echo 'export MISE_CONFIG_DIR="$HOME/alias"' > "$login_home/.zshenv"
in_login_home install </dev/null > "$TEST_ROOT/install.out" 2>&1 || fail 'install rejected an alias for the login config'
if grep -Fq 'Note: login shells select' "$TEST_ROOT/install.out"; then fail 'install reported a symlink to the same config'; fi

mv "$login_home/.zprofile.local" "$login_home/.zshenv"
in_login_home install < /dev/null > "$TEST_ROOT/install.out" 2>&1 || fail 'install failed after moving the mise path to .zshenv'
if grep -Fq 'Note: login shells select' "$TEST_ROOT/install.out"; then fail 'install reported a mise path that every shell exports'; fi

echo 'scenario: install and both shell diagnostics honor the current home runtime directories'
mkdir "$install_home/custom data" "$install_home/custom config"
mv "$install_home/test-runtimes" "$install_home/custom data/"
touch "$install_home/mise.toml"
HOME="$install_home" XDG_DATA_HOME="$install_home/custom data" MISE_CONFIG_DIR="$install_home/custom config" \
  MISE_IGNORED_CONFIG_PATHS="$install_home/mise.toml" MISE_NODE_VERSION=caller-version MISE_PYTHON_VERSION=caller-version \
  MISE_ENV=caller-profile MISE_PROFILE=caller-profile MISE_ENVIRONMENT=caller-profile \
  GIT_CONFIG_GLOBAL="$install_home/custom-gitconfig" \
  in_install_home install < /dev/null > "$TEST_ROOT/install.out" 2>&1 || fail 'install or doctor ignored custom mise directories'
[[ -f "$install_home/custom-gitconfig" ]] || fail 'Git LFS setup ignored the current global Git config'
if grep -Fq 'Note: login shells select' "$TEST_ROOT/install.out"; then fail 'install reported a caller override as login-only'; fi
rm "$install_home/mise.toml"
grep -Fqx 'All doctor checks passed.' "$TEST_ROOT/install.out" || fail 'doctor did not complete with custom directories'
cmp "$install_home/.config/mise/config.toml" "$install_home/custom config/config.toml" || fail 'missing custom config was not seeded'
echo '# keep this edit' >> "$install_home/custom config/config.toml"
if HOME="$install_home" XDG_DATA_HOME="$install_home/custom data" MISE_CONFIG_DIR="$install_home/no-config" \
    in_install_home doctor > "$TEST_ROOT/doctor.out" 2>&1; then fail 'doctor ignored an empty active config directory'; fi
grep -Fq 'could not run the mise-managed node' "$TEST_ROOT/doctor.out" || fail 'doctor missed a missing active config'
cat > "$install_home/.zshenv" <<'EOF'
export XDG_DATA_HOME="$HOME/custom data" MISE_CONFIG_DIR="$HOME/custom config"
EOF
MISE_DATA_DIR="$TEST_ROOT/caller-only-data" in_install_home install < /dev/null > "$TEST_ROOT/install.out" ||
  fail 'install or doctor ignored the shell settings in the alternate home'
grep -Fxq '# keep this edit' "$install_home/custom config/config.toml" || fail 'install replaced custom config'
cat >> "$install_home/.zshenv" <<'EOF'
export MISE_GLOBAL_CONFIG_FILE="$HOME/explicit config/global.toml"
EOF
in_install_home install < /dev/null > "$TEST_ROOT/install.out" || fail 'install did not seed the explicit global config'
cmp "$install_home/.config/mise/config.toml" "$install_home/explicit config/global.toml" || fail 'wrong explicit config'
rm "$install_home/explicit config/global.toml"
ln -s missing "$install_home/explicit config/global.toml"
if in_install_home install < /dev/null > "$TEST_ROOT/install.out" 2>&1; then fail 'install succeeded with a dangling config link'; fi
[[ "$(readlink "$install_home/explicit config/global.toml")" == missing && ! -e "$install_home/explicit config/missing" ]] ||
  fail 'install modified a dangling global config link'
rm "$install_home/.zshenv"
mv "$install_home/custom data/test-runtimes" "$install_home/"

echo 'scenario: an interactive startup file cannot take over the runtime installation'
# Doctor starts its shells with MISE_OFFLINE set; only the runtime step would run this.
printf '%s\n' '[[ -n "${MISE_OFFLINE-}" ]] || exec /usr/bin/true' > "$install_home/.zshrc.local"
rm "$install_home/mise-installed"
in_install_home install < /dev/null > "$TEST_ROOT/install.out" 2>&1 || fail 'install failed with an interactive startup file'
[[ -f "$install_home/mise-installed" ]] || fail 'an interactive startup file replaced the runtime installation'
rm "$install_home/.zshrc.local"

printf '%s\n' 'preserve this edit' > "$install_home/.zshrc"
rm "$install_home/mise-installed"
if in_install_home install < /dev/null > /dev/null 2>&1; then
  fail 'install continued past an unanswered home conflict'
fi
[[ ! -e "$install_home/mise-installed" && "$(cat "$install_home/.zshrc")" == 'preserve this edit' ]] || fail 'install ignored a conflict'

echo 'scenario: quitting after an overwrite keeps its backup and stops the installation'
echo 'original ignore' > "$install_home/.config/git/ignore"
rm "$install_home/$keybindings"
if printf 'overwrite\nquit\n' | in_install_home install > "$TEST_ROOT/install.out" 2>&1; then
  fail 'install reported success after quit'
fi
[[ ! -e "$install_home/mise-installed" && ! -e "$install_home/$keybindings" ]] || fail 'install continued after quit'
grep -Fq 'Home apply stopped' "$TEST_ROOT/install.out" || fail 'install did not report the interruption'
in_install_home restore > /dev/null
[[ "$(cat "$install_home/.config/git/ignore")" == 'original ignore' && "$(cat "$install_home/.zshrc")" == 'preserve this edit' ]] || fail 'quit lost a partial apply or changed the unanswered file'

echo 'scenario: install accepts a skipped file and standalone doctor still reports its drift'
cp "$REPO_ROOT/home/dot_zshrc" "$install_home/.zshrc"
printf 'skip\n' | in_install_home install > "$TEST_ROOT/install.out" 2>&1 || fail 'skipping a healthy home file failed the install'
[[ -f "$install_home/mise-installed" && "$(cat "$install_home/.config/git/ignore")" == 'original ignore' ]] || fail 'install did not honor skip'
grep -Fqx 'kept: .config/git/ignore' "$TEST_ROOT/install.out" || fail 'install did not name the skipped path'
if in_install_home doctor > "$TEST_ROOT/doctor.out" 2>&1; then fail 'standalone doctor accepted the previous skip'; fi
grep -Fq 'home files differ: .config/git/ignore' "$TEST_ROOT/doctor.out" || fail 'doctor did not report the remaining drift'

echo 'scenario: a concurrent save to the skipped file is kept by install and restore'
printf '%s\n' 'concurrent ignore edit' > "$TEST_ROOT/new-ignore"
echo 'old zshrc' > "$install_home/.zshrc"
: > "$TEST_ROOT/race.out"
{ answer_after_prompt diff cp "$TEST_ROOT/new-ignore" "$install_home/.config/git/ignore" && printf 'skip\noverwrite\n'; } |
  in_install_home install > "$TEST_ROOT/race.out" 2>&1 || fail 'concurrent edit of a skipped file failed install'
grep -Fq 'diff --git a/.config/git/ignore b/.config/git/ignore' "$TEST_ROOT/race.out" || fail 'conflict preview omitted the file'
grep -Fqx 'kept: .config/git/ignore' "$TEST_ROOT/race.out" || fail 'install lost the skip decision'
in_install_home restore > /dev/null
cmp -s "$TEST_ROOT/new-ignore" "$install_home/.config/git/ignore" || fail 'restore replaced an edit to the skipped file'
[[ "$(cat "$install_home/.zshrc")" == 'old zshrc' ]] || fail 'restore missed the accepted write'
cp "$REPO_ROOT/home/dot_zshrc" "$install_home/.zshrc"

echo 'scenario: a skip does not hide another file edited while the prompt is open'
: > "$TEST_ROOT/race.out"
if answer_after_prompt skip cp "$install_home/.config/git/ignore" "$install_home/.config/ghostty/config.ghostty" |
    in_install_home install > "$TEST_ROOT/race.out" 2>&1; then
  fail 'install ignored a new home file difference'
fi
grep -Fq 'home files differ: .config/ghostty/config.ghostty' "$TEST_ROOT/race.out" || fail 'install did not name the new difference'

cp "$REPO_ROOT/home/dot_config/ghostty/config.ghostty" "$install_home/.config/ghostty/config.ghostty"
rm "$install_home/.config/git/ignore"
printf 'skip\n' | in_install_home install > "$TEST_ROOT/install.out" 2>&1 || fail 'install failed on a skipped deletion'
[[ ! -e "$install_home/.config/git/ignore" ]] || fail 'install recreated a file whose deletion was kept'
grep -Fqx 'kept: .config/git/ignore' "$TEST_ROOT/install.out" || fail 'install hid a skipped deletion'

echo 'scenario: skipping deleted VS Code directories keeps them absent and finishes the install'
# Only the two directories may prompt: put the skipped .config/git/ignore back first.
cp "$REPO_ROOT/home/dot_config/private_git/private_ignore" "$install_home/.config/git/ignore"
chmod 600 "$install_home/.config/git/ignore"
rm -r "$install_home/Library/Application Support/Code"
printf 'skip\nskip\n' | in_install_home install > "$TEST_ROOT/install.out" 2>&1 \
  || fail "install failed after the VS Code directories were skipped: $(tail -n 2 "$TEST_ROOT/install.out")"
[[ ! -e "$install_home/Library/Application Support/Code" ]] || fail 'install recreated VS Code directories whose deletion was kept'
for path in 'Library/Application Support/Code' "${keybindings%/*}" "$keybindings" "$settings"; do
  grep -Fqx "kept: $path" "$TEST_ROOT/install.out" || fail "install hid the skipped $path"
done

# A Java launcher on PATH and an installed pnpm whose executable fails must
# both be diagnosed. Node still runs from the target home's mise installation.
mv "$home/test-runtimes/java" "$prefix/bin/java"
printf '#!/bin/sh\nexit 1\n' > "$home/test-runtimes/pnpm"
if run_doctor > "$TEST_ROOT/doctor.out" 2>&1; then fail 'doctor passed with broken runtimes'; fi
for tool in pnpm java; do
  for label in "${shell_labels[@]}"; do
    grep -Fq "error: $label could not run the mise-managed $tool" "$TEST_ROOT/doctor.out" || fail "doctor missed a broken $tool in $label"
  done
done
mv "$prefix/bin/java" "$home/test-runtimes/java"
printf '#!/bin/sh\n[ "$1" = --version ]\n' > "$home/test-runtimes/pnpm"
echo 'scenario: doctor requires the compiler and launcher from one JDK'
mkdir "$home/other-jdk"
mv "$home/test-runtimes/javac" "$home/other-jdk/javac"
for jdk in incomplete mixed; do
  if [[ "$jdk" == mixed ]]; then ln -s ../other-jdk/javac "$home/test-runtimes/javac"; fi
  if run_doctor > "$TEST_ROOT/doctor.out" 2>&1; then fail "doctor accepted a $jdk JDK"; fi
  grep -Fq 'select a full JDK' "$TEST_ROOT/doctor.out" || fail "doctor did not explain the $jdk JDK"
  grep -Fqx 'ok: login shell runs the mise-managed java' "$TEST_ROOT/doctor.out" || fail 'the working Java launcher was rejected'
done
rm "$home/test-runtimes/javac"
mv "$home/other-jdk/javac" "$home/test-runtimes/javac"
echo 'scenario: doctor accepts mise shims and detects a shadowed tool in a non-login shell'
mkdir "$home/test-shims" "$home/test-shadow"
for tool in node pnpm java javac; do ln -s "$prefix/bin/mise" "$home/test-shims/$tool"; done
ln -s "$prefix/bin" "$home/relative-bin"
for dir in test-runtimes test-shims; do
  printf 'path=(%s relative-bin "$HOME/.local/bin" /usr/bin /bin /usr/sbin /sbin)\n' "$dir" > "$home/.zprofile.local"
  cp "$home/.zprofile.local" "$home/.zshrc.local"
  run_doctor > "$TEST_ROOT/doctor.out" 2>&1 || fail "doctor rejected relative PATH entries for mise and $dir"
done
rm "$home/.zprofile.local"
echo 'scenario: doctor verifies explicit command hashes without launching unrelated commands'
for hashed in '$HOME/test-runtimes/node' 'test-runtimes/node' '$HOME/test-shims/node'; do
  printf 'hash node="%s"\n' "$hashed" > "$home/.zshrc.local"
  run_doctor > "$TEST_ROOT/doctor.out" 2>&1 || fail 'doctor rejected a working mise command hash'
done
echo 'scenario: doctor accepts a literal runtime alias without interpreting shell expressions'
ln -s "$home/test-runtimes/node" "$prefix/alias-node"
printf '%s\n' 'alias node="$HOMEBREW_PREFIX/alias-node"' > "$home/.zshrc.local"
run_doctor > "$TEST_ROOT/doctor.out" 2>&1 || fail 'doctor rejected a literal alias for the managed runtime'
ln -s "$home/test-runtimes/node" "$prefix/node:22"
printf '%s\n' 'alias node="$HOMEBREW_PREFIX/node:22"' > "$home/.zshrc.local"
run_doctor > "$TEST_ROOT/doctor.out" 2>&1 || fail 'doctor rejected a colon in a literal alias path'
printf '%s\n' '#!/bin/sh' 'touch "$HOME/unexpected-cli-launch"' > "$home/test-shadow/node"
chmod +x "$home/test-shadow/node"
for shadow in 'hash node="$HOME/test-shadow/node"' 'hash node="$HOME/missing/node"' \
    'alias node="$HOMEBREW_PREFIX/bin/mise"' \
    'alias node="$HOMEBREW_PREFIX/alias-node --version"' 'alias node="test-runtimes/node"' \
    'alias node="$HOMEBREW_PREFIX/alias-node; touch \"\$HOME/unexpected-cli-launch\""' \
    'alias node="$HOME/test-shadow/node"' 'node() { touch "$HOME/unexpected-cli-launch"; }'; do
  printf '%s\n' "$shadow" > "$home/.zshrc.local"
  if run_doctor > "$TEST_ROOT/doctor.out" 2>&1; then fail 'doctor accepted a shadowed or missing Node command'; fi
  for label in 'login shell' 'non-login interactive shell'; do
    grep -Fq "error: $label could not run the mise-managed node" "$TEST_ROOT/doctor.out" || fail 'doctor missed the shadowed Node command'
  done
  [[ ! -e "$home/unexpected-cli-launch" ]] || fail 'doctor executed a shadowed Node command'
done
printf '%s\n' 'path=("$HOME/test-shims" $path)' > "$home/.zshrc.local"
run_doctor > "$TEST_ROOT/doctor.out" 2>&1 || fail 'doctor rejected working mise shims'
printf '%s\n' '[[ -o login ]] || path=("$HOME/test-shadow" $path)' >> "$home/.zshrc.local"
if run_doctor > "$TEST_ROOT/doctor.out" 2>&1; then fail 'doctor accepted a shadowed node'; fi
grep -Fq 'error: non-login interactive shell could not run the mise-managed node' "$TEST_ROOT/doctor.out" || fail 'doctor missed the shadowed node'
grep -Fqx 'ok: login shell runs the mise-managed node' "$TEST_ROOT/doctor.out" || fail 'doctor rejected the unaffected login shell'
rm "$home/.zshrc.local"
echo 'scenario: a login profile can shadow Node before interactive activation'
printf '%s\n' 'path=("$HOME/test-shadow" $path)' > "$home/.zprofile.local"
if run_doctor > "$TEST_ROOT/doctor.out" 2>&1; then fail 'doctor ignored a shadowed login shim'; fi
grep -Fq 'error: non-interactive login shell could not run the mise-managed node' "$TEST_ROOT/doctor.out" || fail 'doctor missed the shadowed login shim'
grep -Fqx 'ok: login shell runs the mise-managed node' "$TEST_ROOT/doctor.out" || fail 'interactive activation did not take precedence'
rm "$home/.zprofile.local"
rm "$prefix/bin/chezmoi"
if run_doctor > "$TEST_ROOT/doctor.out" 2>&1; then fail 'doctor passed without chezmoi'; fi
grep -q '^error: non-login interactive shell does not find chezmoi$' "$TEST_ROOT/doctor.out" || fail 'doctor did not name the missing chezmoi'
ln -s "$real_chezmoi" "$prefix/bin/chezmoi"
printf '%s\n' 'echo startup problem >&2' > "$home/.zshrc.local"
if run_doctor > "$TEST_ROOT/doctor.out" 2>&1; then fail 'doctor passed although a shell writes errors'; fi
grep -q 'writes errors while starting' "$TEST_ROOT/doctor.out" || fail 'doctor did not report the startup error'
rm "$home/.zshrc.local"
printf '%s\n' '# drift' >> "$home/.zshrc"
if run_doctor > "$TEST_ROOT/doctor.out" 2>&1; then fail 'doctor passed although a home file differs'; fi
grep -q '^error: home files differ' "$TEST_ROOT/doctor.out" || fail 'doctor did not report the differing home file'

# The package/PATH checks still pass, but the status command exits with no stdout.
rm "$prefix/bin/chezmoi"
cat > "$prefix/bin/chezmoi" <<'STUB'
#!/bin/sh
for arg do
  [ "$arg" != status ] || exit 1
done
exec "$DEVSETUP_TEST_CHEZMOI" "$@"
STUB
export DEVSETUP_TEST_CHEZMOI="$real_chezmoi"
chmod +x "$prefix/bin/chezmoi"
if run_doctor > "$TEST_ROOT/doctor.out" 2>&1; then fail 'doctor passed after chezmoi failed'; fi
grep -q '^error: could not check home files' "$TEST_ROOT/doctor.out" || fail 'doctor did not report the failing home file check'

echo 'All devsetup scenarios passed.'
