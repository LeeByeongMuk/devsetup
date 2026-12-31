#!/usr/bin/env bash
set -euo pipefail
unset BASH_ENV  # Keep child shells from loading the caller's startup file.

unset CDPATH GREP_OPTIONS
SCRIPT_DIR="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" && /bin/pwd -P)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd -P)"
failures=0

ok() { echo "ok: $*"; }
bad() { echo "error: $*" >&2; failures=$((failures + 1)); }

required=(
  AGENTS.md README.md docs/manual-setup.md docs/TODO.md LICENSE .github/workflows/check.yml
  Makefile .gitignore .chezmoiroot Brewfile Brewfile.apps Brewfile.mobile Brewfile.optional devsetup
  home/.chezmoiignore home/dot_zprofile home/dot_zshrc
  home/dot_config/ghostty/config.ghostty
  "home/dot_config/ghostty/themes/Herdr Paper"
  "home/dot_config/ghostty/themes/Herdr Graphite"
  tooling/scripts/macos.swift
  home/dot_config/mise/config.toml home/dot_config/devsetup/mobile.zsh
  home/dot_config/private_git/private_ignore
  tooling/scripts/install-runtimes.zsh tooling/scripts/doctor-mobile.zsh tooling/scripts/install-plan.sh
  tooling/scripts/doctor-web.mjs tooling/tests/web_test.sh tooling/tests/web.test.mjs
  tooling/scripts/check.sh tooling/scripts/scan-sensitive.sh
  tooling/tests/devsetup_test.sh tooling/tests/restore_preview_test.sh tooling/tests/shell_test.sh
  tooling/tests/mobile_test.sh tooling/tests/selection_test.sh
  tooling/tests/mise_test.sh tooling/tests/sensitive_test.sh
  "home/private_Library/private_Application Support/private_Code/User/keybindings.json"
  "home/private_Library/private_Application Support/private_Code/User/settings.json"
)
missing=0
for path in "${required[@]}"; do
  [[ -f "$REPO_ROOT/$path" ]] || { bad "missing required file: $path"; missing=1; }
done
[[ "$missing" -eq 1 ]] || ok "required files exist"

if [[ -x "$REPO_ROOT/devsetup" ]]; then
  ok "devsetup is executable"
else
  bad "devsetup is not executable"
fi

syntax=0
for script in "$REPO_ROOT/devsetup" "$REPO_ROOT"/tooling/scripts/*.sh "$REPO_ROOT"/tooling/tests/*.sh; do
  bash -n "$script" || { bad "shell syntax failed: ${script#"$REPO_ROOT/"}"; syntax=1; }
done
if command -v zsh >/dev/null 2>&1; then
  for script in "$REPO_ROOT"/tooling/scripts/*.zsh "$REPO_ROOT/home/dot_config/devsetup/mobile.zsh" "$REPO_ROOT/home/dot_zprofile" "$REPO_ROOT/home/dot_zshrc"; do
    zsh -n "$script" || { bad "zsh syntax failed: ${script#"$REPO_ROOT/"}"; syntax=1; }
  done
fi
if [[ "$(uname -s)" == Darwin ]]; then
  # Keep compiler output out of the user's home, including read-only homes.
  if (
    cache="$(mktemp -d "${TMPDIR:-/tmp}/devsetup-swift.XXXXXX")" || exit 1
    trap 'rm -rf -- "${cache:?}"' EXIT
    /usr/bin/swiftc -module-cache-path "$cache" -typecheck "$REPO_ROOT/tooling/scripts/macos.swift"
  ); then
    ok "macOS preferences script"
  else
    bad "macOS preferences type check failed"
  fi
fi
[[ "$syntax" -eq 1 ]] || ok "shell syntax"

# Check the optional apps too, without evaluating Brewfile Ruby or installing apps.
if LC_ALL=C awk '
  function reject(reason, name) {
    name = FILENAME
    sub(/^.*\//, "", name)
    printf "error: %s package entry at %s line %d\n", reason, name, FNR
    failed = 1
  }
  function record(key) { if (seen[key]++) reject("duplicate") }
  /^(#.*|[[:space:]]*)$/ { next }
  /^(brew|cask) "[[:alnum:]][[:alnum:]@+_.\/-]*"$/ { record($0); next }
  /^vscode "[[:alnum:]_-]+\.[[:alnum:]_-]+(@[[:alnum:]._-]+)?"$/ {
    key = tolower($0)
    sub(/@[^"]+/, "", key)
    record(key)
    next
  }
  FILENAME ~ /\/Brewfile\.optional$/ && /^mas "[[:alnum:]][[:alnum:] ._-]*", id: [1-9][0-9]*$/ { record("mas " $NF); next }
  { reject("invalid") }
  END { if (failed) exit 1 }
' "$REPO_ROOT/Brewfile" "$REPO_ROOT/Brewfile.apps" "$REPO_ROOT/Brewfile.mobile" "$REPO_ROOT/Brewfile.optional" >&2; then
  ok "Brewfile entries"
else
  bad "check Brewfile entries for duplicates and literal package names, extension IDs or optional App Store IDs"
fi

# A chezmoi symlink template can also replace a link owned by dotagents.
agent_paths="$(find "$REPO_ROOT/home" -maxdepth 1 -print0 |
  while IFS= read -r -d '' path; do
    case "${path%.tmpl}" in
      (*dot_agents|*dot_claude|*dot_codex|*dot_gemini|*dot_kimi|*dot_kimi-code) printf '%s\n' "$path" ;;
    esac
  done)"
if [[ -n "$agent_paths" ]]; then
  bad "home/ contains agent settings or account state"
else
  ok "home/ leaves agent settings and account state alone"
fi

if "$REPO_ROOT/tooling/scripts/scan-sensitive.sh" "$REPO_ROOT" >/dev/null; then
  ok "no sensitive values"
else
  case "$?" in
    1) bad "sensitive values found in the files listed above" ;;
    *) bad "sensitive value scan did not complete; see the error above" ;;
  esac
fi

for test_script in "$REPO_ROOT"/tooling/tests/*_test.sh; do
  test_name="$(basename "$test_script" _test.sh)"
  if ! output="$("$test_script")"; then
    printf '%s\n' "$output" >&2
    bad "test failed: $test_name"
    continue
  fi
  skips="$(grep '^skip:' <<< "$output" || true)"
  if [[ -n "$skips" ]]; then
    printf '%s\n' "$skips"
    if [[ "${DEVSETUP_REQUIRE_ALL_TESTS:-0}" == 1 ]]; then
      bad "test skipped scenarios: $test_name"
      continue
    fi
  fi
  ok "test: $test_name"
done

if [[ "$failures" -gt 0 ]]; then
  echo "$failures check(s) failed." >&2
  exit 1
fi
echo "All checks passed."
