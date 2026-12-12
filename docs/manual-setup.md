# 프로젝트별 도구와 수동 설정

기본 CLI와 홈 파일을 적용한 뒤 필요한 항목만 설정하세요. [빠른 시작](../README.md#빠른-시작)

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

`./devsetup packages install apps`를 마친 뒤 `./devsetup packages check apps`로 누락된 확장을 확인하세요. Cursor나 VSCodium이 먼저 설치된 경우 [Homebrew가 읽은 확장 목록](https://github.com/Homebrew/brew/blob/main/Library/Homebrew/bundle/extensions/vscode_extension.rb)이 다른 편집기의 목록일 수 있습니다. `code --list-extensions`에서 [선택 앱 목록](../Brewfile.apps)의 확장이 빠졌다면 설치 명령을 다시 실행하세요.

명령 팔레트(`⇧⌘P`)에서 한국어와 파일 아이콘을 선택할 수 있습니다.

- [Configure Display Language](https://code.visualstudio.com/docs/configure/locales)에서 한국어를 선택한 뒤 VS Code를 다시 시작합니다.
- [Preferences: File Icon Theme](https://code.visualstudio.com/docs/configure/themes#_file-icon-themes)에서 `vscode-icons`를 선택합니다.

### 그 밖의 설정

| 대상 | 복원 방법 |
| --- | --- |
| Ghostty·Herdr | Ghostty 테마가 예상과 다르면 macOS 전용 설정이 공통 설정을 덮는지 확인하고 `ghostty +validate-config`를 실행하세요. Herdr의 확대율·최소 대비·소리는 앱에서 설정합니다. [공통 설정](../home/dot_config/ghostty/config.ghostty) · [Ghostty 설정 위치](https://ghostty.org/docs/config) |
| VS Code·Antigravity | 단축키를 옮긴 뒤 통합 터미널에서 `Shift+Enter` 동작을 확인하세요. Antigravity IDE는 `brew install --cask antigravity-ide`로 설치합니다. 편집기별 확장·자동 저장 값을 복원하고 기기 ID가 든 `argv.json`은 기기에 둡니다. [Antigravity IDE 패키지](https://formulae.brew.sh/cask/antigravity-ide) |
| WebStorm·IntelliJ IDEA | Toolbox에서 IDE를 설치한 뒤 설정 동기화 또는 내보낸 파일로 테마·단축키를 복원하세요. [JetBrains 설정 이전](https://www.jetbrains.com/help/webstorm/sharing-your-ide-settings.html) |
| macOS·Rectangle | 입력 소스, Finder 보기 및 Dock은 시스템에서 설정합니다. Rectangle 단축키는 이전 Mac에서 내보낸 JSON을 가져오세요. |
| App Store·DMG 앱 | egasu는 릴리스에서 DMG를 받고, Amphetamine과 카카오톡은 App Store에서 설치하세요. [egasu](https://github.com/kimchanhyung98/egasu/releases/latest) · [Amphetamine](https://apps.apple.com/kr/app/amphetamine/id937984704) · [카카오톡](https://apps.apple.com/kr/app/kakaotalk/id869223134) |
