#!/usr/bin/env bash
set -euo pipefail
unset CDPATH GREP_OPTIONS BASH_ENV
root="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
scratch="$(mktemp -d "${TMPDIR:-/tmp}/devsetup-mobile.XXXXXX")"
test_root="$(cd -P -- "${scratch:?}" && pwd -P)"
[[ "$test_root" -ef "$scratch" && ! "$test_root" -ef . ]] || exit 1
trap 'rm -rf -- "${test_root:?}"' EXIT
fail() { echo "test failed: $*" >&2; exit 1; }
contains() { grep -Fq -- "$1" "$out" || { tail -20 "$out" >&2; fail "missing $1"; }; }
stub() {
  mkdir -p "${1%/*}"
  printf '%s\n' '#!/bin/sh' "$2" > "$1"
  chmod +x "$1"
}

home="$test_root/test home"
prefix="$test_root/test prefix"
apps="$test_root/Applications"
studio="$apps/Android Studio.app"
sdk="$home/Library/Android/sdk"
jdk="$home/Test JDK"
xcode="$home/Test Xcode.app/Contents/Developer"
out="$test_root/output"
mkdir -p "$home/.config/devsetup" "$studio/Contents" "$prefix/bin"
touch "$studio/Contents/Info.plist"
env_args=(env -i PATH=/usr/bin:/bin:/usr/sbin:/sbin TERM=dumb HOME="$home" HOMEBREW_PREFIX="$prefix" DEVSETUP_APPS_DIR="$apps")
run() { "${env_args[@]}" "$root/devsetup" "$@" >"$out" 2>&1; }
cat > "$prefix/bin/brew" <<'SH'
#!/bin/sh
case "$1" in
  --prefix) echo "$HOMEBREW_PREFIX" ;;
  shellenv) echo 'export PATH="$HOMEBREW_PREFIX/bin:$PATH"' ;;
  bundle)
    [ "$3" = --no-upgrade ] || exit 1
    for last do :; done
    [ "${last##*/}" = Brewfile.mobile ] || exit 1
    [ "$2" != check ] || [ "$HOMEBREW_NO_AUTO_UPDATE" = 1 ] || exit 1
    cp "${last#--file=}" "$HOME/mobile-brewfile" || exit 1
    printf '%s\n' "$2" "casks=${HOMEBREW_BUNDLE_CASK_SKIP:-}" "formulae=${HOMEBREW_BUNDLE_BREW_SKIP:-}" > "$HOME/mobile-call"
    ;;
  *) exit 1 ;;
esac
SH
chmod +x "$prefix/bin/brew"

echo 'scenario: the mobile package group preserves Android Studio and an existing pod executable'
stub "$home/.local/bin/pod" '[ "$1" = --version ] && [ "$COCOAPODS_DISABLE_STATS" = true ]'
run packages install mobile </dev/null || fail 'mobile group installation failed'
grep -Fxq 'casks= android-studio ' "$home/mobile-call" || fail 'did not keep Android Studio'
grep -Fxq 'formulae= cocoapods ' "$home/mobile-call" || fail 'did not map cocoapods to pod'
contains 'doctor --mobile'
run packages check mobile || fail 'mobile group check failed'
mv "$studio" "$test_root/saved studio"
for action in check install; do
  if run packages "$action" mobile </dev/null; then fail 'trusted a stale Android Studio receipt'; fi
  contains 'missing app bundles: Android Studio.app'
done
mv "$test_root/saved studio" "$studio"

echo 'scenario: the shell finds a side-by-side SDK, the selected JDK and Homebrew Ruby'
cp "$root/home/dot_zprofile" "$home/.zprofile"
cp "$root/home/dot_zshrc" "$home/.zshrc"
cp "$root/home/dot_config/devsetup/mobile.zsh" "$home/.config/devsetup/"
echo 'export DEVELOPER_DIR="$HOME/Test Xcode.app"' > "$home/.zshenv"
mkdir -p "$sdk/platforms/android-36" "$sdk/emulator" "$sdk/cmdline-tools/latest/bin" \
  "$xcode/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS.sdk"
