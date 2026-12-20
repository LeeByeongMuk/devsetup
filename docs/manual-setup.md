# 프로젝트별 도구와 수동 설정

필수 도구와 홈 파일을 적용한 뒤 필요한 항목만 설정하세요. [빠른 시작](../README.md#빠른-시작)

## 프로젝트별 도구

`./devsetup doctor`는 mise가 선택한 `java`와 `javac`가 같은 JDK의 `bin`에 있는지 확인합니다. 검사에 실패하면 홈에서 `mise which java`와 `mise which javac`의 결과를 비교하세요. 컴파일러가 없다면 [mise의 JDK 설정](https://mise.jdx.dev/lang/java.html)을 확인하세요.

- **웹 프로젝트와 Git 훅** — 프로젝트 루트와 하위 디렉터리에서 `node --version`과 `pnpm --version` 또는 `npm --version`을 확인하세요. 대화형 셸에서 다른 저장소에 `git -C`를 쓰면 훅이 현재 셸의 Node 경로를 물려받을 수 있습니다. 먼저 해당 저장소로 `cd`한 뒤 Git 명령을 실행하세요. [Git 훅의 작업 디렉터리](https://git-scm.com/docs/githooks) · [mise의 경로 전환](https://mise.jdx.dev/dev-tools/shims.html)
- **Android** — 프로젝트의 JDK 선언과 Gradle Wrapper 버전을 확인하고 IDE의 Gradle JDK와 CLI의 `JAVA_HOME`을 맞춥니다. JDK 17이 필요한 저장소는 로컬 `mise.local.toml`의 `[tools]`에 `java = "temurin-17"`을 지정할 수 있습니다. SDK 플랫폼·Build Tools·NDK는 프로젝트가 지정한 버전을 설치하세요. [Android 빌드 JDK](https://developer.android.com/build/jdks) · [Gradle 호환표](https://docs.gradle.org/current/userguide/compatibility.html)
- **iOS·컨테이너·Python** — iOS 빌드는 전체 Xcode와 시뮬레이터, Compose는 실행 중인 Docker 엔진이 필요합니다. `uv.lock`을 쓰는 프로젝트에서는 `uv sync --locked`로 설치합니다. 추가 SDK·CLI는 프로젝트 README와 CI를 따르세요.
- **에이전트** — dotagents의 기존 `legacy` 설치에서 전환할 때는 Claude 설정과 사용자 정의 Codex 훅을 먼저 백업합니다. 설치 후 dotagents에서 `make doctor`, Codex에서 `/hooks`로 연결을 확인하세요. [dotagents 이행 절차](https://github.com/LeeByeongMuk/dotagents/blob/main/docs/designs/install-layouts.md#이행과-제거)

## XDG_CONFIG_HOME을 바꾼 경우

devsetup은 `~/.config/git/ignore`와 `~/.config/ghostty/config.ghostty`를 관리합니다. `doctor`는 이 두 파일이 저장소와 일치하는지 확인합니다. 다른 설정 경로를 쓰는 기기에서는 다음과 같이 적용 결과를 확인하세요.

- Git은 기본적으로 `$XDG_CONFIG_HOME/git/ignore`를 읽습니다. `git config --path --get core.excludesFile`에 경로가 나오면 그 파일을 사용합니다. 활성 파일에 필요한 규칙을 추가한 뒤 Git 저장소에서 `git check-ignore -v -- mise.local.toml`로 적용된 규칙의 출처를 확인하세요. [Git ignore 파일 위치](https://git-scm.com/docs/gitignore)
- Ghostty는 `$XDG_CONFIG_HOME/ghostty/config.ghostty`를 읽은 뒤 macOS 전용 설정을 읽습니다. 원하는 항목을 활성 파일에 반영하고 `ghostty +show-config`에서 적용된 값을 확인하세요. [Ghostty 설정 위치](https://ghostty.org/docs/config)

## 앱 설정 복원

### VS Code

`./devsetup packages install apps`를 마친 뒤 `./devsetup packages check apps`로 누락된 확장을 확인하세요. Cursor나 VSCodium이 먼저 설치된 경우 [Homebrew가 읽은 확장 목록](https://github.com/Homebrew/brew/blob/main/Library/Homebrew/bundle/extensions/vscode_extension.rb)이 다른 편집기의 목록일 수 있습니다. `code --list-extensions`에서 [필수 앱 목록](../Brewfile.apps)의 확장이 빠졌다면 설치 명령을 다시 실행하세요.

확장 설치와 편집기 설정은 별개입니다. 공통 확장 목록과 현재 VS Code에서 쓰는 확장을 비교하려면 저장소 최상위에서 아래 명령을 실행하세요. 두 번째 목록은 [현재 프로필의 확장](https://code.visualstudio.com/docs/configure/command-line#_working-with-extensions)입니다.

```sh
grep '^vscode ' Brewfile.apps
code --list-extensions | sort
```

`./devsetup apply`는 아래 두 파일이 없을 때만 각각 만듭니다. 이미 사용 중이면 명령 팔레트(`⇧⌘P`)에서 파일을 열고 필요한 항목만 옮기세요.

- [Preferences: Open User Settings (JSON)](https://code.visualstudio.com/docs/configure/settings)에서 [settings.json 원본](../home/private_Library/private_Application%20Support/private_Code/User/settings.json)과 비교합니다. 편집기와 터미널 글꼴은 JetBrains Mono, 아이콘은 vscode-icons입니다. 자동 저장은 잠시 입력을 멈추면 실행됩니다. 미니맵은 숨기고 상단에 활동 표시줄과 명령 센터를 둡니다.
- [Preferences: Open Keyboard Shortcuts (JSON)](https://code.visualstudio.com/docs/configure/keybindings)에서 [keybindings.json 원본](../home/private_Library/private_Application%20Support/private_Code/User/keybindings.json)과 비교합니다. 탐색기에 포커스를 두고 `Ctrl+N`으로 새 파일, `Ctrl+Shift+N`으로 새 폴더를 만듭니다. 통합 터미널의 `Shift+Enter`는 Esc와 Return을 보냅니다.
- [Configure Display Language](https://code.visualstudio.com/docs/configure/locales)에서 한국어를 선택하고 VS Code를 다시 시작합니다. 아이콘이 바뀌지 않으면 [Preferences: File Icon Theme](https://code.visualstudio.com/docs/configure/themes#_file-icon-themes)에서 `vscode-icons`를 선택합니다.

### Ghostty

[공통 설정](../home/dot_config/ghostty/config.ghostty)은 JetBrains Mono 14pt와 [Herdr Paper·Graphite](../home/dot_config/ghostty/themes/)를 사용합니다. 밝은 모드와 어두운 모드에 따라 테마가 바뀝니다. `ghostty +validate-config`로 설정을 검사하고 `ghostty +list-keybinds`에서 실제 키 동작을 확인하세요. [macOS 전용 설정](https://ghostty.org/docs/config)인 `~/Library/Application Support/com.mitchellh.ghostty/config.ghostty`에서 같은 항목을 지정하면 그 값이 우선합니다. 글꼴이 다르면 이 파일의 `font-family`도 확인하세요.

- `Shift+Enter`는 수정 키를 구분하는 입력(`CSI 13;2u`)을 전달합니다. 여러 줄 입력을 지원하는 프로그램에서 메시지가 전송되지 않고 줄이 바뀌는지 확인하세요.
- `Cmd+V`는 [기본 붙여넣기](https://ghostty.org/docs/config/keybind/reference#paste_from_clipboard)를 유지합니다. [Ghostty 1.4의 이미지 붙여넣기](https://ghostty.org/docs/install/release-notes/1-4-0)는 프로그램이 해당 클립보드 형식을 지원해야 합니다. 이미지를 복사한 뒤 전송 전에 첨부 표시를 확인하세요. [Claude Code](https://code.claude.com/docs/en/interactive-mode)에서는 `Ctrl+V`로 이미지를 붙여넣을 수 있습니다.

### Herdr 알림

Ghostty나 iTerm2에서 `herdr`를 실행합니다. [Herdr 알림 설정](https://github.com/herdrdev/herdr/blob/master/docs/next/website/src/content/docs/configuration.mdx)에서 시스템 알림이 필요하면 `~/.config/herdr/config.toml`의 기존 `[ui.toast]` 아래에 `delivery = "system"`을 지정합니다. 섹션이 없으면 다음 두 줄을 추가하세요.

```toml
[ui.toast]
delivery = "system"
```

`terminal-notifier`가 없어도 macOS의 `osascript`로 알림을 보낼 수 있습니다. 시스템 설정 → 알림에서 스크립트 편집기의 알림을 허용하세요. 알림을 클릭해 터미널로 돌아가는 기능이 필요할 때만 `brew install terminal-notifier`를 고려하세요.

### 앱과 계정

- **WebStorm**은 이미 설치되어 있으면 그대로 사용합니다. Toolbox가 만든 명령이 있으면 새 셸에서 `command -v webstorm`으로 확인합니다.
- **Docker Desktop**은 처음 실행할 때 필요한 권한을 검토하고 엔진이 준비된 후 `docker version`으로 확인하세요.
- **App Store**에 로그인한 뒤 `./devsetup packages install optional`을 실행하면 [Amphetamine](https://apps.apple.com/kr/app/amphetamine/id937984704)과 [카카오톡](https://apps.apple.com/kr/app/kakaotalk/id869223134)을 포함한 선택 앱을 설치합니다. [Homebrew Bundle](https://docs.brew.sh/Brew-Bundle-and-Brewfile)은 필요한 경우 [mas](https://github.com/mas-cli/mas)를 설치합니다. 설치가 실패하면 App Store에서 직접 받으세요.
- **Xcode**는 [App Store](https://apps.apple.com/kr/app/xcode/id497799835)에서, **egasu**는 [정식 릴리스](https://github.com/kimchanhyung98/egasu/releases/latest)에서 따로 받습니다.
- 로그인과 인증은 기기에서 직접 진행하세요. 계정, 세션, 채팅 기록, Chrome 프로필은 복사하지 않습니다.

## macOS

`./devsetup macos check`는 [시스템 설정 스크립트](../tooling/scripts/macos.swift)에서 관리하는 값만 비교합니다. 다른 항목이 있으면 종료 코드 1을 반환합니다. 적용 전 현재 값을 확인하세요.

| 대상 | `./devsetup macos apply`가 적용하는 값 |
| --- | --- |
| 화면 모드 | 다크 모드 |
| Dock | 자동 숨김 켜기, 아이콘 크기 50 |
| Finder | 기본 보기 방식을 목록으로 지정 |
| 키보드 | ABC와 한글 두벌식 중 빠진 입력 소스만 활성화 |

`install`과 `apply`는 위 시스템 설정을 바꾸지 않습니다. `macos apply`는 현재 로그인한 사용자에게만 적용하며 기존 입력 소스와 앱별 단축키, 계정 설정은 유지합니다. 적용 후 로그아웃했다가 다시 로그인하고 `./devsetup macos check`로 확인하세요. 입력 소스가 빠졌다면 시스템 설정 → 키보드 → 텍스트 입력에서 추가하세요. 시스템 설정은 홈 파일 백업에 포함되지 않으므로 되돌릴 때는 시스템 설정과 Finder에서 직접 조정하세요.
