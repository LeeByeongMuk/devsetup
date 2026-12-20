#!/usr/bin/env bash
# Report files holding values this repository must not publish.
# Usage: scan-sensitive.sh [DIRECTORY]   (default: this repository)
# Only file names are printed; a matched value never is.
# Inherited xtrace would print the matches captured by search_except.
set +x
set -euo pipefail

unset CDPATH GREP_OPTIONS
SCRIPT_DIR="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" && /bin/pwd -P)"
requested="${1:-$SCRIPT_DIR/../..}"
[[ -d "$requested" ]] || { echo "error: not a directory: $requested" >&2; exit 2; }
root="$(cd -P -- "$requested" && /bin/pwd -P)" || exit 2
[[ "$root" -ef "$requested" ]] || { echo 'error: could not safely resolve scan directory' >&2; exit 2; }
command -v rg >/dev/null 2>&1 || { echo "error: ripgrep (rg) is required; run ./devsetup packages install" >&2; exit 2; }

failures=0
scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT
file_list="$scratch/paths"

# Git publishes the link text itself. Scan a private copy without following
# the link or opening a file outside the checkout.
add_link() {
  local link="$1" copy="$scratch/links/${1#"$root/"}"
  mkdir -p "${copy%/*}"
  readlink -n "$link" > "$copy"
  scan_paths+=("$copy")
}

# Check parent components without stripping a final newline from their names.
plain_parent() {
  local dir="${1%/*}"
  while [[ "$dir" != "$root" && "$dir" != "$scratch" ]]; do
    [[ "$dir" == /* && ! -L "$dir" ]] || return 1
    dir="${dir%/*}"
  done
}

# Git's index includes tracked files even if a later ignore rule matches them.
# Keep ignored, untracked machine settings out of the content scan.
scan_paths=("$root")
staged_paths=()
staged_blobs=()
if [[ "$(git -C "$root" rev-parse --is-inside-work-tree 2>/dev/null)" == true ]]; then
  git -C "$root" ls-files --cached --others --exclude-standard -z -- . > "$file_list"
  scan_paths=()
  while IFS= read -r -d '' path; do
    file="$root/$path"
    [[ -f "$file" || -L "$file" ]] || continue
    # A tracked directory may have been replaced locally with a symlink.
    plain_parent "$file" || continue
    if [[ -L "$file" ]]; then
      add_link "$file"
    else
      scan_paths+=("$file")
    fi
  done < "$file_list"

  # A partial commit can publish different bytes, a removed working file or
  # the old target of a link. Compare raw bytes, without applying Git filters.
  git -C "$root" diff --cached --relative --raw --no-abbrev --no-renames --diff-filter=AMT -z -- . > "$file_list"
  while IFS=' ' read -r -d '' _ mode _ blob _ && IFS= read -r -d '' path; do
    [[ "$mode" != 160000 ]] || continue # submodule, not a blob
    file="$root/$path"
    if [[ -L "$file" ]]; then file="$scratch/links/$path"; fi
    if [[ -f "$file" && ! -L "$file" ]] &&
       plain_parent "$file" &&
       [[ "$(git -C "$root" hash-object --no-filters -- "$file")" == "$blob" ]]; then
      continue
    fi
    staged_paths+=("[staged] ./$path")
    staged_blobs+=("$blob")
  done < "$file_list"
else
  find "$root" -name .git -prune -o -type l -print0 > "$file_list" || exit 2
  while IFS= read -r -d '' file; do add_link "$file"; done < "$file_list"
fi

# Escape only names that would otherwise span or overwrite report lines.
path_line() {
  local path="${1#"$scratch/links/"}"
  path="${path#"$root/"}"
  case "$path" in
    *$'\n'*|*$'\r'*) printf '%q\n' "$path" ;;
    *) printf '%s\n' "$path" ;;
  esac
}

report() {
  local message="$1" files="$2" file
  [[ -n "$files" ]] || return 0
  echo "error: $message" >&2
  while IFS= read -r file; do
    printf '  %s\n' "$file" >&2
  done <<< "$files"
  failures=$((failures + 1))
}

# Git already selected the paths above. In unpacked trees, .ignore and
# .rgignore must not hide files. Skip .git even when it is a worktree pointer.
# rg exits 1 when nothing matches; any higher status is a real failure.
search_tree() {
  local start status
  for ((start=0; start<${#scan_paths[@]}; start+=128)); do
    status=0
    rg --no-config --no-ignore --text --files-with-matches --hidden --glob '!.git' "$@" -- "${scan_paths[@]:start:128}" || status=$?
    [[ "$status" -le 1 ]] || { echo "error: the scan could not run" >&2; exit 2; }
  done
}

# Stream staged blobs, including link text. Drain the pipeline so a real
# read error cannot look like a successful match or an empty result.
search_index() {
  local allowed="$1" i
  local -a status
  shift
  for ((i=0; i<${#staged_paths[@]}; i++)); do
    if git -C "$root" cat-file blob "${staged_blobs[i]}" |
       rg --no-config --text --only-matching --no-filename --no-line-number "$@" |
       grep -Ev -- "$allowed" >/dev/null; then
      path_line "${staged_paths[i]}"
    else
      status=("${PIPESTATUS[@]}")
      [[ "${status[0]}" -eq 0 && "${status[1]}" -le 1 && "${status[2]}" -le 1 ]] ||
        { echo "error: the index scan could not run" >&2; exit 2; }
    fi
  done
}

search() {
  local file
  search_tree --null "$@" > "$file_list" || exit 2
  while IFS= read -r -d '' file; do path_line "$file"; done < "$file_list"
  search_index '^$' "$@"
}

# Files with a match that the allowed pattern does not explain.
search_except() {
  local pattern="$1" allowed="$2" file matches
  search_tree --null --regexp "$pattern" > "$file_list" || exit 2
  while IFS= read -r -d '' file; do
    matches="$(rg --no-config --text --only-matching --no-filename --no-line-number --regexp "$pattern" -- "$file")" || exit 2
    if grep -Evq -- "$allowed" <<< "$matches"; then
      path_line "$file"
    fi
  done < "$file_list"
  search_index "$allowed" --regexp "$pattern"
}

# Check even ignored files. Keep the sample exceptions as narrow as .gitignore.
sensitive_names() {
  local file name dir attribute i
  local -a attributes
  {
    find "$root" -name .git -prune -o \( -type f -o -type l \) -print0 || exit 2
    for ((i=0; i<${#staged_paths[@]}; i++)); do printf '%s\0' "${staged_paths[i]}"; done
  } |
  while IFS= read -r -d '' file; do
    # Git can ignore mixed-case credentials on a case-insensitive volume.
    shopt -s nocasematch
    name="${file##*/}"
    dir="${file%/*}"
    dir="${dir#"$root/"}"
    dir="${dir#'[staged] ./'}"
    if [[ "$file" == "$root/home/"* || "$file" == '[staged] ./home/'* ]]; then
      # Strip chezmoi file attributes in source order, retaining dot_ and
      # .tmpl for the exact sample exceptions and credential checks below.
      attributes=(create_ modify_ symlink_ encrypted_ private_ readonly_ empty_ executable_)
    else
      attributes=(private_)
    fi
    for attribute in "${attributes[@]}"; do
      case "$name" in "$attribute"*) name="${name#*_}" ;; esac
    done
    shopt -u nocasematch
    case "$name" in
      .env.example|.env.sample|.env.template|dot_env.example|dot_env.sample|dot_env.template) continue ;;
    esac
    # chezmoi renders a .tmpl source to the same credential file.
    shopt -s nocasematch
    case "$name" in *.tmpl) name="${name%.*}" ;; esac
    case "$name" in
      .env|.env.*|dot_env|dot_env.*|auth.json|credentials.json|cookies.json|*.pem|*.key|*.p12) ;;
      .claude.json|dot_claude.json) ;;
      hosts.yml)
        [[ "/$dir" == */.config/gh || "$dir" =~ ^home/(exact_)?(private_)?dot_config/(exact_)?(private_)?gh$ ]] || continue ;;
      config.json) [[ "/$dir" == */.docker || "$dir" =~ ^home/(exact_)?(private_)?dot_docker$ ]] || continue ;;
      argv.json) [[ "/$dir" == */.vscode || "$dir" =~ ^home/(exact_)?(private_)?dot_vscode$ ]] || continue ;;
      credentials) [[ "${file%/*}" == */.aws || "${file%/*}" == *dot_aws ]] || continue ;;
      *) continue ;;
    esac
    path_line "$file"
  done
}
files="$(sensitive_names)"
report "file names that usually hold secrets" "$files"

