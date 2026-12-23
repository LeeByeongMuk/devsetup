#!/usr/bin/env bash
set -euo pipefail

unset CDPATH GREP_OPTIONS
SCRIPT_DIR="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" && /bin/pwd -P)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd -P)"
fail() { echo "test failed: $*" >&2; exit 1; }
scan="$REPO_ROOT/tooling/scripts/scan-sensitive.sh"
bash -n "$scan"
command -v rg >/dev/null 2>&1 || { echo 'skip: sensitive value scenarios (ripgrep is not installed)'; exit 0; }
# Bash 3.2 accepts cd "". Stop on mktemp failure before arming cleanup.
scratch="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/devsetup-sensitive-test.XXXXXX")" || exit 1
TEST_ROOT="$(cd -P -- "${scratch:?}" && /bin/pwd -P)" || exit 1
[[ "$TEST_ROOT" -ef "$scratch" && ! "$TEST_ROOT" -ef . ]] || exit 1
trap 'rm -rf -- "${TEST_ROOT:?}"' EXIT

# Hooks can export an absolute index or Git directory. Even git -C would
# write fixture entries there. Isolate fixture commands and the scanner.
unset BASH_ENV
for inherited in ${!GIT_@}; do unset "$inherited"; done
export HOME="$TEST_ROOT/home" XDG_CONFIG_HOME="$TEST_ROOT/xdg" GIT_CONFIG_NOSYSTEM=1
mkdir "$HOME" "$XDG_CONFIG_HOME"

root="$TEST_ROOT/tree"
mkdir -p "$root/docs" "$root/home"

# Fixture values are assembled from pieces so that this file stays clean.
users_dir='/Us''ers'
at='@'
colon=':'

echo 'scenario: ordinary text, placeholders and the home/ source directory pass'
{
  printf '%s\n' 'Settings live under $HOME/.config and ~/.local/bin.'
  printf '%s\n' 'Read "$REPO_ROOT/home/dot_zshrc" and ./home/dot_zprofile.'
  printf '%s\n' 'See https://example.com/tree/main/home/dot_zshrc for the layout.'
  printf '%s\n' "Clone with git${at}github.com${colon}owner/repo.git or https://github.com/$(id -un)/repo."
  printf '%s\n' "ssh://git${at}example.org/owner/repo.git"
  printf '%s\n' 'Tools: node@lts, pnpm@10.32.1, npm:prettier@3.2.1, task-workflow-configuration-guide.'
} > "$root/docs/clean.md"
"$scan" "$root" > /dev/null || fail 'a clean tree was rejected'

echo 'scenario: CDPATH cannot redirect a relative scan to a clean directory'
mkdir -p "$TEST_ROOT/other/tree"
touch "$root/.env"
if (cd "$TEST_ROOT" && CDPATH="$TEST_ROOT/other" "$scan" tree) > "$TEST_ROOT/out" 2>&1; then
  fail 'CDPATH hid a sensitive file'
fi
grep -Fqx '  .env' "$TEST_ROOT/out" || fail 'the relative scan missed the intended tree'
rm "$root/.env"

expect_hit() {
  local name="$1" value="$2"
  shift 2
  printf '%s\n' "$value" > "$root/docs/fixture.txt"
  if "$@" "$scan" "$root" > "$TEST_ROOT/out" 2>&1; then
    fail "$name was not detected"
  fi
  grep -Fq 'docs/fixture.txt' "$TEST_ROOT/out" || fail "$name: the file was not named"
  ! grep -Fq -- "$value" "$TEST_ROOT/out" || fail "$name: the value was printed"
  rm "$root/docs/fixture.txt"
}