echo fixture > "$sdk/platforms/android-36/android.jar"
for tool in "$sdk/build-tools/36.0.0/aapt2" "$sdk/ndk/27.0/ndk-build" "$sdk/platform-tools/adb"; do
  stub "$tool" 'exit 0'
done
stub "$xcode/usr/bin/xcodebuild" '
  [ "$#" -eq 1 ] && [ "$1" = -checkFirstLaunchStatus ] || { touch "$HOME/unexpected-probe"; exit 1; }
  touch "$HOME/checked-xcode"
  if [ -e "$HOME/not-ready" ]; then
    echo "private-xcode-diagnostic" >&2
    echo "private-xcode-diagnostic" >&3
    exit 69
  fi'
for tool in node npm eas fastlane; do
  stub "$prefix/bin/$tool" 'touch "$HOME/started-client"; exit 1'
done
for tool in java javac; do
  stub "$jdk/bin/$tool" '[ "$1" = -version ] || exit 1; touch "$HOME/checked-${0##*/}"'
done
stub "$prefix/opt/ruby/bin/ruby" 'echo 3.4.1'
stub "$prefix/opt/ruby/bin/bundle" 'echo "Bundler version 4.0.16"'
cat > "$prefix/bin/mise" <<'SH'
#!/bin/sh
case "$1" in
  activate) echo 'export PATH="$HOME/Test JDK/bin:$PATH"' ;;
  which)
    [ "$MISE_AUTO_INSTALL" = 0 ] && [ "$MISE_OFFLINE" = 1 ] || exit 1
    echo "$HOME/Test JDK/bin/$2" ;;
  *) exit 1 ;;