files="$(search --regexp '(\bsk-[A-Za-z0-9_-]{20,}|gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|(AKIA|ASIA)[0-9A-Z]{16}|xox[baprs]-[A-Za-z0-9-]{10,}|-----BEGIN (RSA |DSA |EC |OPENSSH |ENCRYPTED )?PRIVATE KEY-----)')"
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
  literal="$(printf '%s\n' "$account" | sed 's/[][\\.^$*+?(){}|]/\\&/g')"
  owner="(^|[^A-Za-z0-9_./-])(https?://)?github[.]com/$literal([^A-Za-z0-9_.-]|$)"
  files="$(search_except "$owner|$literal" "^($owner)\$")"
  report "the local account name" "$files"
fi

# Exempt SSH remotes with a repository path. A bare git mailbox is still mail.
host='[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}'
remote="(ssh://git@$host(:[0-9]+)?/|git@$host:)[^[:space:]]"
files="$(search_except "$remote|[A-Za-z0-9._%+-]+@$host" "^$remote\$")"
report "mail addresses" "$files"

files="$(search --regexp 'https?://[^\s/]+:[0-9]{2,5}')"
report "addresses with a port, which usually name a private server" "$files"

if [[ "$failures" -gt 0 ]]; then
  echo "$failures kind(s) of sensitive value found." >&2
  exit 1
fi
echo "No sensitive values found."
