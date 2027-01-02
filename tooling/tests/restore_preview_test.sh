#!/usr/bin/env bash
set -euo pipefail
unset CDPATH BASH_ENV
root="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && /bin/pwd -P)"
scratch="$(mktemp -d "${TMPDIR:-/tmp}/devsetup-preview.XXXXXX")" || exit 1
scratch="$(cd -P -- "$scratch" && /bin/pwd -P)" || exit 1
trap 'rm -rf -- "${scratch:?}"' EXIT
fail() { echo "test failed: $*" >&2; exit 1; }
home="$scratch/target home"
state="$scratch/external state"
output="$scratch/output"
mkdir -p "$home" "$scratch/caller"
restore() {
  env -i HOME="$scratch/caller" DEVSETUP_HOME="$home" XDG_STATE_HOME="$state" \
    PATH=/usr/bin:/bin:/usr/sbin:/sbin "$root/devsetup" restore "$@" > "$output" 2>&1
}
rejected() {
  if restore "$@"; then fail "unexpected restore success"; fi
  ! grep -Eq '^(Preview backup|Pre-restore files|would |restored:)' "$output" || fail 'started before checking the whole backup'
}
expect_line() { grep -Fxq "$1" "$output" || { cat "$output"; fail "missing $1"; }; }
snapshot() {
  (cd "$scratch" && find 'target home' 'external state' -exec stat -f '%i %p %Fm %N' {} \; | LC_ALL=C sort &&
    find 'target home' 'external state' -type f -exec cksum {} \; | LC_ALL=C sort &&
    find 'target home' 'external state' -type l -exec readlink {} \; | LC_ALL=C sort)
}

echo 'scenario: a missing backup and malformed arguments cause no writes'
rejected --dry-run
grep -q 'no backup found' "$output" || fail 'missing backup had no diagnostic'
rejected --dry-run --dry-run
rejected --dryrun
rejected first second --dry-run
rejected '' --dry-run
rejected --dry-run ../escape
[[ ! -e "$state" && -z "$(ls -A "$home")" ]] || fail 'preview initialized state'

echo 'scenario: preview covers all actions without changing files, modes, locks or links'
id="$(printf '%s' "$home" | shasum -a 256 | cut -d' ' -f1)"
base="$state/devsetup/homes/$id"
name=20261020-050600
backup="$base/backups/$name"
mkdir -p "$home/folder" "$backup/files/new folder"
printf 'touch "$HOME/startup-ran"\n' > "$home/.zshenv"
printf 'PRIVATE_CURRENT\n' > "$home/current"
printf 'PRIVATE_ORIGINAL\n' > "$backup/files/current"
printf 'MISSING_FILE_TEXT\n' > "$backup/files/new folder/notes"
printf 'same\n' > "$backup/files/same"
printf 'left alone\n' > "$home/added"
ln -s gone-target "$home/dangling"
ln -s old-target "$backup/files/dangling"
chmod 600 "$backup/files/current" "$backup/files/new folder/notes" "$backup/files/same"
chmod 755 "$home/folder"
cp -p "$backup/files/same" "$home/same"
{
  printf 'file\t600\tcurrent\nfile\t0600\tnew folder/notes\nlink\t-\tdangling\n'
  printf 'file\t600\tsame\ndir\t700\tfolder\nnew\t-\tadded\n'
} > "$backup/manifest.tsv"
snapshot > "$scratch/before"
restore --dry-run
expect_line "Preview backup: $name"
expect_line 'would save current entry and restore file: current'
expect_line 'would restore missing file: new folder/notes'
expect_line 'would save current entry and restore link: dangling'
expect_line 'already restored: same'
expect_line 'would restore mode 700: folder'
expect_line 'left in place (added by apply): added'
expect_line "Preview only. To restore this backup: ./devsetup restore $name"
! grep -Eq 'PRIVATE_|MISSING_FILE_TEXT|old-target|gone-target|Pre-restore files' "$output" || fail 'leaked entry information'
cp "$output" "$scratch/expected"
restore --dry-run "$name"
cmp "$scratch/expected" "$output" || fail 'explicit preview differs'
restore "$name" --dry-run
cmp "$scratch/expected" "$output" || fail 'trailing option differs'
snapshot > "$scratch/after"
cmp "$scratch/before" "$scratch/after" || fail 'changed the destination or state'
[[ ! -e "$scratch/caller/startup-ran" && ! -e "$home/startup-ran" ]] || fail 'launched a startup file'