esac
SH
chmod +x "$prefix/bin/mise"
for mode in -lic -ic -lc; do
  "${env_args[@]}" /bin/zsh "$mode" '
    [[ "$JAVA_HOME" == "$HOME/Test JDK" && "$ANDROID_HOME" == "$HOME/Library/Android/sdk" ]] || exit 1
    [[ "$commands[ruby]" == "$HOMEBREW_PREFIX/opt/ruby/bin/ruby" ]] || exit 1
    for dir in "$ANDROID_HOME"/{emulator,platform-tools,cmdline-tools/latest/bin} "$HOMEBREW_PREFIX/opt/ruby/bin"; do
      [[ ${#${(M)path:#$dir}} == 1 ]] || exit 1
    done' || fail "mobile setup missing or duplicated in $mode"
done
run doctor --mobile || { cat "$out" >&2; fail 'working SDK or toolchain rejected'; }
for label in 'Xcode · iOS SDK' 'CocoaPods' 'Ruby 3.3+' 'Bundler' 'JDK' 'Android SDK Platform' \
    'Android SDK Build-Tools' 'Android SDK Platform-Tools' 'Android NDK' 'eas' 'fastlane'; do contains "ok: $label"; done
[[ -f "$home/checked-java" && -f "$home/checked-javac" && ! -e "$home/started-client" ]] || fail 'unexpected version probes'

echo 'scenario: iOS does not require Android Studio, a JDK or an Android SDK'
mv "$studio" "$test_root/saved studio"
mv "$sdk" "$test_root/saved sdk"
rm "$home/checked-java" "$home/checked-javac"
run doctor --mobile ios || { cat "$out" >&2; fail 'iOS-only check required Android'; }
contains 'ok: Xcode · iOS SDK'
[[ -e "$home/checked-xcode" && ! -e "$home/unexpected-probe" ]] || fail 'unexpected Xcode status check'
contains 'ok: fastlane'
contains 'ok: eas'
[[ ! -e "$home/checked-java" && ! -e "$home/checked-javac" ]] || fail 'iOS check ran Java'
grep '^brew ' "$root/Brewfile.mobile" > "$test_root/ios-expected"
cmp "$test_root/ios-expected" "$home/mobile-brewfile" || fail 'iOS checked unrelated packages'
mv "$test_root/saved sdk" "$sdk"
mv "$test_root/saved studio" "$studio"

echo 'scenario: an installed Xcode may still need its first launch'
touch "$home/not-ready"
if run doctor --mobile ios; then fail 'accepted Xcode before initial setup'; fi
contains 'error: Xcode · 초기 설정'
contains 'ok: CocoaPods'
if grep -Eq 'private-xcode-diagnostic|ok: Xcode' "$out" || [[ -e "$home/unexpected-probe" ]]; then
  fail 'exposed Xcode output or attempted to change its setup'
fi

echo 'scenario: Android does not require Xcode, CocoaPods, Fastlane or Ruby'
mv "$prefix/bin/fastlane" "$test_root/saved fastlane"
echo 'export DEVELOPER_DIR=/Library/Developer/CommandLineTools' > "$home/.zshenv"
for tool in "$prefix/opt/ruby/bin/ruby" "$prefix/opt/ruby/bin/bundle" "$home/.local/bin/pod"; do
  stub "$tool" 'touch "$HOME/ran-ios-tool"; exit 1'
done
run doctor --mobile android || { cat "$out" >&2; fail 'Android-only check required iOS'; }
contains 'ok: JDK'
contains 'ok: Android NDK'
contains 'ok: eas'
[[ ! -e "$home/ran-ios-tool" ]] || fail 'Android check ran an iOS tool'
[[ "$(cat "$home/mobile-brewfile")" == 'cask "android-studio"' ]] || fail 'Android checked unrelated packages'
mv "$test_root/saved fastlane" "$prefix/bin/fastlane"
stub "$home/.local/bin/pod" '[ "$1" = --version ]'

echo 'scenario: missing tools, broken JDK, inactive Xcode and incomplete SDKs fail independently'
stub "$jdk/bin/javac" 'exit 1'
rm "$prefix/bin/fastlane" "$sdk/ndk/27.0/ndk-build" "$sdk/build-tools/36.0.0/aapt2" "$sdk/platforms/android-36/android.jar"
stub "$prefix/opt/ruby/bin/ruby" 'echo 2.6.10'
stub "$prefix/opt/ruby/bin/bundle" 'echo "Bundler version 1.17.2"'
if run doctor --mobile; then fail 'incomplete toolchain accepted'; fi
for label in JDK Fastlane Xcode Ruby Bundler 'Android NDK' 'Android SDK Build-Tools' 'Android SDK Platform '; do
  contains "error: $label"
done
contains 'ok: Android SDK Platform-Tools'
if run doctor --mobile android; then fail 'ignored missing Android SDK components'; fi
contains 'error: Android NDK'
if grep -Eq 'Xcode|Fastlane|Bundler' "$out"; then fail 'Android reported iOS errors'; fi
if run doctor --mobile ios; then fail 'ignored missing Xcode'; fi
contains 'error: Xcode'
if grep -Eq 'Android|JDK' "$out"; then fail 'iOS reported Android errors'; fi
[[ ! -e "$home/started-client" ]] || fail 'diagnostics started an account client'

echo 'scenario: explicit SDK, JDK and Ruby selections take precedence over defaults'
custom="$home/Alternate SDK"
mkdir -p "$custom/platform-tools" "$home/Alternate JDK/bin"
stub "$home/.local/bin/ruby" 'exit 0'
for option in ANDROID_HOME ANDROID_SDK_ROOT; do
  "${env_args[@]}" "$option=$custom" JAVA_HOME="$home/Alternate JDK" zsh -lic '
    [[ "$ANDROID_HOME" == "$HOME/Alternate SDK" && "$JAVA_HOME" == "$HOME/Alternate JDK" &&
       "$commands[ruby]" == "$HOME/.local/bin/ruby" && "$path" == *"$ANDROID_HOME/platform-tools"* ]]' ||
    fail "overrode $option, JAVA_HOME or an existing Ruby"
done
if "${env_args[@]}" ANDROID_HOME="$sdk" ANDROID_SDK_ROOT="$custom" "$root/devsetup" doctor --mobile >"$out" 2>&1; then
  fail 'mismatched SDK paths passed'
fi
contains 'ANDROID_SDK_ROOT'
echo 'All mobile scenarios passed.'