echo 'scenario: each kind of sensitive value is reported by file name only'
expect_hit 'a home path' "cd ${users_dir}/someone/project"
expect_hit 'a home path in a URL' "file://${users_dir}/someone/notes.txt"
expect_hit 'a Linux home path' "export WORK=/ho""me/someone/work"
expect_hit 'a mail address' "contact some.person${at}example.org"
expect_hit 'a mail address under inherited tracing' "some.person${at}example.org" env SHELLOPTS=xtrace
expect_hit 'mail addressed to a Git account' "mailto:git${at}example.org"
expect_hit 'an address with a port' "http${colon}//build.example.org${colon}8080/job"
expect_hit 'a GitHub token' "token gh""p_$(printf 'a%.0s' 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24)"
expect_hit 'an API key' "key s""k-$(printf 'b%.0s' 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24)"
expect_hit 'a private key' "-----BEGIN ""OPENSSH PRIVATE KEY-----"
expect_hit 'an encrypted private key' "-----BEGIN ""ENCRYPTED PRIVATE KEY-----"
expect_hit 'the scanned directory itself' "source $root/home/file"
account="$(id -un)"
if [[ ${#account} -ge 4 ]]; then
  expect_hit 'the local account name' "owner = $account"
fi

echo 'scenario: only a complete GitHub owner name is exempt'
(
  mkdir "$TEST_ROOT/bin"
  printf '%s\n' '#!/bin/sh' 'echo dev.user' > "$TEST_ROOT/bin/id"
  chmod +x "$TEST_ROOT/bin/id"
  export PATH="$TEST_ROOT/bin:$PATH"
  printf '%s\n' 'devXuser https://github.com/dev.user/repo' > "$root/docs/owner"
  "$scan" "$root" > /dev/null || fail 'the account name was treated as a regular expression'
  rm "$root/docs/owner"
  expect_hit 'a different host' 'https://notgithub.com/dev.user/repo'
  expect_hit 'a longer owner name' 'https://github.com/dev.username/repo'
)

echo 'scenario: a NUL byte does not hide values in an unpacked tree'
printf 'header\0owner=some.person%sexample.org\n' "$at" > "$root/docs/binary"
if "$scan" "$root" > "$TEST_ROOT/out" 2>&1; then fail 'a value after a NUL was skipped'; fi
grep -Fqx '  docs/binary' "$TEST_ROOT/out" || fail 'the binary file was not named'
! grep -Fq 'some.person' "$TEST_ROOT/out" || fail 'the binary file contents were printed'
rm "$root/docs/binary"

echo 'scenario: ripgrep ignore files do not hide values in an unpacked tree'
for ignore in .ignore .rgignore; do
  printf '%s\n' 'docs/fixture.txt' > "$root/$ignore"
  expect_hit "$ignore rule" "contact some.person${at}example.org"
  rm "$root/$ignore"
done

echo 'scenario: an unreadable directory in an unpacked tree is a scan error, not a finding'
if [[ "$(id -u)" -ne 0 ]]; then
  mkdir "$root/docs/locked"
  chmod 000 "$root/docs/locked"
  code=0
  "$scan" "$root" > "$TEST_ROOT/out" 2>&1 || code=$?
  chmod 700 "$root/docs/locked"
  rmdir "$root/docs/locked"
  [[ "$code" -eq 2 ]] || fail "an incomplete scan of an unpacked tree exited with $code"
fi

echo 'scenario: a file name that usually holds secrets is reported'
mkdir -p "$root/home/private_dot_aws" "$root/home/dot_aws" "$root/.aws" "$root/docs/.AWS"
mkdir -p "$root/.config/gh" "$root/.docker" "$root/home/dot_config/private_gh" \
  "$root/home/private_dot_docker" "$root/home/dot_vscode" \
  "$root/home/private_dot_config/exact_gh" "$root/home/exact_private_dot_config/exact_private_gh" \
  "$root/home/dot_config/high" "$root/docs/demo_dot_docker" "$root/docs/demo_dot_vscode"
sensitive_paths=(
  credentials.json .env.local .env.production.sample home/private_dot_env
  home/dot_env.work.template home/private_dot_env.work.example
  .aws/credentials home/dot_aws/credentials.tmpl home/private_credentials.json.tmpl
  home/private_dot_aws/private_credentials home/private_dot_aws/private_credentials.tmpl
  home/private_auth.json.tmpl home/credentials.json.tmpl home/private_cookies.json home/signing.key.tmpl
  home/create_private_dot_env home/readonly_dot_env home/modify_dot_env.tmpl
  home/create_private_auth.json home/private_dot_aws/create_private_credentials.tmpl
  .claude.json .config/gh/hosts.yml .docker/config.json
  home/private_dot_claude.json.tmpl home/dot_config/private_gh/private_hosts.yml
  home/private_dot_config/exact_gh/private_hosts.yml home/exact_private_dot_config/exact_private_gh/hosts.yml
  home/private_dot_docker/config.json home/dot_vscode/argv.json
  home/private_dot_docker/private_config.json.tmpl home/dot_vscode/private_argv.json.tmpl
)
# The scanner covers attribute combinations beyond the common Git ignores.
source_paths=(
  home/create_private_readonly_dot_env.local home/symlink_dot_env.tmpl
  docs/.ENV.local docs/.env.Example docs/AUTH.JSON.TMPL docs/signing.PEM docs/.AWS/Credentials
  home/Create_Private_DOT_ENV.local
  home/dot_config/private_gh/create_private_hosts.yml.tmpl
)
for path in "${sensitive_paths[@]}" "${source_paths[@]}"; do : > "$root/$path"; done
if "$scan" "$root" > "$TEST_ROOT/out" 2>&1; then fail 'sensitive file names were skipped'; fi
for path in "${sensitive_paths[@]}" "${source_paths[@]}"; do
  grep -Fqx "  $path" "$TEST_ROOT/out" || fail "$path was not reported"
  rm "$root/$path"
done
safe_paths=(.env.example home/dot_env.template home/private_dot_env.sample home/create_private_dot_env.example
  docs/config.json docs/hosts.yml docs/argv.json
  home/dot_config/high/hosts.yml docs/demo_dot_docker/config.json docs/demo_dot_vscode/argv.json
  home/readonly_dot_env.template home/shared_auth.json docs/create_private_auth.json)
for path in "${safe_paths[@]}"; do touch "$root/$path"; done

echo 'scenario: hidden files are scanned and Git internals are not'
printf '%s\n' "path=${users_dir}/someone" > "$root/.hidden-config"
if "$scan" "$root" > "$TEST_ROOT/out" 2>&1; then fail 'a hidden file was skipped'; fi
rm "$root/.hidden-config"
printf '%s\n' "gitdir: ${users_dir}/someone/repo/.git/worktrees/tree" > "$root/.git"
"$scan" "$root" > /dev/null || fail 'the worktree pointer file was scanned'
rm "$root/.git"

echo 'scenario: ignore rules apply only to untracked file contents'
git -C "$root" init -q
mkdir "$root/.vscode"
cp "$REPO_ROOT/.gitignore" "$root/.gitignore"
for path in "${sensitive_paths[@]}" home/private_dot_kimi/config.toml home/dot_kimi-code/bin/kimi; do
  git -C "$root" check-ignore -q -- "$path" || fail "Git did not ignore $path"
done
for path in "${safe_paths[@]}"; do
  if git -C "$root" check-ignore -q -- "$path"; then fail "Git ignored $path"; fi
done
tracked="$root/.vscode/settings with spaces.json"
printf 'contact=some.person%sexample.org\n' "$at" > "$tracked"
"$scan" "$root" > /dev/null || fail 'ignored local editor settings were scanned'
git -C "$root" add -f -- "$tracked"
if "$scan" "$root" > "$TEST_ROOT/out" 2>&1; then fail 'a tracked but ignored file was skipped'; fi
grep -Fq '.vscode/settings with spaces.json' "$TEST_ROOT/out" || fail 'the tracked file was not named'
git -C "$root" rm -q --cached -- "$tracked"
rm "$tracked"

echo 'scenario: a trailing newline in a Git directory name cannot hide its files'
odd_dir=$'docs/with spaces\n'
mkdir "$root/$odd_dir"
printf 'contact=some.person%sexample.org\n' "$at" > "$root/$odd_dir/note"
if "$scan" "$root" > "$TEST_ROOT/out" 2>&1; then fail 'a newline hid a sensitive file'; fi
printf -v escaped '%q' "$odd_dir/note"
grep -Fqx "  $escaped" "$TEST_ROOT/out" || fail 'the path was split across report lines'
rm "$root/$odd_dir/note"

echo 'scenario: link text is scanned without opening its target'
ln -s "${users_dir}/someone/notes" "$root/home/link"
git -C "$root" add -- home/link
if "$scan" "$root" > "$TEST_ROOT/out" 2>&1; then fail 'a link containing a home path was skipped'; fi
grep -Fqx '  home/link' "$TEST_ROOT/out" || fail 'the link was not named'
! grep -Fq "${users_dir}/someone" "$TEST_ROOT/out" || fail 'the link target was printed'
printf 'owner=some.person%sexample.org\n' "$at" > "$TEST_ROOT/external"
ln -sfn ../../external "$root/home/link"
git -C "$root" add -- home/link
"$scan" "$root" > /dev/null || fail 'the file outside the tree was read'

echo 'scenario: staged contents, names and link targets survive working tree edits'
# A hook may select an alternate index. Only that index holds the old values.
index="$TEST_ROOT/alternate index"
printf 'header\0contact=some.person%sexample.org\n' "$at" > "$tracked"
staged_name='home/private_dot_aws/Create_Private_Credentials.TMPL'
touch "$root/.aws/credentials" "$root/$staged_name"
ln -sfn "${users_dir}/someone/notes" "$root/home/link"
GIT_INDEX_FILE="$index" git -C "$root" add -f -- "$tracked" .aws/credentials home/link "$staged_name"
printf 'clean\n' > "$tracked"
rm "$root/.aws/credentials" "$root/$staged_name"
ln -sfn ../../external "$root/home/link"
"$scan" "$root" > /dev/null || fail 'an unrelated index was scanned'
status=0
GIT_INDEX_FILE="$index" "$scan" "$root" > "$TEST_ROOT/out" 2>&1 || status=$?
[[ "$status" == 1 ]] || fail 'the selected Git index was not checked'
for path in '.vscode/settings with spaces.json' .aws/credentials home/link "$staged_name"; do
  grep -Fqx "  [staged] ./$path" "$TEST_ROOT/out" || fail "missing staged path: $path"
done
! grep -Fq -e 'some.person' -e "${users_dir}/someone" "$TEST_ROOT/out" || fail 'staged values were printed'

echo 'scenario: local ripgrep output settings do not disable detection'
printf '%s\n' '--quiet' > "$TEST_ROOT/rg.conf"
RIPGREP_CONFIG_PATH="$TEST_ROOT/rg.conf" expect_hit 'a mail address' "contact some.person${at}example.org"

"$scan" "$root" > /dev/null || fail 'the tree did not return to clean'
echo 'All sensitive value scenarios passed.'