echo 'scenario: interrupted or unsafe backups never produce an actionable preview'
mkdir "$base/backups/.pending.unfinished"
rejected --dry-run
grep -q 'Interrupted backup' "$output" || fail 'pending snapshot went unreported'
restore --dry-run "$name"
cmp "$scratch/expected" "$output" || fail 'could not preview an explicit completed backup'
rmdir "$base/backups/.pending.unfinished"
cp "$backup/manifest.tsv" "$scratch/good"
printf 'file\t600\tmissing\n' >> "$backup/manifest.tsv"
rejected --dry-run "$name"
rejected --dry-run
cp "$scratch/good" "$backup/manifest.tsv"
ln -s "$scratch/caller" "$home/new folder"
rejected --dry-run "$name"
[[ ! -e "$scratch/caller/notes" ]] || fail 'followed a linked parent'
unlink "$home/new folder"
mkfifo "$base/home.lock"
rejected --dry-run
grep -q 'cannot lock' "$output" || fail 'unsafe state lock was ignored'
unlink "$base/home.lock"

echo 'scenario: a real restore in a disposable home matches the preview'
restore "$name"
saved="$(sed -n 's/^Pre-restore files: //p' "$output")"
[[ "$saved" == "$base"/before-restore.* && "$(cat "$saved/current")" == PRIVATE_CURRENT ]] || fail 'lost replaced file'
[[ "$(readlink "$saved/dangling")" == gone-target && "$(readlink "$home/dangling")" == old-target ]] || fail 'wrong links'
[[ "$(cat "$home/current")" == PRIVATE_ORIGINAL && "$(cat "$home/new folder/notes")" == MISSING_FILE_TEXT ]] || fail 'wrong files'
[[ "$(stat -f %Lp "$home/folder")" == 700 && "$(cat "$home/added")" == 'left alone' ]] || fail 'wrong mode or added file'
[[ ! -e "$saved/new folder" && ! -e "$saved/same" ]] || fail 'saved entries that did not need replacing'
restore --dry-run
expect_line 'already restored: current'
expect_line 'already restored: new folder/notes'
expect_line 'already restored: dangling'
! grep -q 'would save' "$output" || fail 'preview suggested another recovery copy'

echo 'scenario: a fresh preview catches edits after the previous preview'
expect_line 'already restored: same'
# Same size and timestamp as the original. The other file only changes mode.
printf 'edit\n' > "$home/same"
touch -r "$backup/files/same" "$home/same"
chmod 640 "$home/current"
printf 'keep\n' > "$home/unlisted"
chmod 640 "$home/unlisted"
snapshot > "$scratch/before"
restore --dry-run "$name"
expect_line 'would save current entry and restore file: same'
expect_line 'would save current entry and restore file: current'
snapshot > "$scratch/after"
cmp "$scratch/before" "$scratch/after" || fail 'second preview wrote to the destination or state'

restore "$name"
latest="$(sed -n 's/^Pre-restore files: //p' "$output")"
[[ "$latest" == "$base"/before-restore.* && "$latest" != "$saved" ]] || fail 'missing separate recovery directory'
[[ "$(cat "$latest/same")" == edit && "$(stat -f %Lp "$latest/current")" == 640 ]] || fail 'lost changes made after preview'
cmp "$backup/files/same" "$home/same" || fail 'same-size edit survived restore'
cmp "$backup/files/current" "$home/current" || fail 'mode-only edit changed content'
[[ "$(stat -f %Lp "$home/current")" == 600 ]] || fail 'original mode was not restored'
[[ "$(cat "$saved/current")" == PRIVATE_CURRENT ]] || fail 'lost the earlier recovery copy'
[[ "$(cat "$home/unlisted")" == keep && "$(stat -f %Lp "$home/unlisted")" == 640 ]] || fail 'changed unlisted file'
restore "$name" --dry-run
expect_line 'already restored: same'
expect_line 'already restored: current'
! grep -q 'would save' "$output" || fail 'suggested saving the same files again'
echo 'All restore preview scenarios passed.'
