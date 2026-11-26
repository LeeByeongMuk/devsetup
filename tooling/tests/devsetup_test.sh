#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd -P)"
TEST_ROOT="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/devsetup-cli-test.XXXXXX")" && pwd -P)"
trap 'rm -rf "$TEST_ROOT"' EXIT
fail() { echo "test failed: $*" >&2; exit 1; }
devsetup="$REPO_ROOT/devsetup"
bash -n "$devsetup"
# Each scenario states its own settings; nothing leaks in from the caller.
real_chezmoi="${CHEZMOI_BIN:-}"
unset CHEZMOI_BIN BREW HOMEBREW_PREFIX HOMEBREW_NO_AUTO_UPDATE DEVSETUP_HOME DEVSETUP_BREW_INSTALLER XDG_STATE_HOME
# The system PATH alone, as on a new Mac. It also selects the bash macOS ships.
clean_path='/usr/bin:/bin:/usr/sbin:/sbin'
nowhere="$TEST_ROOT/no-homebrew"
export DEVSETUP_TEST_ARGS="$TEST_ROOT/args"
has_argument() { grep -Fxq -- "$1" "$DEVSETUP_TEST_ARGS"; }
mode_of() { stat -f '%Lp' "$1"; }

echo 'scenario: help lists the commands and an unknown command fails'
# Output is captured before it is searched: a reader that stops early would
# otherwise fail the writer under pipefail.
output="$("$devsetup" help)"
grep -q 'packages check' <<< "$output" || fail 'help does not list packages check'
output="$("$devsetup")"
grep -q '^Usage:' <<< "$output" || fail 'running without a command did not print the usage'
if "$devsetup" frobnicate > /dev/null 2>&1; then fail 'an unknown command was accepted'; fi

stub_brew="$TEST_ROOT/stub-brew"
cat > "$stub_brew" <<'STUB'
#!/bin/sh
printf '%s\n' "$@" > "$DEVSETUP_TEST_ARGS"
printf '%s\n' "auto-update=${HOMEBREW_NO_AUTO_UPDATE-unset}" >> "$DEVSETUP_TEST_ARGS"
STUB
chmod +x "$stub_brew"

echo 'scenario: package commands pick a Brewfile, never upgrade, and a check does not update Homebrew'
env PATH="$clean_path" BREW="$stub_brew" "$devsetup" packages check
for value in bundle check --no-upgrade "--file=$REPO_ROOT/Brewfile" auto-update=1; do
  has_argument "$value" || fail "packages check did not pass $value"
done
env PATH="$clean_path" BREW="$stub_brew" "$devsetup" packages install apps
for value in bundle install --no-upgrade "--file=$REPO_ROOT/Brewfile.apps" auto-update=unset; do
  has_argument "$value" || fail "packages install apps did not pass $value"
done
if has_argument check; then fail 'packages install ran a check'; fi
: > "$DEVSETUP_TEST_ARGS"
if env PATH="$clean_path" BREW="$stub_brew" "$devsetup" packages upgrade > /dev/null 2>&1; then fail 'an unknown package action was accepted'; fi
if env PATH="$clean_path" BREW="$stub_brew" "$devsetup" packages check games > /dev/null 2>&1; then fail 'an unknown package group was accepted'; fi
[[ ! -s "$DEVSETUP_TEST_ARGS" ]] || fail 'a rejected package command reached brew'
if env PATH="$clean_path" HOMEBREW_PREFIX="$nowhere" "$devsetup" packages check > /dev/null 2> "$TEST_ROOT/error"; then
  fail 'packages check passed without Homebrew'
fi
grep -q 'devsetup bootstrap' "$TEST_ROOT/error" || fail 'a missing Homebrew does not point to bootstrap'

echo 'scenario: bootstrap leaves an installed Homebrew alone and installs a missing one'
output="$(env PATH="$clean_path" BREW="$stub_brew" "$devsetup" bootstrap)"
grep -q 'already installed' <<< "$output" || fail 'bootstrap did not notice the installed Homebrew'
if [[ "$(uname -s)" == Darwin && "$(uname -m)" == arm64 ]]; then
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
  output="$(env PATH="$clean_path" HOMEBREW_PREFIX="$new_prefix" DEVSETUP_BREW_INSTALLER="$TEST_ROOT/installer" "$devsetup" bootstrap)" \
    || fail 'bootstrap failed with a working installer'
  [[ -x "$new_prefix/bin/brew" ]] || fail 'bootstrap did not run the installer'
  grep -q 'Homebrew is ready: Homebrew test shellenv=applied' <<< "$output" || fail 'bootstrap did not apply brew shellenv in the same run'
  printf '#!/bin/bash\nexit 0\n' > "$TEST_ROOT/broken-installer"
  if env PATH="$clean_path" HOMEBREW_PREFIX="$nowhere" DEVSETUP_BREW_INSTALLER="$TEST_ROOT/broken-installer" "$devsetup" bootstrap > /dev/null 2>&1; then
    fail 'bootstrap reported success although Homebrew is still missing'
  fi
