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
  printf '%s\n' 'Tools: node@lts, pnpm@10.32.1, npm:prettier@3.2.1, task-runner-configuration-guide.'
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
expect_hit 'the scanned directory itself' "source $root/home/file"
account="$(id -un)"
if [[ ${#account} -ge 4 ]]; then
  expect_hit 'the local account name' "owner = $account"
fi

echo 'scenario: a file name that usually holds secrets is reported'
: > "$root/credentials.json"
if "$scan" "$root" > "$TEST_ROOT/out" 2>&1; then fail 'credentials.json was not reported'; fi
grep -Fq 'credentials.json' "$TEST_ROOT/out" || fail 'the secret-bearing file was not named'
rm "$root/credentials.json"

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
printf '.vscode/\n' > "$root/.gitignore"
tracked="$root/.vscode/settings with spaces.json"
printf 'contact=some.person%sexample.org\n' "$at" > "$tracked"
"$scan" "$root" > /dev/null || fail 'ignored local editor settings were scanned'
git -C "$root" add -f -- "$tracked"
if "$scan" "$root" > "$TEST_ROOT/out" 2>&1; then fail 'a tracked but ignored file was skipped'; fi
grep -Fq '.vscode/settings with spaces.json' "$TEST_ROOT/out" || fail 'the tracked file was not named'
rm "$tracked"

"$scan" "$root" > /dev/null || fail 'the tree did not return to clean'

echo 'scenario: history mode names the commit behind a mail, a message and a file that was later removed'
repo="$TEST_ROOT/history"
mkdir "$TEST_ROOT/git-home" "$repo"
noreply="12345+tester${at}users.noreply.github.com"
# Nothing from the caller's Git settings: no identity, signing or hooks.
history_git() { env -i HOME="$TEST_ROOT/git-home" PATH="$PATH" GIT_CONFIG_NOSYSTEM=1 git -C "$repo" "$@"; }
# commit_as MAIL MESSAGE records what is staged and prints the commit id.
commit_as() {
  history_git -c user.name=tester -c user.email="$1" commit -q --allow-empty -m "$2"
  history_git rev-parse --short=7 HEAD
}
history_git init -q
printf '%s\n' 'Settings live under $HOME/.config.' > "$repo/notes.md"
history_git add notes.md
clean="$(commit_as "$noreply" 'docs: add notes')"
"$scan" --history "$repo" > /dev/null || fail 'a clean history was rejected'

exposed="$(commit_as "some.person${at}example.org" 'docs: keep the notes')"
worded="$(commit_as "$noreply" "docs: copy from ${users_dir}/someone/notes")"
# An ignore rule in the history must not hide a file that was committed anyway.
printf 'contact.txt\n' > "$repo/.gitignore"
printf 'contact=some.person%sexample.org\n' "$at" > "$repo/contact.txt"
history_git add -f .gitignore contact.txt
added="$(commit_as "$noreply" 'docs: add a contact')"
history_git rm -q contact.txt
commit_as "$noreply" 'docs: drop the contact' > /dev/null
"$scan" "$repo" > /dev/null || fail 'the working tree of the history fixture is not clean'
if "$scan" --history "$repo" > "$TEST_ROOT/out" 2>&1; then fail 'a history with sensitive values passed'; fi
for field in author committer; do
  grep -Fxq "  $exposed ($field)" "$TEST_ROOT/out" || fail "the commit with a personal $field mail was not named"
done
grep -Fxq "  messages/$worded" "$TEST_ROOT/out" || fail 'the commit with a home path in its message was not named'
grep -Fxq "  files/$added/contact.txt" "$TEST_ROOT/out" || fail 'the commit that added the removed file was not named'
! grep -Fq 'some.person' "$TEST_ROOT/out" || fail 'history mode printed a value'
[[ "$(grep -c "$clean" "$TEST_ROOT/out")" == 0 ]] || fail 'history mode reported the clean commit'

echo 'scenario: history mode scans only the revisions it is given'
"$scan" --history "$repo" "$clean" > /dev/null || fail 'a clean revision range was rejected'
"$scan" --history "$repo" HEAD~1..HEAD > /dev/null || fail 'the last clean commit was rejected'
if "$scan" --history "$repo" "$added" > /dev/null 2>&1; then fail 'a range ending in a sensitive commit passed'; fi
if "$scan" --history "$repo" no-such-revision > /dev/null 2>&1; then fail 'an unknown revision passed'; fi

echo 'All sensitive value scenarios passed.'
