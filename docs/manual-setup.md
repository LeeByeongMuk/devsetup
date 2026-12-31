# 설치 후 설정과 문제 해결

[빠른 시작](../README.md#빠른-시작) 중 오류가 나면 [설치 문제 해결](#설치-문제-해결)을 보세요. `./devsetup` 명령은 devsetup 폴더에서 실행합니다.

[VS Code](#vs-code) · [Ghostty](#ghostty) · [Herdr](#herdr-알림) · [macOS](#macos) · [프로젝트별 도구](#프로젝트별-도구) · [모바일 빌드 준비](#모바일-빌드-준비) · [앱과 계정](#앱과-계정) · [셸과 경로](#셸과-설정-경로)

## VS Code

`./devsetup apply`는 `~/Library/Application Support/Code/User/`에서 설정과 단축키를 확인하고 **없는 파일만** 만듭니다. 이미 파일이 있다면 `Shift+Cmd+P`로 명령 팔레트를 열고 필요한 값만 원본에서 옮기세요.

- [settings.json](../home/private_Library/private_Application%20Support/private_Code/User/settings.json) — [Preferences: Open User Settings (JSON)](https://code.visualstudio.com/docs/configure/settings)에서 JetBrains Mono, 자동 저장, 미니맵 숨김, 상단 활동 표시줄과 명령 센터를 확인하세요.
- [keybindings.json](../home/private_Library/private_Application%20Support/private_Code/User/keybindings.json) — [Preferences: Open Keyboard Shortcuts (JSON)](https://code.visualstudio.com/docs/configure/keybindings)에서 단축키를 확인하세요. 탐색기의 `Ctrl+N`은 새 파일을, `Ctrl+Shift+N`은 새 폴더를 만듭니다. 통합 터미널의 `Shift+Enter`는 Esc와 Return을 보냅니다.

언어는 [Configure Display Language](https://code.visualstudio.com/docs/configure/locales)에서 한국어로 바꾸고 다시 시작하세요. 아이콘은 [Preferences: File Icon Theme](https://code.visualstudio.com/docs/configure/themes#_file-icon-themes)에서 `vscode-icons`를 선택합니다.

**단축키가 동작하지 않으면** 탐색기에서 파일이나 폴더를 선택하고 이름 입력을 마친 뒤 다시 누르세요. 기존 `keybindings.json`을 유지한 경우 위 원본에서 `explorer.newFile`과 `explorer.newFolder` 항목을 `when` 조건까지 함께 옮기세요.

**확장이 빠졌다면** `./devsetup packages check apps`로 누락된 항목을 확인하고 `./devsetup packages install apps`를 실행하세요. 앱 설치가 끝나면 `Visual Studio Code.app` 안의 [명령줄 도구](https://code.visualstudio.com/docs/configure/command-line#_working-with-extensions)로 [필수 확장](../Brewfile.apps) 중 빠진 것만 설치합니다. 원격 터미널에 연결돼 있거나 Cursor와 VSCodium이 함께 설치돼 있어도 명령을 실행한 Mac의 VS Code만 대상으로 합니다.

기본 위치에 설치한 VS Code의 확장 목록은 아래 명령으로 비교하세요. 다른 위치에 설치했다면 두 번째 줄의 앱 경로를 바꾸세요.

```sh
awk -F'"' '/^vscode / {print $2}' Brewfile.apps | sort
env -u VSCODE_IPC_HOOK_CLI "/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code" --list-extensions | sort
```

## Ghostty

[`~/.config/ghostty/config.ghostty`](../home/dot_config/ghostty/config.ghostty)의 기본값은 JetBrains Mono 14pt, 가로·세로 여백 8, 최소 대비 1입니다. 밝은 모드에서는 [Herdr Paper](../home/dot_config/ghostty/themes/Herdr%20Paper), 어두운 모드에서는 [Herdr Graphite](../home/dot_config/ghostty/themes/Herdr%20Graphite)를 씁니다.

- `Shift+Enter`는 일반 Enter와 구분되는 `CSI 13;2u`를 보냅니다. 여러 줄을 지원하는 프로그램에서 줄이 바뀌는지 확인하세요. zsh 프롬프트에서는 일반 Enter처럼 명령을 실행합니다.
- `Cmd+V`는 [기본 붙여넣기](https://ghostty.org/docs/config/keybind/reference#paste_from_clipboard)입니다. [이미지 첨부](https://ghostty.org/docs/install/release-notes/1-4-0)는 실행 중인 프로그램도 지원해야 합니다. 전송 전에 첨부 표시를 확인하세요. [Claude Code](https://code.claude.com/docs/en/interactive-mode)에서는 `Ctrl+V`도 사용할 수 있습니다.

`ghostty +validate-config`로 문법을, `ghostty +list-keybinds`로 키 설정을 확인하세요. [macOS 전용 설정](https://ghostty.org/docs/config)인 `~/Library/Application Support/com.mitchellh.ghostty/config.ghostty`에 같은 항목이 있으면 그 값이 우선합니다.

## Herdr 알림

Ghostty나 iTerm2에서 `herdr`를 실행합니다. [시스템 알림](https://github.com/herdrdev/herdr/blob/master/docs/next/website/src/content/docs/configuration.mdx)을 받으려면 `~/.config/herdr/config.toml`을 편집하세요. `[ui.toast]`가 이미 있으면 해당 섹션의 `delivery`만 바꾸세요.

```toml
[ui.toast]
delivery = "system"
```

macOS의 `osascript`로 알림을 받을 수 있습니다. 시스템 설정 → 알림에서 스크립트 편집기의 알림을 허용하세요. 알림을 클릭해 터미널로 돌아가는 기능이 필요할 때만 `brew install terminal-notifier`를 고려하세요.

## macOS

**홈 파일 백업에는 시스템 설정이 포함되지 않습니다.** `./devsetup macos check`로 현재 값을 확인한 뒤 따로 기록해 두세요. [비교 대상](../tooling/scripts/macos.swift)과 차이가 있으면 종료 코드 1을 반환합니다.

| 대상 | `./devsetup macos apply` 실행 결과 |
| --- | --- |
| 화면 모드 | 다크 모드. 시간에 따라 바뀌는 `자동`은 끄기 |
| Dock | 자동 숨김 켜기, 아이콘 크기 50 |
| Finder | 기본 보기를 목록으로 지정 |
| 키보드 | ABC와 한글 두벌식 중 빠진 입력 소스만 활성화 |

현재 사용자에게만 적용합니다. 기존 입력 소스와 앱별 단축키는 유지합니다. 로그아웃 후 다시 로그인하고 `./devsetup macos check`로 확인하세요. 입력 소스가 빠졌다면 시스템 설정 → 키보드 → 텍스트 입력에서 추가하세요. 되돌리려면 시스템 설정과 Finder에서 이전 값으로 바꾸세요.

## 프로젝트별 도구

작업할 프로젝트로 이동한 뒤 `mise install`을 실행하세요. [기본 설정](../home/dot_config/mise/config.toml)은 `.nvmrc`, `.node-version`, `package.json`의 `packageManager`(npm·pnpm)와 `mise.toml`을 지원합니다.

| 작업 | 확인 순서 |
| --- | --- |
| 웹과 Git 훅 | 프로젝트 루트와 하위 폴더에서 `node --version`과 `pnpm --version` 또는 `npm --version`을 비교하세요. `git -C`는 현재 셸의 Node 경로를 물려줄 수 있으므로 먼저 저장소로 이동하세요. [Git 훅](https://git-scm.com/docs/githooks) · [mise 경로 선택](https://mise.jdx.dev/dev-tools/shims.html) |
| Playwright | 프로젝트에서 의존성을 설치한 뒤 [해당 버전의 브라우저](https://playwright.dev/docs/browsers)를 받으세요. 예를 들어 Chromium의 헤드리스 셸만 쓰는 npm 워크스페이스에서는 그 폴더에서 `npm exec -- playwright install --only-shell chromium`을 실행합니다. |
| Android | [Gradle Wrapper와 JDK 호환성](https://docs.gradle.org/current/userguide/compatibility.html)을 확인하고 [IDE의 Gradle JDK와 `JAVA_HOME`](https://developer.android.com/build/jdks)을 맞추세요. JDK 17이 필요하면 `mise.local.toml`의 `[tools]`에 `java = "temurin-17"`을 지정합니다. SDK·Build Tools·NDK는 프로젝트 요구사항에 맞춥니다. |
| iOS | [Xcode와 빌드 도구](#모바일-빌드-준비), 필요한 시뮬레이터를 설치하세요. |
| 컨테이너 | Docker Desktop을 열고 권한을 검토한 뒤 `docker version`에 서버 정보가 나오는지 확인하세요. |
| Python | `uv.lock`이 있으면 `uv sync --locked`로 설치하세요. |

### 웹 프로젝트 버전 확인

이미 Node.js를 쓰고 있다면 의존성을 설치하기 전에 여러 저장소의 버전을 한 번에 대조할 수 있습니다. 신뢰하는 셸에서 다음 명령을 실행하세요. 경로는 `package.json`과 잠금 파일이 있는 루트로 바꿉니다.

```bash
./devsetup doctor --web ../my-blog ../my-app
./devsetup doctor --web --json ../my-blog ../my-app
```

맨 위에 현재 PATH가 선택한 Node.js와 npm·pnpm의 설치 버전이 나옵니다. 이어서 인수 순서대로 1번부터 각 프로젝트를 표시합니다. 대상 폴더로 이동하거나 그 안의 설정·설치 스크립트와 패키지 관리자를 실행하지 않습니다.

| 결과 | 다음 단계 |
| --- | --- |
| `match` | 표시한 잠금 설치 명령을 검토합니다. 대상 폴더로 이동하면 mise가 버전을 바꿀 수 있으니 해당 셸에서 다시 확인하세요. |
| `mismatch` | 요구 버전과 현재 버전을 맞추거나 누락·충돌한 잠금 파일을 확인하세요. 여러 프로젝트 중 하나만 달라도 각각 결과를 표시합니다. |
| `review` | 버전 범위를 해석하지 못했거나 래퍼로 실행해 버전을 확정하지 못했습니다. 신뢰하는 프로젝트에서 `mise current`와 실제 버전을 대조하세요. |

`.nvmrc`·`.node-version`의 숫자 버전과 [packageManager](https://github.com/nodejs/corepack#when-authoring-packages)의 npm·pnpm 고정 버전, [engines](https://docs.npmjs.com/cli/v11/configuring-npm/package-json/#engines)의 Node.js 및 선택한 관리자를 대조합니다. `engines`는 설치 정책과 별개로 진단에 사용합니다. [버전 범위](https://github.com/npm/node-semver#ranges)는 개인 프로젝트에서 쓰는 안정 버전 숫자, 끝의 `.x`·`.*`, `>=24`, `^24.7.0`처럼 첫 숫자가 1 이상인 세 자리 캐럿 범위, 이들의 `||` 조합을 지원합니다.

관리자 버전은 PATH에서 찾은 실행 파일과 설치 패키지의 `bin` 경로가 같을 때만 읽습니다. mise가 기본 방식으로 설치한 pnpm은 패키지 정보가 없는 단일 실행 파일이어서 `pnpm unknown`으로 나오고 pnpm 프로젝트는 `review`가 됩니다. Corepack이나 mise의 자동 전환, 잠금 파일 내용과 해시, 실제 설치 성공은 확인하지 않습니다. 설치 명령은 지원하는 잠금 파일이 하나이고 대조에 성공할 때만 표시합니다.

`--json`은 형식 버전(`version`), 셸 버전(`actual`), 프로젝트별 상태·검사·문제·설치 명령(`projects`)을 반환합니다. 경로와 스크립트 내용은 출력하지 않습니다. 모든 항목이 일치하면 종료 코드 0, 불일치 또는 확인 필요는 1입니다. Node.js가 없거나 인자가 잘못되면 진단 전에 오류로 종료합니다.

## 모바일 빌드 준비

[Expo 앱을 로컬에서 빌드](https://docs.expo.dev/build-reference/local-builds/)할 때 필요한 도구는 플랫폼에 따라 다릅니다. EAS 클라우드에서만 빌드한다면 로컬 빌드용 팩은 꺼 두어도 됩니다.

| 목적 | devsetup 폴더에서 실행할 명령 |
| --- | --- |
| 기본 설치에 모바일 팩 추가 | `./devsetup install`에서 `10`으로 팩 전체를 선택하거나 `d 10`으로 항목 선택 |
| 기존 개발 환경에 모바일 패키지만 추가 | `./devsetup packages install mobile` |
| 기존 환경에서 셸 경로 설정만 갱신 | `./devsetup install --only shell` |
| 새 Mac에 Expo와 iOS 빌드 도구만 준비 | `./devsetup install --only git,node,eas-cli,shell,ruby,cocoapods,fastlane` |
| 새 Mac에 Expo와 Android 빌드 도구만 준비 | `./devsetup install --only git,node,eas-cli,java,shell,android-studio` |

`--only`는 바로 설치를 시작합니다. 먼저 선택 범위를 확인하려면 명령 끝에 `--dry-run`을 붙이세요. `packages install mobile`은 셸 설정을 변경하지 않습니다. 설정을 갱신한 뒤에는 새 터미널을 여세요.

### iOS

1. [Xcode](#앱과-계정)를 열어 라이선스와 필요한 구성 요소를 확인하세요. [Settings → Locations → Command Line Tools](https://developer.apple.com/documentation/xcode/configuring-command-line-tools-settings)에서 사용할 Xcode를 선택합니다. `xcode-select -p`로 활성 경로를, `xcrun --sdk iphoneos --show-sdk-path`로 iOS SDK를 확인하세요.
2. `ruby -v`, `bundle --version`, `pod --version`을 확인하세요. [셸 설정](../home/dot_config/devsetup/mobile.zsh)은 Ruby가 없거나 macOS 기본 Ruby를 쓰는 경우 Homebrew Ruby를 먼저 찾습니다.
3. [Fastlane을 Bundler로 관리](https://docs.fastlane.tools/getting-started/ios/setup/)하는 프로젝트에서는 신뢰할 수 있는 `Gemfile`과 `Gemfile.lock`을 확인한 뒤 해당 폴더에서 `bundle install`과 `bundle exec fastlane lanes`를 실행하세요. devsetup은 프로젝트의 Gem 버전이나 서명 정보를 변경하지 않습니다.

### Android

1. Android Studio의 SDK Manager에서 프로젝트에 맞는 SDK Platform, Build-Tools, Platform-Tools와 [NDK (Side by side)](https://developer.android.com/studio/projects/install-ndk)를 설치하고 라이선스를 확인하세요. 에뮬레이터가 필요하면 시스템 이미지와 가상 기기도 준비합니다.
2. 새 터미널에서 `adb version`을 확인하세요. 셸은 [`ANDROID_HOME`](https://developer.android.com/tools/variables), 기존 `ANDROID_SDK_ROOT`, `~/Library/Android/sdk` 순으로 경로를 정합니다. 해당 폴더가 있으면 `ANDROID_HOME`을 내보내고 설치된 도구의 경로를 추가합니다. 다른 위치를 쓸 때는 `~/.zshenv`에서 `ANDROID_HOME`을 내보내세요.
3. SDK가 있고 `JAVA_HOME`이 비어 있으면 [mise의 JDK](https://mise.jdx.dev/lang/java.html#java-home)를 사용합니다. `java -version`과 `javac -version`이 모두 실행되는지 확인하고 [프로젝트의 Gradle JDK](#프로젝트별-도구)도 맞춰 주세요.

### 준비 상태 확인

`./devsetup packages check mobile`은 [모바일 패키지](../Brewfile.mobile)와 Android Studio 앱을 확인합니다. 일부만 설치했다면 [선택 화면](../README.md#환경팩-선택)에 표시된 `./devsetup doctor --only …` 명령을 쓰세요.

Expo 로컬 빌드에 필요한 도구는 아래 명령으로 확인하세요. 세 명령 모두 로그인 셸에서 Node.js·npm·EAS CLI 경로를 확인합니다.

| 명령 | 추가로 검사하는 항목 |
| --- | --- |
| `./devsetup doctor --mobile ios` | Ruby 3.3 이상, Bundler 2.4 이상, Fastlane 경로, CocoaPods, 활성 Xcode의 초기 설정 상태와 iOS SDK |
| `./devsetup doctor --mobile android` | Android Studio, JDK와 `JAVA_HOME`, SDK Platform·Build-Tools·Platform-Tools, `adb` 경로, NDK |
| `./devsetup doctor --mobile` | 두 플랫폼의 전체 항목 |

Android에서 Fastlane을 쓸 때는 [프로젝트의 Bundler 설정](#ios)도 확인하세요. 프로젝트별 SDK 버전, 계정 로그인, 서명과 실제 빌드는 프로젝트에서 확인합니다.

## 앱과 계정

- **WebStorm** — Toolbox에서 만든 실행 명령은 새 터미널에서 `command -v webstorm`으로 확인하세요.
- **App Store** — [Homebrew Bundle](https://docs.brew.sh/Brew-Bundle-and-Brewfile)은 [선택 앱](../Brewfile.optional) 설치에 필요한 경우 [mas](https://github.com/mas-cli/mas)도 설치합니다. 실패하면 App Store에서 [Amphetamine](https://apps.apple.com/kr/app/amphetamine/id937984704)과 [카카오톡](https://apps.apple.com/kr/app/kakaotalk/id869223134)을 직접 받으세요.
- **Xcode** — [App Store](https://apps.apple.com/kr/app/xcode/id497799835)에서 설치하세요.
- **egasu** — [정식 릴리스](https://github.com/kimchanhyung98/egasu/releases/latest)에서 DMG를 열고 egasu를 응용 프로그램 폴더로 옮기세요.
- **에이전트** — 설정과 훅이 필요하면 [dotagents의 managed 설치](https://github.com/LeeByeongMuk/dotagents/blob/main/docs/install.md#managed-설치)로 연결합니다. [기존 설치에서 전환](https://github.com/LeeByeongMuk/dotagents/blob/main/docs/designs/install-layouts.md#이행과-제거)할 때는 Claude 설정과 Codex 훅을 먼저 백업하세요. 설치 후 dotagents에서 `make doctor`, Codex에서 `/hooks`로 확인하세요.

## Brewfile 수정

- **명령줄 도구** · 기본 목록의 패키지마다 `doctor`가 같은 이름의 명령을 찾습니다. 패키지명이 `neovim`이고 명령이 `nvim`인 경우처럼 이름이 다르면 [devsetup](../devsetup)의 `cli_tools`에 대응을 추가하세요. 실행 명령이 없는 라이브러리는 기본 목록에 넣으면 진단에 실패합니다.
- **앱** · `Brewfile.apps`, `Brewfile.mobile`, `Brewfile.optional`에 앱 cask를 추가할 때는 `scan_apps`에 실제 `.app` 이름도 등록하세요. 검사 시점과 설치 직후에 앱 번들을 확인합니다. `font-*` 글꼴과 App Store 앱은 Bundle에서 확인합니다.
- **환경팩** · [선택 화면](../tooling/scripts/install-plan.sh)의 `load_catalog`가 각 Brewfile을 읽습니다. 새 패키지를 추가하면 팩 분류와 `./devsetup install --defaults --dry-run`의 기본 구성을 확인하세요.

## 셸과 설정 경로

[로그인 셸](../home/dot_zprofile)은 `~/.zprofile`에서 Homebrew와 mise 경로를 준비합니다. [대화형 셸](../home/dot_zshrc)은 `~/.zshrc`에서 Bun 자동 완성과 mise를 활성화합니다. 두 셸 모두 기존 Bun, Kimi, Toolbox 경로를 인식합니다.

Bun의 실행 폴더는 `$BUN_INSTALL/bin`이며 기본값은 `~/.bun/bin`입니다. 셸은 이 폴더를 `~/.local/bin`보다 먼저 검색합니다. 경로를 바꿨다면 `~/.zshenv`에서 `BUN_INSTALL`을 `export`한 뒤 새 터미널을 여세요.

홈 설정과 런타임, Git LFS를 다루거나 모바일 환경을 진단할 때는 대상 홈의 `.zshenv`를 읽습니다. 패키지만 설치하거나 검사하면 시작 파일을 읽지 않고 현재 환경의 값을 사용합니다. `DEVSETUP_HOME`으로 다른 홈을 지정하면 현재 셸의 `BUN_INSTALL`은 전달하지 않습니다.

Git 설정 파일을 따로 쓴다면 대상 홈의 `.zshenv`에서 `GIT_CONFIG_GLOBAL`을 내보내세요. `install`은 홈 설정을 적용한 뒤 대상 홈의 비대화형 로그인 셸에서 LFS 필터를 확인합니다. 홈 자체가 Git 저장소라면 그 저장소의 로컬 설정은 다른 프로젝트에 적용되지 않습니다.

현재 홈에 설치할 때는 `GIT_CONFIG_GLOBAL`의 출처에 따라 설정 파일을 선택합니다.

- 경로를 지정하지 않았거나 이전 프로필에서 물려받았다면 새 프로필의 경로를 사용합니다. 비대화형 로그인에 지정한 값이 없으면 대화형 로그인에서 확인한 값을 씁니다.
- 이전 프로필을 정상적으로 확인한 결과 어느 로그인 셸의 경로도 현재 셸에서 받은 값과 일치하지 않으면, 그 값을 직접 지정한 경로로 보고 우선합니다. 앞서 `apply`를 따로 실행해 이전 값이 셸에 남았다면 새 터미널에서 `install`을 다시 실행하세요.

현재 홈의 Git 설정 경로를 확인할 때는 로그인 프로필을 별도로 불러옵니다. 먼저 표준 입력·출력·오류의 터미널 연결 상태를 재현합니다. 파이프나 리디렉션을 사용해 이전 프로필에서 상속값을 확인하지 못하면 세 스트림을 모두 임시 터미널에 연결해 다시 확인합니다. 일치한 조건으로 새 프로필도 확인하며 실제 입력과 출력은 전달하지 않습니다.

기존 `TERM` 외에 `TERM_PROGRAM`, `TERM_PROGRAM_VERSION`, `COLORTERM`은 현재 홈의 Git 설정을 확인할 때만 전달합니다. 세션 ID나 임의 환경 변수에 따라 경로를 선택하면 이전 셸의 조건을 재현할 수 없어 상속값을 직접 지정한 경로로 판단할 수 있습니다. 이때는 새 터미널에서 활성 경로를 확인하거나 `GIT_CONFIG_GLOBAL`을 직접 지정하세요.

로그인 셸이 시작한 백그라운드 작업은 종료를 기다리지 않습니다. 프로필 확인 중 다음 메시지가 표시되면 시작 파일을 점검한 뒤 `./devsetup install`을 다시 실행하세요.

- **`could not verify GIT_CONFIG_GLOBAL`** — 로그인 셸이 설정 경로를 알려 주기 전에 종료됐거나 확인에 실패했습니다. Git LFS 설정을 건너뛰고 나머지 단계를 마친 뒤 실패를 알립니다. 시작 파일에서 셸을 종료하거나 다른 프로그램으로 교체하는 `exit`, `exec` 등을 확인하세요.
- **`login profile timed out`** — 프로필 확인 한 번에 5초가 넘어 설치를 중단했습니다. 시작 파일에서 입력을 기다리는 명령이나 편집기 자동 실행을 해제하세요. 이미 적용한 설정은 유지됩니다.

`Git LFS filters depend on Git includeIf`가 표시되면 특정 저장소나 브랜치에서만 필터가 적용됩니다. 현재 홈에서 활성화되지 않은 `includeIf` 규칙의 파일도 확인합니다. 기존 규칙을 보존하기 위해 자동 설정을 건너뛰고 나머지 단계를 마친 뒤 실패를 알립니다. 모든 저장소에서 같은 필터를 쓰려면 해당 설정을 전역 설정이나 조건 없는 `include.path`로 옮기세요. 저장소별 설정이 필요하면 공통 기본값과 조건부 규칙의 적용 순서를 확인하세요.

### 터미널과 IDE의 버전이 다를 때

1. `./devsetup doctor`로 대화형 로그인 셸, 비로그인 대화형 셸, 비대화형 로그인 셸의 차이를 확인하세요. `zsh -lc`는 [`~/.zshrc`를 읽지 않습니다](https://zsh.sourceforge.io/Doc/Release/Files.html). `ZDOTDIR`을 지정했다면 그 폴더의 시작 파일에서 홈의 설정을 불러오세요.
2. 공통 경로는 `~/.zshenv`에서 `export`하세요. `MISE_CONFIG_DIR`과 `MISE_DATA_DIR`에는 절대 경로를 사용합니다. 기기별 버전은 mise 설정 폴더의 `config.local.toml`에 둡니다.
3. `mise config ls`로 [설정 우선순위](https://mise.jdx.dev/configuration.html#global-config)를 확인하세요. 별도 경로에 활성 전역 설정이 없으면 `install`이 기본 설정을 한 번 만듭니다. 이전 `~/.config/mise/config.toml`이 프로젝트 설정으로 남았다면 `MISE_IGNORED_CONFIG_PATHS`에 해당 경로를 추가하세요.

### XDG_CONFIG_HOME을 바꾼 경우

devsetup은 `~/.config/git/ignore`와 `~/.config/ghostty/`의 설정과 테마를 관리합니다. `doctor`가 통과해도 앱이 다른 경로를 읽을 수 있습니다.

- **Git** — [공통 제외 규칙](../home/dot_config/private_git/private_ignore)은 `mise.local.toml`과 `.claude/settings.local.json`을 무시합니다. `git config --path --get core.excludesFile`에 경로가 없으면 [기본 경로](https://git-scm.com/docs/gitignore)인 `$XDG_CONFIG_HOME/git/ignore`를 확인하세요. 저장소에서 `git check-ignore -v -- mise.local.toml`로 규칙의 출처를 확인합니다.
- **Ghostty** — `$XDG_CONFIG_HOME/ghostty/config.ghostty`와 [macOS 전용 설정](#ghostty)을 확인한 뒤 `ghostty +show-config`로 적용된 값을 비교하세요. `theme` 줄을 옮길 때는 `~/.config/ghostty/themes/`의 두 파일도 `$XDG_CONFIG_HOME/ghostty/themes/`로 복사하세요. 테마 파일이 없으면 설정 오류가 납니다.

## 설치 문제 해결

- **pnpm 설치 중 `bad protocol version` 또는 `artifact attestations verification failed`** — 오래된 mise에서 생깁니다. `brew update && brew upgrade mise`로 갱신하고 `./devsetup install`을 다시 실행하세요. 갱신한 뒤에도 실패하면 검증을 끄지 말고 mise의 이슈를 확인하세요. [Sigstore 연결 수정 내역](https://github.com/jdx/mise/pull/16410)
- **chezmoi의 `unknown flag`** — [chezmoi 2.71.0](https://github.com/twpayne/chezmoi/releases/tag/v2.71.0) 이상이 필요합니다. `brew update && brew upgrade chezmoi` 후 다시 실행하세요. `command -v chezmoi`가 여전히 예전 설치본을 가리키면 `CHEZMOI_BIN="$(brew --prefix)/bin/chezmoi" ./devsetup status`로 사용할 파일을 지정하세요.
- **`Bundle cleanup settings` 오류** — 다른 그룹의 패키지가 삭제되지 않도록 설치를 중단합니다. 표시된 [brew.env](https://docs.brew.sh/Manpage#environment)에서 `HOMEBREW_BUNDLE_INSTALL_CLEANUP`과 `HOMEBREW_BUNDLE_FORCE_INSTALL_CLEANUP`을 확인하세요.
- **`cannot preserve existing apps or tools` 오류** — 표시된 brew.env가 건너뛸 목록을 새 값으로 바꿔서, 유지하려던 앱이나 도구가 다시 설치될 수 있을 때 중단합니다. 오류에 나온 `HOMEBREW_BUNDLE_CASK_SKIP` 또는 `HOMEBREW_BUNDLE_BREW_SKIP` 줄을 지우거나 `+=`로 바꿔 값을 덧붙이세요.
- `packages install optional`은 `HOMEBREW_BUNDLE_CASK_SKIP`으로 설치에서 제외한 선택 앱이 없어도 계속합니다. 이미 있던 앱은 설치 후에도 확인합니다.
- **`Bundle skip settings hide packages` 오류** — `packages check`와 `doctor`는 건너뛰도록 설정한 패키지도 필수 항목으로 확인합니다. 표시된 brew.env의 건너뛸 목록에서 해당 패키지를 빼세요.
- **`missing app bundles` 오류** — Homebrew에 설치 기록이 있어도 실제 앱이 없으면 검사에 실패합니다. 삭제된 앱은 휴지통에서 복원하거나 해당 앱만 다시 설치하세요. Homebrew의 `--appdir`로 지정한 폴더는 자동으로 확인합니다. 앱을 직접 다른 폴더에 모아 뒀다면 `DEVSETUP_APPS_DIR="/Volumes/Work/Apps" ./devsetup packages check apps`처럼 경로를 지정하세요. 이 값은 `/Applications` 대신 검색할 폴더만 바꿉니다.
- **`VS Code is missing its code launcher` 오류** — VS Code를 다시 설치한 뒤 `./devsetup packages install apps`를 실행하세요.
- **기존 도구를 Homebrew 패키지로 바꿀 때** — 기존 도구를 지우고 `./devsetup packages install`을 다시 실행하세요. npm으로 Homebrew의 `bin`에 설치한 EAS CLI는 `npm uninstall -g --prefix "$(brew --prefix)" eas-cli`로 지웁니다.
- **`doctor`의 `does not find` 오류** — 표시된 셸이 필수 명령을 찾지 못했습니다. `./devsetup packages check`로 설치 여부를 확인하고, 설치되어 있다면 [셸과 설정 경로](#셸과-설정-경로)에서 PATH를 확인하세요.
- **`doctor`의 `working interpreter` 오류** — 실행 파일의 첫 줄에 적힌 인터프리터와 실행 권한을 확인하세요. `#!/usr/bin/env python3` 같은 단순 명령은 해당 셸의 PATH에서 찾습니다. 실행기가 다시 스크립트를 가리키면 첫 줄을 차례로 읽어 누락된 실행기나 순환 참조를 찾습니다. 줄바꿈이 CRLF라면 명령 끝에 CR이 붙을 수 있으니 첫 줄을 LF로 저장하세요. 예를 들어 `env -- sh`, `env -S sh -e`, `env -u TMPDIR DEBUG=1 sh`에서는 첫 명령인 `sh`를 찾습니다. `--`, `-S`, `-u`, `-i`, `-`, `-v`, `-P`와 변수 대입만 있고 실행할 명령이 없으면 오류로 표시합니다. `PATH=/bin`처럼 경로를 지정하면 다음 스크립트까지 그 경로에서 찾습니다. `-P /bin`은 바로 뒤의 실행 파일을 찾을 때만 사용합니다. PATH를 지우면 macOS 기본값인 `/usr/bin:/bin`에서 찾습니다. 검사 중에 실제 환경 변수는 바꾸지 않습니다. 따옴표나 치환식이 있는 `-S` 명령과 그 밖의 옵션은 해석하지 않고 `env` 자체만 확인합니다.
- **`doctor`의 JDK 검사 실패** — 홈에서 `mise which java`와 `mise which javac`가 같은 JDK의 `bin`을 가리키는지 확인하세요. [mise JDK 설정](https://mise.jdx.dev/lang/java.html)
- **앱과 터미널의 버전 불일치** — [셸과 설정 경로](#셸과-설정-경로)에서 실행 경로와 버전을 확인하세요.
- **홈 파일 적용·복원 중단** — [백업과 복원 안내](../README.md#홈-설정-되돌리기)에서 해당 메시지를 확인하세요.
