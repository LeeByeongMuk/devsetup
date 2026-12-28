#!/usr/bin/env bash
set -euo pipefail
unset CDPATH GREP_OPTIONS BASH_ENV
root="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
devsetup="$root/devsetup"
scratch="$(mktemp -d "${TMPDIR:-/tmp}/devsetup-selection.XXXXXX")"
test_root="$(cd -P -- "${scratch:?}" && pwd -P)"
[[ "$test_root" -ef "$scratch" && ! "$test_root" -ef . ]] || exit 1
trap 'rm -rf -- "${test_root:?}"' EXIT
fail() { echo "test failed: $*" >&2; exit 1; }
contains() { grep -Fq -- "$1" "$2" || fail "missing $1 in $2"; }
absent() { if grep -Fq -- "$1" "$2"; then fail "unexpected $1 in $2"; fi; }

prefix="$test_root/brew"
home="$test_root/target home"
apps="$test_root/Apps"
log="$test_root/log"
out="$test_root/summary"
tmp="$test_root/scratch space"
real_chezmoi="${CHEZMOI_BIN:-$(command -v chezmoi || true)}"
mkdir -p "$prefix/bin" "$test_root/caller" "$home" "$apps" "$log" "$tmp"
run() {
  env -i HOME="$test_root/caller" PATH="$prefix/bin:/usr/bin:/bin:/usr/sbin:/sbin" TERM=dumb \
    TMPDIR="$tmp" HOMEBREW_PREFIX="$prefix" DEVSETUP_HOME="$home" DEVSETUP_APPS_DIR="$apps" \
    CHEZMOI_BIN="$real_chezmoi" LOG="$log" "$devsetup" "$@"
}
cat > "$prefix/bin/brew" <<'SH'
#!/bin/sh
set -eu
[ -z "${LOG:-}" ] || echo "$1" >> "$LOG/calls"
case "$1" in
  --prefix) echo "$HOMEBREW_PREFIX" ;;
  --version) echo 'Homebrew test' ;;
  shellenv) echo 'export PATH="$HOMEBREW_PREFIX/bin:$PATH"' ;;
  bundle)
    [ "$3" = --no-upgrade ] || exit 1
    for last do :; done
    file="${last#--file=}"
    cat "$file" > "$LOG/$2-${file##*/}"
    echo "${HOMEBREW_BUNDLE_CASK_SKIP:-}" > "$LOG/skip-${file##*/}"
    [ ! -e "$LOG/fail-$2-${file##*/}" ] || exit 1 ;;
  *) exit 1 ;;
esac
SH
chmod +x "$prefix/bin/brew"

echo 'scenario: list pack and item names before bootstrapping or loading the target home'
run install --list </dev/null > "$out"
contains '@mobile  ·  모바일 네이티브 빌드  (선택 설치)' "$out"
contains '@runtime  ·  개발 런타임 · Expo  (기본 선택)' "$out"
contains 'mas-869223134  ·  KakaoTalk' "$out"
contains 'cocoapods  ·  CocoaPods' "$out"
contains 'vscode-keys' "$out"
contains 'dbaeumer.vscode-eslint' "$out"
[[ "$(grep -c '^@' "$out")" == 11 ]] || fail 'incomplete pack list'

echo 'scenario: defaults and the CLI preset preview without running setup'
run install --dry-run </dev/null > "$out"
contains 'Node.js + npm' "$out"
contains 'webstorm' "$out"
absent 'Android Studio' "$out"
absent 'Amphetamine' "$out"
run install --dry-run --cli-only </dev/null > "$out"
contains 'JDK' "$out"
absent 'webstorm' "$out"
run install --defaults --dry-run </dev/null > "$out"
contains '@home' "$out"
run install --only @mobile,git-lfs --dry-run > "$out"
contains 'Ruby + Bundler, CocoaPods (pod), Fastlane, Android Studio' "$out"
contains '함께 필요한 도구 · git' "$out"
absent 'Node.js' "$out"

echo 'scenario: change multiple packs, edit items, reject one invalid batch and restore defaults'
printf 'n\nd 8\n3,999\n1 2\n\nd 10\n2,3\n\n\n' | run install --interactive --dry-run > "$out" 2>"$log/menu"
contains '목록에 있는 번호' "$log/menu"
contains '[-] 모바일' "$log/menu"
contains 'doctor --only dbaeumer.vscode-eslint,esbenp.prettier-vscode,cocoapods,fastlane' "$out"
repeat="$(sed -n 's|^같은 항목 설치  ./devsetup install --only ||p' "$out")"
run install --only "$repeat" --dry-run > "$log/replayed"
cmp "$out" "$log/replayed" || fail 'replaying a selection changed the plan'
contains '함께 필요한 도구 · visual-studio-code' "$out"
absent 'Android Studio' "$out"
absent 'ms-ceintl' "$out"
printf 'a\nd 11\nr\n\nr\n\n' | run install --interactive --dry-run > "$out" 2>/dev/null
absent '@mobile' "$out"
absent '@optional' "$out"
contains '@editors' "$out"

