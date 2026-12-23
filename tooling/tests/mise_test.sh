#!/usr/bin/env bash
set -euo pipefail

unset CDPATH GREP_OPTIONS
SCRIPT_DIR="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" && /bin/pwd -P)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd -P)"
fail() { echo "test failed: $*" >&2; exit 1; }
config="$REPO_ROOT/home/dot_config/mise/config.toml"
grep -q '^idiomatic_version_file_enable_tools = \["node", "npm", "pnpm"\]$' "$config" || fail 'project version files are not enabled for node, npm and pnpm'
grep -q '^node = "lts"$' "$config" || fail 'the global Node default is not the LTS line'
grep -q '^java = "lts"$' "$config" || fail 'the global JDK default is not the LTS line'

# Bash 3.2 accepts cd "". Stop on mktemp failure before arming cleanup.
scratch="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/devsetup-mise-test.XXXXXX")" || exit 1
TEST_ROOT="$(cd -P -- "${scratch:?}" && /bin/pwd -P)" || exit 1
[[ "$TEST_ROOT" -ef "$scratch" && ! "$TEST_ROOT" -ef . ]] || exit 1
trap 'rm -rf -- "${TEST_ROOT:?}"' EXIT

# CI has already installed the real tools in a disposable home. Start an IDE-style
# login shell with an isolated PATH, no inherited Git credentials and no inherited SDKs.
if [[ $# -gt 0 ]]; then
  [[ $# -eq 2 && "$1" == --installed && "$2" == /* && -f "$2/.zprofile" ]] ||
    fail 'usage: mise_test.sh --installed /path/to/fresh/home'
  echo 'scenario: install and test a locked project in a login shell and its Git hook'
  env -i HOME="$2" HOMEBREW_PREFIX="${HOMEBREW_PREFIX:-/opt/homebrew}" PATH=/usr/bin:/bin:/usr/sbin:/sbin \
    MISE_OFFLINE=1 MISE_AUTO_INSTALL=0 CI=1 GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null \
    /bin/zsh -ls -- "$TEST_ROOT" <<'PROJECT'
set -euo pipefail
builtin cd -q -- "$1"
mkdir src library
node_version="$(node --version)"
pnpm_version="$(pnpm --version)"
echo "$node_version" > .nvmrc
cat > package.json <<JSON
{
  "private": true,
  "packageManager": "pnpm@$pnpm_version",
  "dependencies": {"sample-library": "file:library"},
  "scripts": {"test": "node src/test.cjs"}
}
JSON
# The pins match the installed defaults, so version strings alone cannot prove
# that mise picked up both project files.
for dir in . src; do
  (cd "$dir" && mise ls --current --json) | jq -e --arg root "$1" '
    .node[0].source.path == ($root + "/.nvmrc") and
    .pnpm[0].source.path == ($root + "/package.json")' >/dev/null ||
    { echo "Missing project version source in $dir" >&2; exit 1; }
done
echo '{"name":"sample-library","version":"1.0.0"}' > library/package.json
cat > src/test.cjs <<'JS'
const assert = require('node:assert/strict')
const fs = require('node:fs')
assert.equal(require('sample-library/package.json').version, '1.0.0')
assert.equal(process.version, fs.readFileSync('.nvmrc', 'utf8').trim())
assert.equal(fs.realpathSync(process.execPath), fs.realpathSync(process.env.EXPECTED_NODE))
JS
EXPECTED_NODE="$(mise which node)"
export EXPECTED_NODE
# pnpm 12 resolves its own pin when writing a lockfile with an empty cache.
# Only this preparation step needs registry metadata. Keep the install offline.
pnpm install --lockfile-only --ignore-scripts
pnpm install --offline --frozen-lockfile --ignore-scripts
pnpm test

git init --quiet --template=
mkdir -p .git/hooks
printf '%s\n' '#!/bin/sh' 'exec pnpm test' > .git/hooks/pre-commit
chmod +x .git/hooks/pre-commit
cd src
[[ "$(node --version)" == "$node_version" && "$(pnpm --version)" == "$pnpm_version" ]] ||
  { echo 'Wrong Node or pnpm version in the project subdirectory' >&2; exit 1; }
git hook run pre-commit

echo 'scenario: compile Java 17 source and run it with the selected JDK'
cat > Probe.java <<'JAVA'
class Probe {
  public static void main(String[] args) { System.out.print(System.getProperty("java.home")); }
}
JAVA
javac --release 17 Probe.java
[[ "$(java Probe)/bin/javac" -ef "$(mise which javac)" ]] ||
  { echo 'Project runtime and mise compiler use different JDKs' >&2; exit 1; }
PROJECT
  [[ -f "$TEST_ROOT/src/Probe.class" ]] || fail 'login shell exited before running the checks'
  exit 0
fi

mise_bin="${MISE_BIN:-}"
[[ -n "$mise_bin" ]] || mise_bin="$(command -v mise || true)"
if [[ -z "$mise_bin" ]] || ! command -v jq >/dev/null 2>&1; then
  echo 'skip: mise resolution scenarios (mise and jq are required; set MISE_BIN to an existing binary)'
  exit 0
fi
mise_bin="$(command -v "$mise_bin")" || fail 'MISE_BIN is not executable'

# A separate home keeps the real tools and settings out of the result, and
# offline mode keeps mise from fetching version lists.
home="$TEST_ROOT/home"
mkdir -p "$home/.config/mise" "$home/plain" "$home/web/src" "$home/npm-app/src" "$home/pinned-pm"
cp "$config" "$home/.config/mise/config.toml"
printf '24\n' > "$home/web/.nvmrc"
printf '%s\n' '{"name":"web","packageManager":"pnpm@10.32.1"}' > "$home/web/package.json"
printf '26.13.1\n' > "$home/npm-app/.node-version"
printf '%s\n' '{"name":"npm-app","packageManager":"npm@11.20.0"}' > "$home/npm-app/package.json"
printf '%s\n' '{"name":"pinned-pm","packageManager":"pnpm@8.6.5"}' > "$home/pinned-pm/package.json"

# requested TOOL DIRECTORY prints "<requested version> <source file>".
requested() {
  ( cd "$home/$2" && env -i HOME="$home" PATH=/usr/bin:/bin:/usr/sbin:/sbin MISE_OFFLINE=1 "$mise_bin" ls --current --json 2>/dev/null ) \
    | jq -r --arg tool "$1" '.[$tool][0] // empty | "\(.requested_version) \(.source.path)"'
}
expect() {
  local tool="$1" directory="$2" want="$3" got
  got="$(requested "$tool" "$directory")" || fail "mise could not list $tool in $directory"
  [[ "$got" == "$want" ]] || fail "$tool in $directory: expected '$want', got '$got'"
}

echo 'scenario: a directory that declares nothing gets the LTS defaults'
expect node plain "lts $home/.config/mise/config.toml"
expect java plain "lts $home/.config/mise/config.toml"

echo 'scenario: .nvmrc, .node-version and packageManager select the project versions, also in a subdirectory'
expect node web "24 $home/web/.nvmrc"
expect pnpm web "10.32.1 $home/web/package.json"
expect node web/src "24 $home/web/.nvmrc"
expect pnpm web/src "10.32.1 $home/web/package.json"
expect node npm-app "26.13.1 $home/npm-app/.node-version"
expect npm npm-app "11.20.0 $home/npm-app/package.json"
expect node npm-app/src "26.13.1 $home/npm-app/.node-version"
expect npm npm-app/src "11.20.0 $home/npm-app/package.json"

echo 'scenario: login shims and interactive activation select the project tools for Git hooks'
(
  # Register local executables so neither shell needs a tool download.
  cd "$home/web/src"
  prefix="$TEST_ROOT/brew"
  mkdir -p "$prefix/bin"
  ln -s "$mise_bin" "$prefix/bin/mise"
  cat > "$prefix/bin/brew" <<'BREW'
#!/bin/sh
echo 'export PATH="$HOMEBREW_PREFIX/bin:$PATH"'
BREW
  chmod +x "$prefix/bin/brew"
  cp "$REPO_ROOT/home/dot_zprofile" "$home/.zprofile"
  cp "$REPO_ROOT/home/dot_zshrc" "$home/.zshrc"
  project_env=(env -i HOME="$home" HOMEBREW_PREFIX="$prefix" PATH=/usr/bin:/bin:/usr/sbin:/sbin TERM=dumb
    MISE_OFFLINE=1 MISE_AUTO_INSTALL=0 GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null)
  for spec in pnpm@10.32.1 node@24.11.0; do
    tool="${spec%@*}"
    target="$TEST_ROOT/$spec"
    bin="$target"
    [[ "$tool" != node ]] || bin="$target/bin"
    mkdir -p "$bin"
    printf '#!/bin/sh\necho %s\n' "$spec" > "$bin/$tool"
    chmod +x "$bin/$tool"
    "${project_env[@]}" "$mise_bin" link "$spec" "$target"
  done
  "${project_env[@]}" "$mise_bin" reshim
  "${project_env[@]}" git init --quiet --template= ..
  mkdir -p ../.git/hooks
  cat > ../.git/hooks/pre-commit <<'HOOK'
#!/bin/sh
set -e
for tool in node pnpm; do
  case "$(command -v "$tool")" in "$HOME"/*) "$tool" --version ;; *) exit 1 ;; esac
done > .git/versions
HOOK
  chmod +x ../.git/hooks/pre-commit
  for mode in -lc -ic; do
    : > ../.git/versions
    "${project_env[@]}" zsh "$mode" 'git hook run pre-commit' || fail "Git hook failed in zsh $mode"
    [[ "$(cat ../.git/versions)" == $'node@24.11.0\npnpm@10.32.1' ]] || fail "wrong Git hook tool versions in zsh $mode"
  done
)

echo 'scenario: a project-local override takes precedence over .nvmrc in subdirectories'
printf '[tools]\nnode = "26.13.1"\n' > "$home/web/mise.local.toml"
expect node web/src "26.13.1 $home/web/mise.local.toml"
expect pnpm web/src "10.32.1 $home/web/package.json"

echo 'scenario: a project that pins only the package manager keeps the Node default'
expect node pinned-pm "lts $home/.config/mise/config.toml"
expect pnpm pinned-pm "8.6.5 $home/pinned-pm/package.json"

echo 'scenario: a machine-local file overrides the tracked default'
printf '[tools]\nnode = "22"\n' > "$home/.config/mise/config.local.toml"
expect node plain "22 $home/.config/mise/config.local.toml"
expect java plain "lts $home/.config/mise/config.toml"

seed_home="$TEST_ROOT/seed home"
mkdir -p "$seed_home"
echo 'scenario: a custom XDG config home reports the managed Git and Ghostty files'
xdg_layout() {
  env -i HOME="$seed_home" XDG_CONFIG_HOME="$1" /bin/zsh \
    "$REPO_ROOT/tooling/scripts/install-runtimes.zsh" --layout 2>"$TEST_ROOT/layout.err" | tail -n 1
}
[[ "$(xdg_layout "$seed_home/.config/")" == default && ! -s "$TEST_ROOT/layout.err" ]] || fail 'unexpected diagnostic for the default XDG config home'
[[ "$(xdg_layout "$seed_home/user config")" == custom ]] || fail 'wrong mise layout for a custom XDG config home'
grep -Fq 'Note: devsetup manages ~/.config/git/ignore and ~/.config/ghostty/config.ghostty' "$TEST_ROOT/layout.err" || fail 'custom XDG layout omitted active-file guidance'

# Empty tool lists exercise the real install command without any downloads.
printf '# global defaults\n' > "$TEST_ROOT/seed.toml"
echo 'scenario: layout only uses settings exported to mise'
printf '%s\n' 'MISE_CONFIG_DIR="$HOME/shell-only"' > "$seed_home/.zshenv"
[[ "$(xdg_layout "$seed_home/.config")" == default ]] || fail 'an unexported variable changed the layout'
rm "$seed_home/.zshenv"

echo 'scenario: a parent reference after a symlink can select a different config home'
mkdir -p "$seed_home/target/sub"
ln -s target/sub "$seed_home/link"
redirected="$seed_home/link/../.config"
[[ "$(xdg_layout "$redirected")" == custom && -s "$TEST_ROOT/layout.err" ]] || fail 'missed a redirected XDG config home'
env -i HOME="$seed_home" PATH="$PATH" MISE_OFFLINE=1 XDG_CONFIG_HOME="$redirected" /bin/zsh \
  "$REPO_ROOT/tooling/scripts/install-runtimes.zsh" "$mise_bin" "$TEST_ROOT/seed.toml"
cmp -s "$TEST_ROOT/seed.toml" "$seed_home/target/.config/mise/config.toml" || fail 'seed missed the physical config home'
[[ ! -e "$seed_home/.config/mise/config.toml" ]] || fail 'seed wrote a competing default config'

# mise releases before 2026.12.6 ignore MISE_TILDE_HOME and expand ~/ from HOME.
honors_tilde_home() {
  local probe="$TEST_ROOT/tilde probe"
  mkdir -p "$probe/alternate"
  printf '# probe\n' > "$probe/alternate/probe.toml"
  (cd "$probe" && env -i HOME="$probe" PATH="$PATH" MISE_OFFLINE=1 MISE_TILDE_HOME="$probe/alternate" \
    MISE_CONFIG_FILE='~/probe.toml' "$mise_bin" config ls --json) |
    jq -e --arg path "$probe/alternate/probe.toml" 'any(.[]; .path == $path)' >/dev/null
}
if honors_tilde_home; then
  echo 'scenario: mise and the seed agree on an explicit file under a custom tilde home'
  explicit_config="$seed_home/alternate/tools/global.toml"
  unused_config="$seed_home/tools/global.toml"
else
  echo 'skip: custom tilde home scenario (mise 2026.12.6 or later is required)'
  echo 'scenario: a legacy mise resolves the explicit file under HOME'
  explicit_config="$seed_home/tools/global.toml"
  unused_config="$seed_home/alternate/tools/global.toml"
fi
explicit_env=(env -i HOME="$seed_home" PATH="$PATH" MISE_OFFLINE=1 MISE_TILDE_HOME="$seed_home/alternate" MISE_CONFIG_FILE='~/tools/global.toml')
"${explicit_env[@]}" /bin/zsh "$REPO_ROOT/tooling/scripts/install-runtimes.zsh" "$mise_bin" "$TEST_ROOT/seed.toml"
cmp -s "$TEST_ROOT/seed.toml" "$explicit_config" || fail 'wrong config file for the installed mise'
[[ ! -e "$unused_config" ]] || fail 'seed wrote a second config that mise ignores'
(cd "$seed_home" && "${explicit_env[@]}" "$mise_bin" config ls --json) | jq -e --arg path "$explicit_config" 'any(.[]; .path == $path)' >/dev/null \
  || fail 'mise did not load the seeded global config'

echo 'scenario: an older mise keeps the default layout for a literal tilde config'
printf '%s\n' '#!/bin/sh' '[ "$1" = --version ] || exit 1' 'echo "2026.12.5 macos-arm64"' > "$TEST_ROOT/old-mise"
chmod +x "$TEST_ROOT/old-mise"
layout="$(env -i HOME="$seed_home" MISE_TILDE_HOME="$seed_home/alternate" MISE_CONFIG_FILE='~/.config/mise/config.toml' \
  /bin/zsh "$REPO_ROOT/tooling/scripts/install-runtimes.zsh" --layout "$TEST_ROOT/old-mise" | tail -n 1)"
[[ "$layout" == default ]] || fail 'the layout disagreed with a mise that ignores MISE_TILDE_HOME'

echo 'scenario: a newly seeded but ignored config produces an advisory'
ignored="$seed_home/ignored/global.toml"
env -i HOME="$seed_home" PATH="$PATH" MISE_OFFLINE=1 MISE_GLOBAL_CONFIG_FILE="$ignored" \
  MISE_IGNORED_CONFIG_PATHS="${ignored%/*}" /bin/zsh "$REPO_ROOT/tooling/scripts/install-runtimes.zsh" \
  "$mise_bin" "$TEST_ROOT/seed.toml" 2>"$TEST_ROOT/ignored.err"
grep -Fq "mise did not load $ignored" "$TEST_ROOT/ignored.err" || fail 'missing ignored config guidance'
cmp -s "$TEST_ROOT/seed.toml" "$ignored" || fail 'ignored seed was removed or changed'

echo 'scenario: only active custom mise configs prevent the initial seed'
run_seed() {
  env -i HOME="$seed_home" PATH="$PATH" MISE_OFFLINE=1 MISE_CONFIG_DIR="$1" MISE_ENV="${2:-}" \
    /bin/zsh "$REPO_ROOT/tooling/scripts/install-runtimes.zsh" "$mise_bin" "$TEST_ROOT/seed.toml"
}
inactive="$seed_home/.config"
mkdir -p "$inactive/mise"
# The old default is still read as a home project config in this layout.
touch "$inactive/mise/config.toml" "$inactive/backup.toml" "$inactive/config.work.toml"
run_seed "$inactive"
cmp -s "$TEST_ROOT/seed.toml" "$inactive/config.toml" || fail 'inactive files prevented seeding'

for active in mise.toml config.local.toml config.work.toml conf.d/extra.toml conf.d/bundle/mise.toml; do
  directory="$TEST_ROOT/active-${active//\//-}"
  mkdir -p "$(dirname "$directory/$active")"
  printf '# existing config\n' > "$directory/$active"
  run_seed "$directory" work
  [[ ! -e "$directory/config.toml" ]] || fail "seeded over active $active"
done

echo 'scenario: an alias from a startup file cannot change the seeded config'
printf '%s\n' "alias cat='echo aliased'" 'alias rm=false' > "$seed_home/.zshenv"
run_seed "$TEST_ROOT/aliased"
rm "$seed_home/.zshenv"
cmp -s "$TEST_ROOT/seed.toml" "$TEST_ROOT/aliased/config.toml" || fail 'a startup alias changed the seeded config'
[[ "$(ls -A "$TEST_ROOT/aliased")" == config.toml ]] || fail 'a startup alias left a temporary file beside the seed'

echo 'scenario: startup functions cannot replace file operations while seeding'
cat > "$seed_home/.zshenv" <<'EOF'
cat() { print -r -- '# decorated output' }
rm() { return 0 }
EOF
run_seed "$TEST_ROOT/wrapped"
cmp -s "$TEST_ROOT/seed.toml" "$TEST_ROOT/wrapped/config.toml" || fail 'a shell function changed the seeded config'
[[ "$(ls -A "$TEST_ROOT/wrapped")" == config.toml ]] || fail 'a shell function prevented seed cleanup'

echo 'scenario: a seed that cannot be copied leaves no partial file behind'
unseeded="$TEST_ROOT/unseeded"
if env -i HOME="$seed_home" PATH="$PATH" MISE_OFFLINE=1 MISE_CONFIG_DIR="$unseeded" /bin/zsh \
    "$REPO_ROOT/tooling/scripts/install-runtimes.zsh" "$mise_bin" "$TEST_ROOT/missing.toml" 2>/dev/null; then
  fail 'seeding from a missing source succeeded'
fi
[[ -d "$unseeded" && -z "$(ls -A "$unseeded")" ]] || fail 'a failed seed left files in the config directory'
rm "$seed_home/.zshenv"

echo 'All mise scenarios passed.'
