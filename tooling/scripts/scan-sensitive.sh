#!/usr/bin/env bash
# Report files and commits holding values this repository must not publish.
# Usage: scan-sensitive.sh [DIRECTORY]                          files (default: this repository)
#        scan-sensitive.sh --history [DIRECTORY [REVISION...]]  commits (default: every ref)
# Only file names and commit ids are printed; a matched value never is.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
history=0
if [[ "${1:-}" == --history ]]; then
  history=1
  shift
fi
root="${1:-$SCRIPT_DIR/../..}"
[[ -d "$root" ]] || { echo "error: not a directory: $root" >&2; exit 2; }
root="$(cd "$root" && pwd -P)"
command -v rg >/dev/null 2>&1 || { echo "error: ripgrep (rg) is required; run ./devsetup packages install" >&2; exit 2; }

# A pushed commit stays reachable from its pull request, so history is checked
# too. Write out what each commit introduced and scan that copy with the file
# rules below: files/<commit>/<path> is a file as that commit first held it,
# messages/<commit> is its message.
if [[ "$history" -eq 1 ]]; then
  [[ $# -eq 0 ]] || shift
  revisions=("$@")
  [[ ${#revisions[@]} -gt 0 ]] || revisions=(--all)
  git -C "$root" rev-parse --git-dir >/dev/null 2>&1 || { echo "error: not a Git repository: $root" >&2; exit 2; }
  commits="$(git -C "$root" rev-list --reverse "${revisions[@]}" --)" || { echo "error: could not list the commits" >&2; exit 2; }
  work="$(mktemp -d "${TMPDIR:-/tmp}/devsetup-history.XXXXXX")"
  trap 'rm -rf "$work"' EXIT
  mkdir -p "$work/scan/messages" "$work/scan/files"
  : > "$work/seen"
  at='@'
  identities=''
  count=0
  while IFS= read -r commit; do
    [[ -n "$commit" ]] || continue
    count=$((count + 1))
    short="$(git -C "$root" rev-parse --short=7 "$commit")"
    # GitHub's noreply addresses are the only mail a commit may carry.
    for field in author committer; do
      mail="$(git -C "$root" log -1 --format="%${field:0:1}e" "$commit")"
      case "$mail" in
        *"${at}users.noreply.github.com"|"noreply${at}github.com") ;;
        *) identities+="  $short ($field)"$'\n' ;;
      esac
    done
    git -C "$root" log -1 --format=%B "$commit" > "$work/scan/messages/$short"
    git -C "$root" ls-tree -r -z "$commit" > "$work/tree"
    while IFS= read -r -d '' entry; do
      # Each entry is "<mode> <type> <object>" and the path after a tab.
      meta="${entry%%$'\t'*}"
      path="${entry#*$'\t'}"
      object="${meta##* }"
      [[ "$meta" == *' blob '* ]] || continue
      if grep -Fxq -- "$object $path" "$work/seen"; then continue; fi
      printf '%s\n' "$object $path" >> "$work/seen"
      mkdir -p "$work/scan/files/$short/$(dirname "$path")"
      git -C "$root" cat-file blob "$object" > "$work/scan/files/$short/$path"
    done < "$work/tree"
  done <<< "$commits"
  found=0
  if [[ -n "$identities" ]]; then
    echo "error: commits whose author or committer mail is not a GitHub noreply address" >&2
    printf '%s' "$identities" >&2
    found=1
  fi
  "$SCRIPT_DIR/scan-sensitive.sh" "$work/scan" >/dev/null || found=1
  [[ "$found" -eq 0 ]] || exit 1
  echo "No sensitive values found in $count commit(s)."
  exit 0
fi

failures=0
file_list="$(mktemp)"
trap 'rm -f "$file_list"' EXIT

# Git's index includes tracked files even if a later ignore rule matches them.
# Keep ignored, untracked machine settings out of the content scan.
scan_paths=("$root")
if [[ "$(git -C "$root" rev-parse --is-inside-work-tree 2>/dev/null)" == true ]]; then
  git -C "$root" ls-files --cached --others --exclude-standard -z -- . > "$file_list"
  scan_paths=()
  while IFS= read -r -d '' path; do
    file="$root/$path"
    [[ -f "$file" && ! -L "$file" ]] || continue
    # A tracked directory may have been replaced locally with a symlink.
    [[ "$(cd "${file%/*}" && pwd -P)" == "${file%/*}" ]] || continue
    scan_paths+=("$file")
  done < "$file_list"
fi

report() {
  local message="$1" files="$2" file
  [[ -n "$files" ]] || return 0
  echo "error: $message" >&2
  while IFS= read -r file; do
    echo "  ${file#"$root/"}" >&2
  done <<< "$files"
  failures=$((failures + 1))
}

# Files that match, skipping Git internals but not other hidden files. In a
# linked worktree .git is a file that names the main checkout's path.
# rg exits 1 when nothing matches; any higher status is a real failure.
search() {
  local start status
  for ((start=0; start<${#scan_paths[@]}; start+=128)); do
    status=0
    rg --files-with-matches --hidden --glob '!.git' "$@" -- "${scan_paths[@]:start:128}" || status=$?
    [[ "$status" -le 1 ]] || { echo "error: the scan could not run" >&2; exit 2; }
  done
}

# Files with a match that the allowed pattern does not explain.
search_except() {
  local pattern="$1" allowed="$2" file matches
  search --null --regexp "$pattern" > "$file_list" || exit 2
  while IFS= read -r -d '' file; do
    matches="$(rg --only-matching --no-filename --no-line-number --regexp "$pattern" -- "$file")" || exit 2
    if grep -Evq -- "$allowed" <<< "$matches"; then
      printf '%s\n' "$file"
    fi
  done < "$file_list"
  return 0
}

files="$(find "$root" -path "$root/.git" -prune -o -type f \( -name '.env' -o -name 'auth.json' -o -name 'credentials.json' -o -name 'cookies.json' -o -name '*.pem' -o -name '*.key' -o -name '*.p12' \) -print)"
report "file names that usually hold secrets" "$files"

files="$(search --regexp '(\bsk-[A-Za-z0-9_-]{20,}|gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|AKIA[0-9A-Z]{16}|xox[baprs]-[A-Za-z0-9-]{10,}|-----BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY-----)')"
report "possible secret values" "$files"

files="$(search --fixed-strings --regexp "$root")"
report "the absolute path of this checkout" "$files"

# A home path starts a path: the home/ source directory of this repository
# always follows a name, a dot or a variable and is left alone.
files="$(search --regexp '(^|[^A-Za-z0-9_.$}-])/(Users|home)/[A-Za-z0-9._-]+')"
report "absolute home paths; write \$HOME or ~ instead" "$files"

# The account name of whoever runs the scan. A GitHub owner URL may carry the
# same name on purpose. Very short names would match ordinary words.
account="$(id -un)"
if [[ ${#account} -ge 4 ]]; then
  files="$(search_except "(github\\.com/)?$account" "^github\\.com/$account\$")"
  report "the local account name" "$files"
fi

# An SSH remote such as git@host is not a mail address.
files="$(search_except '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}' '^git@')"
report "mail addresses" "$files"

files="$(search --regexp 'https?://[^\s/]+:[0-9]{2,5}')"
report "addresses with a port, which usually name a private server" "$files"

if [[ "$failures" -gt 0 ]]; then
  echo "$failures kind(s) of sensitive value found." >&2
  exit 1
fi
echo "No sensitive values found."