else
  echo 'skip: bootstrap installer scenario (Apple Silicon macOS only)'
fi

echo 'scenario: home commands hand chezmoi separate source, home and state paths'
stub_chezmoi="$TEST_ROOT/stub-chezmoi"
cat > "$stub_chezmoi" <<'STUB'
#!/bin/sh
printf '%s\n' "$@" > "$DEVSETUP_TEST_ARGS"
STUB
chmod +x "$stub_chezmoi"
mkdir "$TEST_ROOT/stub-home"
env PATH="$clean_path" DEVSETUP_HOME="$TEST_ROOT/stub-home" XDG_STATE_HOME="$TEST_ROOT/stub-state" CHEZMOI_BIN="$stub_chezmoi" "$devsetup" diff
for value in --source "$REPO_ROOT" --destination "$TEST_ROOT/stub-home" \
  "$TEST_ROOT/stub-state/devsetup/chezmoi/config.toml" "$TEST_ROOT/stub-state/devsetup/chezmoi/state.boltdb" \
  "$TEST_ROOT/stub-state/devsetup/chezmoi/cache" --less-interactive --no-tty diff; do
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

[[ -n "$real_chezmoi" ]] || real_chezmoi="$(command -v chezmoi || true)"
if [[ -z "$real_chezmoi" ]]; then
  echo 'skip: apply, backup and restore scenarios (set CHEZMOI_BIN to an existing chezmoi)'
  exit 0
fi
real_chezmoi="$(command -v "$real_chezmoi")" || fail 'CHEZMOI_BIN is not executable'
run_home() {
  env PATH="$clean_path" HOMEBREW_PREFIX="$nowhere" DEVSETUP_HOME="$home" XDG_STATE_HOME="$home/.local/state" CHEZMOI_BIN="$real_chezmoi" "$devsetup" "$@"
}
managed=(.zprofile .zshrc .tmux.conf .config/ghostty/config.ghostty .config/mise/config.toml .config/git/ignore
  "Library/Application Support/Code/User/keybindings.json")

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
# Only home/ is the source: nothing else from the checkout may land in a home.
[[ "$(ls -A "$home" | LC_ALL=C sort | tr '\n' ' ')" == '.config .local .tmux.conf .zprofile .zshrc Library ' ]] \
  || fail "apply wrote entries beyond the managed home files: $(ls -A "$home" | tr '\n' ' ')"
[[ -z "$(run_home diff)" && -z "$(run_home status)" ]] || fail 'the second diff is not empty'
output="$(run_home apply < /dev/null)"
grep -q 'already match' <<< "$output" || fail 'the second apply did not report a matching home'
[[ ! -d "$home/.local/state/devsetup/backups" ]] || fail 'apply to an empty home made a backup'
for path in .agents .claude .codex .gemini; do
  [[ ! -e "$home/$path" ]] || fail "apply created $path, which dotagents owns"
done
[[ "$(mode_of "$home/Library")" == 700 && "$(mode_of "$home/Library/Application Support")" == 700 ]] || fail 'Library was not created private'
[[ "$(mode_of "$home/.config/git")" == 700 && "$(mode_of "$home/.config/git/ignore")" == 600 ]] || fail 'the Git ignore file was not created private'

echo 'scenario: existing files survive a skip, are backed up before an overwrite and come back on restore'
home="$TEST_ROOT/existing home"
mkdir -p "$home/.config/git" "$home/Library/Application Support"
chmod 700 "$home/.config/git" "$home/Library" "$home/Library/Application Support"
printf '%s\n' 'export EXISTING=kept' > "$home/.zshrc"
chmod 600 "$home/.zshrc"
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
[[ -f "$home/.tmux.conf" ]] || fail 'skipping conflicts kept apply from adding new files'
backups="$home/.local/state/devsetup/backups"
[[ "$(mode_of "$backups")" == 700 ]] || fail 'the backup directory is readable by others'
first_backup="$(run_home backups)"
[[ -n "$first_backup" && "$first_backup" != *$'\n'* ]] || fail 'the first apply did not record exactly one backup'
cmp -s "$TEST_ROOT/zshrc-before" "$backups/$first_backup/files/.zshrc" || fail 'the backup does not hold the original .zshrc'
[[ "$(mode_of "$backups/$first_backup/files/.zshrc")" == 600 ]] || fail 'the backup did not keep the mode of .zshrc'
[[ -L "$backups/$first_backup/files/.zprofile" ]] || fail 'the backup followed the linked .zprofile instead of saving the link'

printf 'all-overwrite\n' | run_home apply > "$TEST_ROOT/apply.out" 2>&1 || fail "apply with overwrite failed: $(tail -n 2 "$TEST_ROOT/apply.out")"
cmp -s "$REPO_ROOT/home/dot_zshrc" "$home/.zshrc" || fail 'overwrite did not install the managed .zshrc'
[[ ! -L "$home/.zprofile" ]] || fail 'overwrite left the linked .zprofile'
[[ -z "$(run_home status)" ]] || fail 'status is not empty after overwriting'
[[ "$(mode_of "$home/Library")" == 700 && "$(mode_of "$home/.config/git")" == 700 ]] || fail 'apply loosened a private directory'
[[ "$(run_home backups | wc -l | tr -d ' ')" == 2 ]] || fail 'the overwrite did not make its own backup'