echo 'scenario: exit, empty selection, EOF and bad arguments cause no writes or bootstrap'
for answer in 'q\n' 'n\n\n' 'd 10\nq\n' '\n\n' '\nb\nq\n'; do
  printf '%b' "$answer" | run install --interactive > "$out" 2>/dev/null
done
if printf '\n' | run install --interactive > "$out" 2>&1; then fail 'accepted EOF at confirmation'; fi
for value in '' 'unknown' '@unknown' 'uv,,git' 'uv,' ',uv' 'uv git' '$(touch x)' '*'; do
  if run install --only "$value" </dev/null > "$out" 2>&1; then fail "accepted item $value"; fi
done
if run install --interactive --cli-only </dev/null >"$out" 2>&1; then fail 'accepted two modes'; fi
if run doctor --mobile --only node > "$out" 2>&1; then fail 'accepted two doctor modes'; fi
if run doctor --mobile unknown > "$out" 2>&1; then fail 'accepted an unknown platform'; fi
if run doctor --mobile ios android > "$out" 2>&1; then fail 'accepted trailing platforms'; fi
if run install --list --only node > "$out" 2>&1; then fail 'accepted extra list arguments'; fi
if run doctor --list > "$out" 2>&1; then fail 'accepted list as a doctor mode'; fi
if run install --only > "$out" 2>&1; then fail 'accepted missing selection'; fi

echo 'scenario: a real terminal opens the chooser with no arguments'
env -i HOME="$test_root/caller" PATH="$prefix/bin:/usr/bin:/bin:/usr/sbin:/sbin" TERM=dumb \
    TMPDIR="$tmp" DEVSETUP_HOME="$home" LOG="$log" CLI="$devsetup" /bin/zsh -f <<'ZSH'
zmodload zsh/zpty || exit 1
zpty -b session '"$CLI" install'
seen=''
repeat 200; do
  if zpty -r session chunk; then
    seen+=$chunk
    if [[ "$seen" == *'환경팩 선택'* && "$seen" == *'> ' ]]; then
      zpty -w session q
    fi
    [[ "$seen" != *'설치를 취소했습니다.'* ]] || exit 0
  elif ! zpty -t session; then
    exit 1
  else
    sleep 0.05
  fi
done
exit 1
ZSH
[[ ! -e "$log/calls" && -z "$(ls -A "$home")" && -z "$(ls -A "$tmp")" ]] || fail 'preview or cancel wrote state'

if [[ "$(uname -sm)" != 'Darwin arm64' ]]; then
  echo 'skip: selected installation (Apple Silicon macOS only)'
  exit 0
fi
echo 'scenario: going back replaces the plan, and package-only installs leave the home alone'
echo 'exit 99' > "$home/.zshenv"
printf 'n\n10\n\nb\nn\nd 4\n2\n\n\ny\n' | run install --interactive > "$out" 2>"$log/menu" ||
  { tail -15 "$log/menu" >&2; fail 'interactive installation failed'; }
[[ "$(cat "$log/install-Brewfile")" == 'brew "uv"' ]] || fail 'selected extra CLI packages'
cmp "$log/install-Brewfile" "$log/check-Brewfile" || fail 'doctor checked other packages'
[[ ! -e "$log/install-Brewfile.mobile" && ! -e "$log/install-Brewfile.apps" ]] || fail 'used a stale selection'
[[ "$(ls -A "$home")" == .zshenv ]] || fail 'a package-only install wrote to the target home'
run install --only codex,cocoapods,mas-869223134 > "$out"
[[ "$(cat "$log/install-Brewfile")" == 'cask "codex"' ]] || fail 'lost CLI cask'
[[ "$(cat "$log/install-Brewfile.mobile")" == 'brew "cocoapods"' ]] || fail 'lost CocoaPods selection'
[[ "$(cat "$log/install-Brewfile.optional")" == 'mas "KakaoTalk", id: 869223134' ]] || fail 'wrong App Store item'
contains 'doctor --mobile ios' "$out"
contains 'install --only shell' "$out"
absent 'Android Studio' "$out"
touch "$log/fail-install-Brewfile.mobile"
if run install --only fastlane >"$out" 2>&1; then fail 'mobile failure reported success'; fi
rm "$log/fail-install-Brewfile.mobile" "$home/.zshenv"
[[ -z "$(ls -A "$tmp")" ]] || fail 'installation left a temporary plan'

