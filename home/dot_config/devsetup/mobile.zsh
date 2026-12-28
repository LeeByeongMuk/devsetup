# Shared by login shells and standalone IDE terminals. Keep explicit toolchains.
() {
  emulate -L zsh
  local ruby_bin="${HOMEBREW_PREFIX:-/opt/homebrew}/opt/ruby/bin" sdk dir java_bin
  if [[ -x "$ruby_bin/ruby" && ( -z "${commands[ruby]-}" || "${commands[ruby]-}" == /usr/bin/ruby ) ]]; then
    path=("$ruby_bin" "${path[@]}")
  fi

  sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$HOME/Library/Android/sdk}}"
  [[ "$sdk" == /* && -d "$sdk" ]] || return 0
  export ANDROID_HOME="$sdk"
  for dir in platform-tools emulator cmdline-tools/latest/bin; do
    [[ ! -d "$sdk/$dir" ]] || path+=("$sdk/$dir")
  done

  # Shims alone do not expose JAVA_HOME to Gradle. Never install a JDK at login.
  if [[ -z "${JAVA_HOME:-}" ]] && (( ${+commands[mise]} )) &&
      java_bin="$(MISE_OFFLINE=1 MISE_AUTO_INSTALL=0 command mise which java 2>/dev/null)" &&
      [[ "$java_bin" == /*/bin/java && -x "$java_bin" && ! "$java_bin" -ef /usr/bin/java &&
         -x "${java_bin:h}/javac" ]]; then
    export JAVA_HOME="${java_bin:h:h}"
  fi
}
