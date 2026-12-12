#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd -P)"
fail() { echo "test failed: $*" >&2; exit 1; }
scan="$REPO_ROOT/tooling/scripts/scan-sensitive.sh"
bash -n "$scan"
command -v rg >/dev/null 2>&1 || { echo 'skip: sensitive value scenarios (ripgrep is not installed)'; exit 0; }
TEST_ROOT="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/devsetup-sensitive-test.XXXXXX")" && pwd -P)"
trap 'rm -rf "$TEST_ROOT"' EXIT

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
  printf '%s\n' 'Tools: node@lts, pnpm@10.32.1, npm:prettier@3.2.1, task-workflow-configuration-guide.'
} > "$root/docs/clean.md"
"$scan" "$root" > /dev/null || fail 'a clean tree was rejected'

expect_hit() {
  local name="$1" value="$2"
  printf '%s\n' "$value" > "$root/docs/fixture.txt"
  if "$scan" "$root" > "$TEST_ROOT/out" 2>&1; then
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

echo 'scenario: a NUL byte does not hide values in an unpacked tree'
printf 'header\0owner=some.person%sexample.org\n' "$at" > "$root/docs/binary"
if "$scan" "$root" > "$TEST_ROOT/out" 2>&1; then fail 'a value after a NUL was skipped'; fi
grep -Fqx '  docs/binary' "$TEST_ROOT/out" || fail 'the binary file was not named'
! grep -Fq 'some.person' "$TEST_ROOT/out" || fail 'the binary file contents were printed'
rm "$root/docs/binary"

echo 'scenario: a file name that usually holds secrets is reported'
mkdir -p "$root/home/private_dot_aws" "$root/home/dot_aws" "$root/.aws"
sensitive_paths=(
  credentials.json .env.local .env.production.sample home/private_dot_env
  home/dot_env.work.template home/private_dot_env.work.example
  .aws/credentials home/dot_aws/credentials.tmpl home/private_credentials.json.tmpl
  home/private_dot_aws/private_credentials home/private_dot_aws/private_credentials.tmpl
  home/private_auth.json.tmpl home/credentials.json.tmpl home/private_cookies.json home/signing.key.tmpl
)
for path in "${sensitive_paths[@]}"; do : > "$root/$path"; done
if "$scan" "$root" > "$TEST_ROOT/out" 2>&1; then fail 'sensitive file names were skipped'; fi
for path in "${sensitive_paths[@]}"; do
  grep -Fqx "  $path" "$TEST_ROOT/out" || fail "$path was not reported"
  rm "$root/$path"
done
touch "$root/.env.example" "$root/home/dot_env.template" "$root/home/private_dot_env.sample"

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
for path in "${sensitive_paths[@]}"; do
  git -C "$root" check-ignore -q -- "$path" || fail "Git did not ignore $path"
done
for path in .env.example home/dot_env.template home/private_dot_env.sample; do
  if git -C "$root" check-ignore -q -- "$path"; then fail "Git ignored $path"; fi
done
tracked="$root/.vscode/settings with spaces.json"
printf 'contact=some.person%sexample.org\n' "$at" > "$tracked"
"$scan" "$root" > /dev/null || fail 'ignored local editor settings were scanned'
git -C "$root" add -f -- "$tracked"
if "$scan" "$root" > "$TEST_ROOT/out" 2>&1; then fail 'a tracked but ignored file was skipped'; fi
grep -Fq '.vscode/settings with spaces.json' "$TEST_ROOT/out" || fail 'the tracked file was not named'
rm "$tracked"

echo 'scenario: link text is scanned without opening its target'
ln -s "${users_dir}/someone/notes" "$root/home/link"
git -C "$root" add -- home/link
if "$scan" "$root" > "$TEST_ROOT/out" 2>&1; then fail 'a link containing a home path was skipped'; fi
grep -Fqx '  home/link' "$TEST_ROOT/out" || fail 'the link was not named'
! grep -Fq "${users_dir}/someone" "$TEST_ROOT/out" || fail 'the link target was printed'
printf 'owner=some.person%sexample.org\n' "$at" > "$TEST_ROOT/external"
ln -sfn ../../external "$root/home/link"
"$scan" "$root" > /dev/null || fail 'the file outside the tree was read'

echo 'scenario: local ripgrep output settings do not disable detection'
printf '%s\n' '--quiet' > "$TEST_ROOT/rg.conf"
RIPGREP_CONFIG_PATH="$TEST_ROOT/rg.conf" expect_hit 'a mail address' "contact some.person${at}example.org"

"$scan" "$root" > /dev/null || fail 'the tree did not return to clean'
echo 'All sensitive value scenarios passed.'