echo 'scenario: select one extension without the full editor pack'
editor="$apps/Visual Studio Code.app/Contents"
mkdir -p "$editor/Resources/app/bin"
touch "$editor/Info.plist"
cat > "$editor/Resources/app/bin/code" <<'SH'
#!/bin/sh
case "$1" in
  --list-extensions) cat "$LOG/extensions" ;;
  --install-extension) [ "$#" = 2 ] && echo "$2" >> "$LOG/extensions" ;;
  *) exit 1 ;;
esac
SH
chmod +x "$editor/Resources/app/bin/code"
touch "$log/extensions"
run install --only dbaeumer.vscode-eslint > "$out"
[[ "$(cat "$log/install-Brewfile.apps")" == 'cask "visual-studio-code"' ]] || fail 'unexpected editor selection'
[[ "$(cat "$log/extensions")" == dbaeumer.vscode-eslint ]] || fail 'extra extension installed'
run doctor --only dbaeumer.vscode-eslint > "$out"
contains 'All doctor checks passed.' "$out"
mv "$log/extensions" "$log/saved-extensions"
if run doctor --only dbaeumer.vscode-eslint > "$out" 2>&1; then fail 'ignored an extension list failure'; fi
contains 'could not list VS Code extensions' "$out"
absent 'unbound variable' "$out"
[[ -z "$(ls -A "$tmp")" ]] || fail 'extension checks left a temporary Brewfile'

if [[ -z "$real_chezmoi" ]]; then
  echo 'skip: selected home and runtime scenarios (set CHEZMOI_BIN to an existing chezmoi)'
  exit 0
fi
echo 'scenario: a single runtime creates only its mise configuration and installs that runtime'
ln -s "$real_chezmoi" "$prefix/bin/chezmoi"
cat > "$prefix/bin/mise" <<'SH'
#!/bin/sh
case "$1" in
  install) echo "$*" >> "$HOME/runtime-log" ;;
  activate) echo 'export PATH="$HOMEBREW_PREFIX/bin:$PATH"' ;;
  which) echo "$HOMEBREW_PREFIX/bin/$2" ;;
  *) exit 1 ;;
esac
SH
for tool in node java javac; do
  printf '#!/bin/sh\n[ "$1" = --version ] || [ "$1" = -version ]\n' > "$prefix/bin/$tool"
done
chmod +x "$prefix/bin/mise" "$prefix/bin/node" "$prefix/bin/java" "$prefix/bin/javac"
run install --only node </dev/null > "$out"
contains 'All doctor checks passed.' "$out"
[[ "$(cat "$home/runtime-log")" == 'install node' ]] || fail 'mise installed unselected tools'
config="$home/.config/mise/config.toml"
contains 'node = "lts"' "$config"
absent 'java = ' "$config"
absent 'pnpm = ' "$config"
[[ ! -e "$home/.zshrc" && ! -e "$home/.config/git" && ! -e "$home/Library" ]] || fail 'runtime installed unrelated home files'
run install --only java </dev/null > "$out"
contains 'node = "lts"' "$config"
contains 'java = "lts"' "$config"
absent 'pnpm = ' "$config"
[[ "$(tail -1 "$home/runtime-log")" == 'install java' ]] || fail 'other runtimes reinstalled'
sed 's/java = "lts"/java = "temurin-17"/' "$config" > "$home/pinned.toml"
mv "$home/pinned.toml" "$config"
run install --only node </dev/null > "$out"
contains 'java = "temurin-17"' "$config"
run doctor --only node > "$out"
absent 'mise-managed java' "$out"

echo 'scenario: selected settings and shortcuts keep the original conflict and backup behavior'
run install --only shell,vscode-keys </dev/null > "$out"
[[ -f "$home/.zprofile" && -f "$home/.zshrc" && -f "$home/.config/devsetup/mobile.zsh" ]] || fail 'missing shell files'
settings="$home/Library/Application Support/Code/User"
[[ -f "$settings/keybindings.json" && ! -e "$settings/settings.json" ]] || fail 'seeded the wrong VS Code file'
[[ ! -e "$home/.config/ghostty" && ! -e "$home/.config/git" ]] || fail 'applied unrelated settings'
mkdir -p "$home/.config/git"
echo 'existing' > "$home/.config/git/ignore"
printf 'skip\n' | run install --only git-ignore > "$out" 2>&1
contains 'kept: .config/git/ignore' "$out"
[[ "$(cat "$home/.config/git/ignore")" == existing ]] || fail 'ignored skip'
printf 'overwrite\n' | run install --only git-ignore > "$out" 2>&1
contains 'Backup:' "$out"
run restore > "$out"
[[ "$(cat "$home/.config/git/ignore")" == existing ]] || fail 'restore lost original'
[[ -z "$(ls -A "$tmp")" ]] || fail 'did not remove installation scratch files'
echo 'All selection scenarios passed.'
