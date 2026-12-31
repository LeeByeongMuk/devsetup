# Called in the destination's login shell. Only static messages go to fd 3.
emulate -L zsh
setopt no_aliases
builtin cd -q -- "$HOME" || exit 1
autoload -Uz is-at-least
ok() { print -ru3 -- "ok: $1"; }
missing() { print -ru3 -- "error: $1"; }

# Do not start account clients or ask them to update, log in or build anything.
for tool in node npm eas fastlane; do
  [[ "$1" != android || "$tool" != fastlane ]] || continue
  if [[ -f "${commands[$tool]-}" && -x "${commands[$tool]-}" ]]; then
    ok "$tool"
  else
    case "$tool" in
      node|npm) missing "$tool · Node.js와 npm을 준비하세요." ;;
      eas) missing 'EAS CLI · 개발 런타임 팩의 eas-cli를 설치하세요.' ;;
      fastlane) missing 'Fastlane · 로컬 iOS 빌드에 필요한 fastlane을 PATH에 추가하세요.' ;;
    esac
  fi
done

check_ios() {
  local ruby_version bundle_version developer
  ruby_version="$(command ruby -e 'print RUBY_VERSION' 2>/dev/null)" || ruby_version=''
  if [[ "$ruby_version" == [0-9]* ]] && is-at-least 3.3 "$ruby_version"; then
    ok 'Ruby 3.3+'
  else
    missing 'Ruby · Homebrew Ruby를 활성화하세요. 3.4 이상을 권장합니다.'
  fi
  bundle_version="$(BUNDLE_AUTO_INSTALL=false BUNDLE_VERSION=system command bundle --version 2>/dev/null)" || bundle_version=''
  if [[ "${bundle_version##* }" == [0-9]* ]] && is-at-least 2.4 "${bundle_version##* }"; then
    ok 'Bundler'
  else
    missing 'Bundler · Ruby와 bundle 경로, 프로젝트의 Gemfile.lock을 확인하세요.'
  fi

  developer="${DEVELOPER_DIR:-$(/usr/bin/xcode-select -p 2>/dev/null)}"
  if [[ "${developer%/}" == *.app ]]; then developer="${developer%/}/Contents/Developer"; fi
  if [[ "$developer" != /* || ! -x "$developer/usr/bin/xcodebuild" ||
        ! -d "$developer/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS.sdk" ]]; then
    missing 'Xcode · Xcode 설정의 Locations에서 Command Line Tools에 전체 Xcode를 선택하고 iOS SDK를 확인하세요.'
  elif "$developer/usr/bin/xcodebuild" -checkFirstLaunchStatus </dev/null >/dev/null 2>&1 3>&-; then
    ok 'Xcode · iOS SDK'
  else
    missing 'Xcode · 초기 설정을 확인할 수 없습니다. 선택한 Xcode 앱을 열고 필요한 구성 요소를 확인하세요.'
  fi
  if COCOAPODS_DISABLE_STATS=true command pod --version >/dev/null 2>&1; then
    ok 'CocoaPods'
  else
    missing 'CocoaPods · pod --version 실행과 Ruby 경로를 확인하세요.'
  fi
}

# macOS ships java and javac launchers even on a Mac with no JDK.
check_jdk() {
  local tool bin actual java_dir
  [[ "${JAVA_HOME:-}" == /* && "${(t)JAVA_HOME}" == *export* ]] || return 1
  for tool in java javac; do
    bin="$JAVA_HOME/bin/$tool"
    actual="${commands[$tool]-}"
    [[ -f "$bin" && -x "$bin" && ! "$bin" -ef "/usr/bin/$tool" && -x "$actual" ]] || return 1
    if [[ -n "${commands[mise]-}" && "$actual" -ef "$commands[mise]" ]]; then
      actual="$(command mise which "$tool" 2>/dev/null)" || return 1
    fi
    [[ "$actual" -ef "$bin" ]] || return 1
    if [[ "$tool" == java ]]; then java_dir="${bin:A:h}"
    else [[ "${bin:A:h}" -ef "$java_dir" ]] || return 1; fi
    command "$bin" -version >/dev/null 2>&1 || return 1
  done
}

check_android() {
  local sdk
  local -a platforms builds ndks
  if check_jdk; then
    ok 'JDK · JAVA_HOME, java, javac'
  else
    missing 'JDK · JAVA_HOME과 PATH를 같은 JDK로 맞춘 뒤 java -version과 javac -version을 실행하세요.'
  fi

  sdk="${ANDROID_HOME:-}"
  if [[ "$sdk" != /* || ! -d "$sdk" || "${(t)ANDROID_HOME}" != *export* ]]; then
    missing 'Android SDK · SDK Manager에서 SDK와 NDK를 설치하고 ANDROID_HOME을 설정하세요.'
  else
    if [[ -n "${ANDROID_SDK_ROOT:-}" && ! "$ANDROID_SDK_ROOT" -ef "$sdk" ]]; then
      missing 'ANDROID_SDK_ROOT와 ANDROID_HOME이 다른 SDK를 가리킵니다.'
    fi
    platforms=("$sdk"/platforms/android-*/android.jar(N-.))
    builds=("$sdk"/build-tools/*/aapt2(N-.*))
    ndks=("$sdk"/ndk/*/ndk-build(N-.*) "$sdk"/ndk-bundle/ndk-build(N-.*))
    if (( $#platforms )); then ok 'Android SDK Platform'
    else missing 'Android SDK Platform · SDK Manager에서 프로젝트의 API 수준을 설치하세요.'; fi
    if (( $#builds )); then ok 'Android SDK Build-Tools'
    else missing 'Android SDK Build-Tools · SDK Manager에서 Build-Tools를 설치하세요.'; fi
    if [[ -x "$sdk/platform-tools/adb" && "${commands[adb]-}" -ef "$sdk/platform-tools/adb" ]]; then
      ok 'Android SDK Platform-Tools · adb'
    else
      missing 'Android SDK Platform-Tools · 설치 후 ANDROID_HOME/platform-tools를 PATH에 추가하세요.'
    fi
    if (( $#ndks )); then ok 'Android NDK'
    else missing 'Android NDK · SDK Manager에서 NDK (Side by side)를 설치하세요.'; fi
  fi
}

case "$1" in
  both) check_ios; check_android ;;
  ios) check_ios ;;
  android) check_android ;;
  *) exit 1 ;;
esac
print -ru3 -- 'mobile-check-complete'