run_home restore > "$TEST_ROOT/restore.out" || fail 'restore of the latest backup failed'
cmp -s "$TEST_ROOT/zshrc-before" "$home/.zshrc" || fail 'restore did not bring back the content of .zshrc'
[[ "$(mode_of "$home/.zshrc")" == 600 ]] || fail 'restore did not bring back the mode of .zshrc'
[[ -L "$home/.zprofile" && "$(readlink "$home/.zprofile")" == profile-source ]] || fail 'restore did not bring back the linked .zprofile'
[[ "$(cat "$home/.config/git/ignore")" == '# my own ignore rules' ]] || fail 'restore did not bring back the Git ignore file'
grep -q '^restored: .zshrc$' "$TEST_ROOT/restore.out" || fail 'restore did not list .zshrc'
output="$(run_home restore "$first_backup")"
grep -q '^left in place (added by apply): .tmux.conf$' <<< "$output" || fail 'restore did not name the files apply added'
[[ -f "$home/.tmux.conf" ]] || fail 'restore removed a file apply added'
if run_home restore ../backups > /dev/null 2>&1; then fail 'restore accepted a path'; fi
if run_home restore 19700101-000000 > /dev/null 2>&1; then fail 'restore accepted an unknown backup'; fi

echo 'scenario: a file edited after apply is not replaced without an answer'
home="$TEST_ROOT/empty home"
printf '%s\n' '# edited by hand' >> "$home/.tmux.conf"
cp "$home/.tmux.conf" "$TEST_ROOT/tmux-edited"
if run_home apply < /dev/null > /dev/null 2>&1; then fail 'apply replaced an edited file without asking'; fi
cmp -s "$TEST_ROOT/tmux-edited" "$home/.tmux.conf" || fail 'an unanswered conflict changed the edited file'
printf 'overwrite\n' | run_home apply > /dev/null 2>&1 || fail 'apply did not accept an overwrite answer'
[[ -z "$(run_home status)" ]] || fail 'status is not empty after resolving the edit'

if ! command -v zsh >/dev/null 2>&1; then
  echo 'skip: doctor scenario (zsh is not installed)'
  echo 'All devsetup scenarios passed.'
  exit 0
fi
echo 'scenario: doctor passes on an applied home and names what is missing'
prefix="$TEST_ROOT/doctor-prefix"
mkdir -p "$prefix/bin"
cat > "$prefix/bin/brew" <<STUB
#!/bin/sh
case "\$1" in
  shellenv) echo 'export PATH="$prefix/bin\${PATH+:\$PATH}";' ;;
  bundle) exit 0 ;;
esac
STUB
printf '#!/bin/sh\nexit 0\n' > "$prefix/bin/tmux"
printf '#!/bin/sh\nexit 0\n' > "$prefix/bin/mise"
chmod +x "$prefix/bin/brew" "$prefix/bin/tmux" "$prefix/bin/mise"
ln -s "$real_chezmoi" "$prefix/bin/chezmoi"
run_doctor() {
  env PATH="$clean_path" HOMEBREW_PREFIX="$prefix" DEVSETUP_HOME="$home" XDG_STATE_HOME="$home/.local/state" "$devsetup" doctor
}
run_doctor > "$TEST_ROOT/doctor.out" 2>&1 || fail "doctor failed on an applied home: $(grep '^error' "$TEST_ROOT/doctor.out" | head -n 3)"
grep -q '^ok: non-login interactive shell finds tmux$' "$TEST_ROOT/doctor.out" || fail 'doctor did not check tmux in a non-login shell'
grep -q '^ok: login shell has ~/.local/bin on PATH once$' "$TEST_ROOT/doctor.out" || fail 'doctor did not check ~/.local/bin'
rm "$prefix/bin/tmux"
if run_doctor > "$TEST_ROOT/doctor.out" 2>&1; then fail 'doctor passed without tmux'; fi
grep -q '^error: non-login interactive shell does not find tmux$' "$TEST_ROOT/doctor.out" || fail 'doctor did not name the missing tmux'
printf '#!/bin/sh\nexit 0\n' > "$prefix/bin/tmux"
chmod +x "$prefix/bin/tmux"
printf '%s\n' 'echo startup problem >&2' > "$home/.zshrc.local"
if run_doctor > "$TEST_ROOT/doctor.out" 2>&1; then fail 'doctor passed although a shell writes errors'; fi
grep -q 'writes errors while starting' "$TEST_ROOT/doctor.out" || fail 'doctor did not report the startup error'
rm "$home/.zshrc.local"
printf '%s\n' '# drift' >> "$home/.zshrc"
if run_doctor > "$TEST_ROOT/doctor.out" 2>&1; then fail 'doctor passed although a home file differs'; fi
grep -q '^error: home files differ' "$TEST_ROOT/doctor.out" || fail 'doctor did not report the differing home file'

echo 'All devsetup scenarios passed.'
