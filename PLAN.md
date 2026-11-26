# 새 Mac 개발 환경 복원 계획

새 Apple Silicon Mac에서 Homebrew 설치부터 시작해 Ghostty와 Herdr를 열고, 평소 쓰는 에디터에서 프로젝트가 지정한 Node 또는 JDK로 작업을 시작할 수 있게 한다. `devsetup`은 기기 설정과 도구 설치를 맡는다. 에이전트 규칙·스킬·훅의 원본은 `dotagents`에 둔다. [참고한 dotfiles](https://github.com/kimchanhyung98/dotfiles) · [dotagents 설치 안내](https://github.com/LeeByeongMuk/dotagents/blob/main/docs/install.md)

## 원칙

- **최신 방식을 기준으로 한다.** 기존 Mac에 예전 방식으로 남은 설정은 새 Mac에 옮기지 않고, 기존 Mac도 같은 기준으로 맞춘다.
- **프로젝트 선언이 우선한다.** 저장소가 Node·패키지 관리자·JDK 버전을 지정하면 그 버전을 쓰고, 지정이 없을 때만 전역 기본값인 LTS를 쓴다.
- **적용 전에 확인한다.** 패키지는 누락 확인과 설치를 나누고, 홈 설정은 `status → diff → apply` 순서로 적용하며 기존 파일은 백업에서 되돌릴 수 있어야 한다.
- **공개 저장소를 전제로 쓴다.** 이 저장소는 공개로 전환할 예정이므로 [민감 정보](#민감-정보와-공개-전환)를 추적 파일, 커밋 메시지, PR 본문에 넣지 않는다.

## 출발점

Mac 두 대를 조사했다. 첫 번째 Mac은 2026-11-25에 설치 경로, 앱 번들, 셸·에디터 설정과 로컬 Git 저장소 22곳의 추적 파일을 대조했고, 두 번째 Mac은 2026-11-26에 설치 경로, 앱, 셸·에디터 설정과 로컬 저장소의 버전 선언을 확인했다. 두 기기의 값이 다른 설정은 두 번째 Mac의 값을 기준으로 한다.

| 확인한 범위 | 첫 번째 Mac (macOS 26.6.2) | 두 번째 Mac (macOS 27.0) |
|---|---|---|
| 구현물 | 설치 스크립트, Brewfile, 홈 설정, 테스트가 아직 올리지 않은 로컬 작업본에 있다. Brewfile은 `chezmoi`, `gh`, `git`, `jq`, `ripgrep`, `tmux` 여섯 개다. 홈 파일 일곱 개는 zsh 시작 파일 두 개, tmux 설정, Git 공용 ignore, Ghostty 설정과 테마 두 개다. 임시 홈에서 재적용 후 빈 diff, 백업 복원 후 파일 내용·권한 일치를 확인했다. | 이 계획을 기준으로 저장소의 구현을 새로 작성했다. `devsetup` 명령, 기본 Brewfile 일곱 개와 앱 선택 목록, 홈 파일 일곱 개(zsh 시작 파일 두 개, tmux·Ghostty·mise 설정, Git 공용 ignore, VS Code 단축키), 검사와 테스트다. chezmoi 2.74.2로 임시 홈에서 재적용 후 빈 diff, 충돌 건너뛰기, 백업 복원 후 파일 내용·권한 일치를 확인했다. |
| 셸 | 시스템 PATH만 받은 비로그인 대화형 zsh에서 Homebrew 경로가 빠진다. IDE 통합 터미널이 이 방식으로 시작되면 `brew`, `tmux`, Homebrew판 `codex`를 찾지 못할 수 있다. 현 테스트도 이 경로가 빠진 상태를 기대한다. | 시작 파일에 설치기가 덧붙인 줄이 쌓였다. 홈 절대 경로가 들어간 줄이 일곱 개이고, 지금은 없는 디렉터리 다섯 곳이 PATH에 들어간다. 깨끗한 PATH의 비로그인 대화형 zsh에서는 첫 번째 Mac처럼 `brew`와 `mise`를 찾지 못하고 시작할 때 오류를 낸다. |
| Node·패키지 관리자 | 7개 저장소의 `.nvmrc`에서 Node 22·24·26, `packageManager`에서 pnpm 8·9·10 및 npm 지정값을 확인했다. 임시 환경에서 디렉터리별 버전 전환을 검증했다. | Homebrew의 Node 24와 pnpm 10이 하나씩 있는데 저장소는 Node 24·26, pnpm 8·10, npm을 지정한다. mise는 켜져 있지만 `.nvmrc`를 읽지 않고 JDK만 관리한다. |
| JDK·Android | 임시 환경에서 JDK 17·21 전환과 JDK 17로 두 Gradle Wrapper 기동을 검증했다. SDK·`adb`가 없어 앱 빌드는 남아 있다. | 저장소 두 곳이 `mise.toml`로 Corretto 8과 17을 지정한다. Android Studio, SDK 플랫폼 28·33~36, Build Tools 30.0.3~36.0.0, NDK `27.1.12297006`이 있어 앱 빌드를 검증할 수 있다. |
| 터미널 | Ghostty 14pt·여백 8·최소 대비 1과 Herdr 테마 두 개, tmux 마우스 설정. | Ghostty 15pt·여백 8·최소 대비 1과 내장 테마 `Atom One Dark`. Herdr는 CLI만 쓰고 tmux는 없다. |
| 에이전트 | Homebrew cask의 Codex CLI와 네이티브 Claude Code. | 같은 구성이다. `legacy` 방식으로 설치돼 있던 `dotagents`는 2026-11-26에 `managed`로 바꿨고 `make doctor`가 통과한다. |

## 구현 순서와 완료 기준

| 순서 | 할 일 | 완료를 확인하는 방법 |
|---|---|---|
| **0. 첫 번째 Mac 작업본 대조** | 저장소의 구현은 두 번째 Mac에서 작성했다. 첫 번째 Mac에만 있는 작업본에서 tmux 설정, Antigravity 설정과 단축키, 테스트를 대조해 저장소에 없는 것을 옮긴다. 옮기기 전에 [민감 정보 검사](#민감-정보와-공개-전환)를 한다. | 그 작업본에만 있는 설정이 남지 않는다. `make check`가 통과한다. |
| **1. 부트스트랩과 기본 환경** | Homebrew가 없으면 `./devsetup bootstrap`이 [공식 설치 스크립트](https://docs.brew.sh/Installation)를 실행하고 같은 실행 안에서 `brew shellenv`를 적용한다. 공식 스크립트가 Command Line Tools도 설치하므로 그 단계는 따로 두지 않는다. 기본 Brewfile에 `mise`를 더한다. zsh가 Homebrew 경로를 상속받지 않아도 도구를 찾도록 수정하고 기존 PATH 우선순위와 개인 override를 보존한다. 시작 파일의 경로는 `$HOME` 기준으로 쓰고, 설치기가 덧붙이는 기기별 줄은 추적하지 않는 로컬 override에 둔다. README에 저장소 받기, 부트스트랩, 누락 패키지 확인·설치, `status → diff → apply`와 백업 복원 순서를 담는다. 저장소가 비공개인 동안은 Homebrew와 `gh` 로그인을 먼저 준비해야 clone할 수 있다는 점도 적는다. | Homebrew와 Command Line Tools가 없는 계정에서 README의 순서만으로 `brew`가 준비되고, 이미 설치된 Mac에서는 설치를 건너뛴다. 누락 패키지는 `brew bundle install --no-upgrade --file=Brewfile`로 설치한 뒤 `brew bundle check --no-upgrade --file=Brewfile`과 `make check`를 통과한다. 빈 홈에서 두 번 적용해 두 번째 diff가 비고, 충돌을 건너뛰거나 백업으로 복원할 수 있다. 깨끗한 PATH의 로그인 셸과 비로그인 대화형 셸에서 `brew`·`tmux`가 보이고 `~/.local/bin`이 한 번만 들어간다. 이 항목은 `./devsetup doctor`로 확인한다. mise나 Bun이 없어도 zsh가 오류 없이 열린다. |
| **2. Codex·Claude Code** | Codex CLI는 Homebrew cask `codex`, Claude Code는 Anthropic 네이티브 설치로 준비한다. 두 CLI 설치 후 `dotagents`를 `managed` 방식으로 설치한다. 백업해 둔 Claude·Codex 설정을 쓸 경우 설치 전에 일반 파일로 복원한다. 계정 로그인, MCP 서버, 플러그인은 기기에서 설정한다. | 일반 터미널에서 `type -a codex claude`, `codex --version`, `claude --version`으로 선택된 실행 파일을 확인한다. Claude 실행 파일은 `~/.local/bin/claude`다. `dotagents`에서 설치 미리보기를 확인한 뒤 `make doctor`를 통과하고 각 CLI에서 로그인 후 프로젝트를 연다. Codex에서는 `/hooks`로 설치한 훅의 신뢰 상태까지 확인한다. |
| **3. 매일 쓰는 앱·에디터** | 아래 복원표를 기준으로 Homebrew 앱 선택 목록, App Store·공식 DMG 설치 경로, 개인 설정 원본을 준비한다. 기존 Mac에서는 번들 ID와 설치 위치를 대조한다. 두 Mac의 값이 다른 설정은 두 번째 Mac의 값으로 한 벌만 둔다. | 앱별 확인 동작을 새 사용자 프로필에서 수행하고 IDE 통합 터미널에서도 2단계 CLI 경로·버전을 재확인한다. 로그인·동기화·손쉬운 사용 권한은 사용할 기기에서 설정한다. |
| **4. Node·JDK 전환** | 대화형 zsh 설정에 `mise activate`를, 로그인 프로필에 `mise activate --shims`를 한 번씩 둔다. 사용자 mise 설정의 `idiomatic_version_file_enable_tools`에 `node`, `npm`, `pnpm`을 지정해 기존 팀 저장소의 선언을 읽는다. 전역 기본값은 `node@lts`, pnpm 최신 안정판, `java@lts`다. 모든 Mac에 둘 전역 npm 도구를 골라 같은 설정에 `npm:` 항목으로 선언한다. 저장소가 다른 버전을 지정하면 그 버전을 mise로 받아서 쓴다. 지정이 없는데 기본값으로 빌드되지 않는 저장소에는 `mise.local.toml`로 필요한 버전을 넣는다. 공용 ignore 규칙이 이 파일을 Git에서 제외한다. 조사한 Android 프로젝트의 Gradle Wrapper 8.13·9.0.0은 현재 LTS인 JDK 25에서 실행되지 않으므로 JDK 17을 이렇게 지정하고 프로젝트의 `android/gradlew`를 사용한다. [mise shims](https://mise.jdx.dev/dev-tools/shims.html) · [Node 릴리스 일정](https://github.com/nodejs/Release) | 서로 다른 프로젝트의 루트와 하위 폴더에서 `node -v`, `pnpm -v` 또는 `npm -v`가 선언과 맞고, 선언이 없는 디렉터리에서는 `node`와 `java`가 전역 기본값인 LTS로 나온다. 설치돼 있지 않은 버전을 지정한 저장소에서 `mise install`로 그 버전이 준비된다. IDE 태스크와 GUI Git 클라이언트의 커밋 훅에서도 같은 Node를 찾는다. Android 프로젝트에서 JDK 17의 `JAVA_HOME`, `javac -version`과 Wrapper 8.13·9.0.0의 `--version`을 확인한다. 로컬·CI의 Node 선언이 다른 프로젝트는 양쪽을 기록한다. |
| **5. 대표 프로젝트 검증** | 아래 선택 항목 중 실제 작업할 프로젝트가 요구하는 도구만 설치한다. 각 저장소 README·잠금 파일·CI에서 복원 명령을 가져온다. | 웹 프로젝트 하나에서 잠금 파일로 설치 후 테스트를 실행하고, 선택한 모바일 또는 백엔드 프로젝트도 빌드나 서비스 연결까지 확인한다. Android 디버그 빌드는 SDK가 있는 두 번째 Mac에서 먼저 확인한다. 새 Mac 실측 결과와 임시 홈 검증 결과를 구분해 기록한다. |
| **6. 기존 Mac 맞추기** | `legacy`로 설치된 `dotagents`가 남아 있으면 [경계](#dotagents와의-경계)에 적은 절차로 `managed`로 바꾼다. Homebrew의 Node·pnpm과 쓰지 않는 버전 관리자를 걷어내고 mise로 옮긴다. 시작 파일에 쌓인 설치기 추가 줄은 로컬 override로 옮기거나 지운다. | `make doctor`를 통과한다. `type -a node pnpm`이 mise 경로를 먼저 가리킨다. 새 로그인 셸의 PATH에 없는 디렉터리가 없고, 관리하는 시작 파일에 홈 절대 경로가 없다. 홈 설정의 diff가 빈다. |
| **7. 공개 전환** | [민감 정보와 공개 전환](#민감-정보와-공개-전환)의 확인을 마치고 공개한다. README에서 비공개 저장소용 안내를 지운다. | 검사 결과가 비어 있고, 인증 없이 clone해 1단계의 README 순서를 실행할 수 있다. |

## 개인 앱과 설정 복원표

| 대상 | 복원할 내용 | 직접 확인할 동작 |
|---|---|---|
| Ghostty·Herdr | Ghostty cask와 Herdr의 데스크톱 cask `herdr-app` 및 TUI formula `herdr`. Ghostty는 두 번째 Mac의 값인 15pt·여백 8·최소 대비 1과 내장 테마 `Atom One Dark`를 쓴다. 이 테마는 Herdr 기본 테마와 팔레트가 같다. 설정 파일은 `~/.config/ghostty/config.ghostty` 한 곳에만 두고, 나중에 읽혀 값을 덮어쓰는 macOS 전용 경로는 비워 둔다. 첫 번째 Mac 작업본의 Herdr 테마 파일 두 개는 관리 대상에서 뺀다. Herdr 데스크톱의 확대율·최소 대비·소리 설정을 보존한다. [Ghostty 설정 위치](https://ghostty.org/docs/config) | Ghostty 터미널에서 `ghostty +validate-config`가 출력 없이 끝나고, 앱을 열 때 설정 오류 창이 뜨지 않는다. 없는 테마 이름을 적으면 실행할 때마다 오류가 난다. Herdr 앱과 `herdr` 명령을 모두 연다. |
| 글꼴 | 두 번째 Mac에 있는 JetBrains Mono, Pretendard, Pretendard JP를 cask `font-jetbrains-mono`, `font-pretendard`, `font-pretendard-jp`로 설치한다. | 터미널과 에디터의 글꼴 목록에서 선택해 한글과 영문이 함께 있는 파일을 연다. |
| OpenUsage·Amphetamine | OpenUsage는 포크 `kimchanhyung98/egasu`의 릴리스 DMG를 사용한다. 설치 후 번들 ID는 `com.kimchanhyung98.openusage`다. Amphetamine은 App Store ID `937984704`다. | 메뉴 막대에서 연결한 서비스의 사용량을 확인하고 잠자기 방지 세션을 시작·종료한다. [OpenUsage 배포](https://github.com/kimchanhyung98/egasu/releases/latest) · [Amphetamine](https://apps.apple.com/kr/app/amphetamine/id937984704) |
| VS Code·Antigravity | VS Code 계열은 설정이 텍스트 파일이므로 이 저장소에서 관리한다. `settings.json`, `keybindings.json`, 확장 목록을 한 벌 두고 VS Code와 Antigravity의 사용자 디렉터리에 각각 적용하며, 제품마다 달라야 하는 값은 제품별로 나눈다. 원본은 첫 번째 Mac의 Antigravity(설정 7개·단축키 4개, 아이콘 테마 `vscode-icons`)와 두 번째 Mac의 VS Code(단축키 1개, 확장 23개, 표시 언어 한국어)에서 가져오고, 확장은 쓰는 것만 골라 목록에 넣는다. 지금은 VS Code의 단축키 파일과 확장 네 개(ESLint, Prettier, 한국어 언어 팩, vscode-icons)를 관리한다. `settings.json`과 Antigravity 쪽은 첫 번째 Mac의 값을 대조한 뒤 더한다. 두 번째 Mac에는 VS Code 사용자 설정 파일이 없고 Antigravity는 지워져 확장 디렉터리만 남아 있다. 첫 번째 Mac에는 VS Code 앱이 없다. 기기 ID가 들어가는 `argv.json`과 경로·토큰이 들어간 값은 옮기지 않는다. | VS Code의 터미널 `Shift+Enter`는 ESC와 Return, Antigravity는 `ESC[13;2u`를 보낸다. 두 에디터에서 키 입력을 확인하고 아이콘·미니맵·자동 저장을 대조한다. 설치된 확장 목록이 선언한 목록과 같다. [VS Code 프로필](https://code.visualstudio.com/docs/configure/profiles) |
| WebStorm·IntelliJ IDEA | JetBrains Toolbox에서 설치한다. 설정은 저장소에 넣지 않고 IDE의 설정 동기화나 내보내기로 옮긴다. 에디터 색상표는 두 번째 Mac의 값(WebStorm은 사용자가 고친 Dark, IntelliJ IDEA는 Islands Dark)을 기준으로 한다. AI Assistant·Junie는 사용할 경우 선택한다. | 기존 프로젝트에서 같은 파일을 열어 구문 색상을 대조한다. [WebStorm 설정 이전](https://www.jetbrains.com/help/webstorm/sharing-your-ide-settings.html) |
| 카카오톡·GitHub Desktop | 카카오톡은 Mac App Store ID `869223134`, GitHub Desktop은 cask `github`다. GitHub Desktop의 기존 테마는 미확인이다. | 카카오톡에서 로그인·알림을 확인하고 Desktop에서 로컬 저장소를 열어 변경 내역을 본다. [카카오톡](https://apps.apple.com/kr/app/kakaotalk/id869223134) · [GitHub Desktop](https://desktop.github.com/download/) |
| macOS·Rectangle | Dark 화면 모드, ABC·한국어 두벌식, Finder 목록 보기, Dock 자동 숨김·크기 47을 수동 복원표에 둔다. Rectangle은 앱의 JSON 내보내기·가져오기로 창 배치 단축키를 옮긴다. | 한영 전환과 창 배치 단축키를 직접 사용한다. 반복 복원이 필요한 설정부터 자동화한다. |

## 프로젝트를 열 때 추가할 항목

- **Android.** Android Studio는 cask `android-studio`로 설치하고 SDK 플랫폼, Build Tools, NDK는 대상 저장소가 요구하는 버전을 SDK Manager에서 받는다. 조사한 저장소 기준으로는 플랫폼 35·36, Build Tools 35.0.0·36.0.0, 공통 NDK `27.1.12297006`이다. `ANDROID_HOME`과 `platform-tools` 경로는 SDK가 있을 때만 PATH에 넣는다. Android Studio의 Gradle JDK를 CLI와 맞추고 대표 앱의 디버그 빌드까지 실행한다. [Android 빌드 JDK](https://developer.android.com/build/jdks) · [Gradle 호환표](https://docs.gradle.org/current/userguide/compatibility.html)
- **iOS·Expo.** 전체 Xcode를 App Store나 `xcodes`로 설치하고 선택·라이선스 동의 후 `xcrun simctl list`로 시뮬레이터를 확인한다. 프로젝트 요구에 따라 CocoaPods·watchman·EAS CLI를 추가하고 잠금 파일을 보존해 빌드한다. 기기 설치와 E2E 도구(ios-deploy, idb, Maestro)는 쓰는 프로젝트에서만 설치한다. Swift 패키지는 자체 `swift test`로 확인한다.
- **백엔드·컨테이너.** Compose 프로젝트는 cask `docker-desktop`으로 Docker Desktop을 설치한다. 첫 실행에서 약관 동의와 권한 승인을 마친 뒤 `docker version`, `docker compose version`, `docker run --rm hello-world`로 엔진까지 확인하고 프로젝트의 설정 해석·서비스 기동·연결을 확인한다. PostgreSQL·Redis·PHP는 해당 프로젝트가 선언한 환경을 사용한다. 저장소가 `mise.toml`로 JDK를 지정하면 그 배포판과 버전을 쓴다. DB 클라이언트의 접속 정보는 기기에 둔다.
- **Python.** `uv.lock`이 있는 프로젝트는 `uv sync --locked`로 복원하고 Python 버전도 uv에 맡긴다.
- **클라우드 CLI.** AWS CLI와 Google Cloud CLI는 쓰는 프로젝트가 있을 때 설치한다. 프로필, SSO 설정, 기본 자격 증명 파일은 기기에서 로그인해 만든다.
- **웹 테스트·Git 훅.** 프로젝트 패키지에 맞는 Playwright 브라우저로 대표 테스트를 실행한다. Husky를 추적하는 저장소는 의존성 설치 후 그 저장소의 `core.hooksPath`와 훅 실행을 확인하고, 터미널 밖에서 커밋하는 GitHub Desktop과 IDE에서도 훅이 Node를 찾는지 본다. Git 신원과 프로젝트별 환경 변수는 새 기기에서 입력한다.
- **dotagents 스킬 도구.** 사용 가이드 스킬은 Chrome 또는 Chromium, `python3`, poppler를 요구한다. 그 스킬을 쓸 기기에 `poppler`를 설치한다. [스킬 요구 사항](https://github.com/LeeByeongMuk/dotagents/blob/main/agents/skills/owned/usage-guide/SKILL.md)

## 기본 설치에서 덜어낸 항목

| 항목 | 결정 근거와 다시 추가할 조건 |
|---|---|
| fnm·nvm·jEnv·SDKMAN!, rbenv·pyenv, 전역 Gradle | Node와 Java의 프로젝트 전환은 mise 하나로 재현했고, 조사한 두 Android 프로젝트는 Wrapper 버전을 추적한다. Python 버전은 uv가 맡는다. 두 번째 Mac의 nvm과 pyenv는 설치만 되고 쓰이지 않았고, 그 Mac의 저장소에는 `.ruby-version`과 Gemfile이 없었다. Ruby 버전을 지정하는 프로젝트가 생기면 mise에 추가하고, 팀 도구가 특정 관리자를 요구할 때 해당 프로젝트에 추가한다. [mise Node](https://mise.jdx.dev/lang/node.html) · [mise Java](https://mise.jdx.dev/lang/java.html) |
| Homebrew의 Node·pnpm | 전역에 한 버전만 설치되어 저장소 선언과 어긋났다. mise의 전역 기본값과 프로젝트 선언으로 대체한다. |
| Claude 중복 설치, 동명의 OpenUsage cask | 새 Mac에서는 Claude의 활성 네이티브 경로 한 개를 쓴다. Homebrew의 `openusage` cask는 다른 배포자의 앱이므로 사용할 포크의 DMG를 지정한다. [cask 배포처](https://formulae.brew.sh/cask/openusage) |
| Git LFS, 호스트 DB, 추가 언어 도구 | 조사 범위에서 LFS 필터를 요구하는 추적 파일은 발견되지 않았다. LFS는 프로젝트의 `.gitattributes`, Maven·Go·Rust·Flutter·.NET은 해당 빌드 파일, 호스트 DB는 Compose 외 설치 요구가 있을 때 추가한다. |
| Kimi·Antigravity CLI·Ollama 등 추가 AI 도구, iTerm2·Tabby·cmux, 업무·미디어 앱 | 현재 설치 사실만으로 기본 목록에 넣으면 별도 로그인, 모델 다운로드, 대체 터미널 설정까지 생긴다. 사용하는 Mac에서 선택한다. 외부 에이전트 스킬은 기존 dotagents 설치 절차를 따른다. |
| 전체 홈·IDE 확장 28개·macOS 설정 일괄 복사 | 필요한 동작을 복원할 수 있는 설정·단축키·테마만 관리한다. 계정·세션·메신저 데이터는 각 서비스의 복원 기능을 사용하고, 기기 경로와 조직 전용 확장은 로컬에 둔다. |

## dotagents와의 경계

두 저장소가 같은 경로를 쓰지 않도록 맡는 곳을 나눈다.

| 대상 | 맡는 곳 |
|---|---|
| zsh 시작 파일, tmux·Ghostty 설정, Git 공용 ignore, Brewfile, mise 설정 | `devsetup` |
| `~/.agents`, 호스트 지침(`~/.claude/CLAUDE.md` 등), 스킬·훅 링크 | `dotagents` 설치기 |
| Claude·Codex의 사용자 설정, MCP 서버, 플러그인, 로그인 | 기기. `managed` 설치는 기존 설정 파일을 보존한다. |

- `dotagents`의 선택 환경 프로필(`environment/`의 셸·Git 조각과 Brewfile)은 가져오지 않는다. 두 Mac 모두 그 조각을 쓰지 않았다. 프로필은 `dotagents`에 공용 예제로 남기고 내 기기의 패키지 목록은 이 저장소의 Brewfile을 원본으로 한다.
- 기존 Mac의 `legacy` 설치는 [이행 절차](https://github.com/LeeByeongMuk/dotagents/blob/main/docs/designs/install-layouts.md#이행과-제거)대로 제거한 뒤 `managed`로 다시 설치한다. 제거하면 Claude 설정 링크가 사라지므로, 제거 전에 그 내용을 보관했다가 `managed` 설치 전에 일반 파일로 되돌려야 설정이 유지된다. Codex 훅 설정은 `managed` 설치가 다시 만든다. 설치 뒤에는 Codex에서 `/hooks`로 훅의 신뢰 상태를 확인한다.
- 검증은 두 가지로 한다. `devsetup`이 관리하는 경로에 `.agents`, `.claude`, `.codex`, `.gemini`가 없는지는 `make check`가 검사한다. 임시 홈에서 두 도구를 순서를 바꿔 한 번씩 적용해 서로의 파일을 바꾸지 않는지는 따로 확인한다.

## 민감 정보와 공개 전환

이 저장소에 넣지 않는 것은 다음과 같다.

- 토큰, 자격 증명 파일, SSH 키, 서비스 로그인 상태
- Git 신원·서명 설정과 이메일 주소
- macOS 계정명과 그 이름이 들어간 절대 경로. 경로는 `$HOME` 기준으로 쓴다.
- 회사 내부 주소와 `/etc/hosts` 항목, 프로젝트 이름과 로컬 저장소 경로, 다른 사람의 실명
- 그런 값이 들어가는 설정 파일. 에이전트의 MCP 설정과 신뢰 프로젝트 목록, DB·SSH 접속 프로필, 클라우드 CLI 프로필이 해당한다.

막는 방법은 세 단계다.

- `make check`가 검사한다. `tooling/scripts/scan-sensitive.sh`는 `dotagents`의 [검사 스크립트](https://github.com/LeeByeongMuk/dotagents/blob/main/tooling/scripts/check.sh)에서 옮겨 온 비밀 값 패턴, 비밀이 담기는 파일 이름, 절대 경로 검사에 계정명, 이메일 주소, 포트가 붙은 주소 패턴을 더한 것이다. 걸린 값은 출력하지 않고 파일 이름만 알린다.
- 푸시 전에 검사한다. PR에 올라간 커밋은 강제 푸시 뒤에도 PR 참조에 남으므로 병합 전이 아니라 푸시 전에 막는다.
- 공개로 전환할 때 전체 이력과 PR·이슈 본문을 같은 기준으로 확인한다. 지울 수 없는 흔적이 있으면 검사를 통과한 내용으로 새 저장소를 시작한다. 공개와 함께 secret scanning, push protection, main 브랜치 보호 규칙을 켠다.

## 순위에서 참고한 범위

Homebrew의 2026-10-26~11-25 직접 요청 formula 집계에서 `gh` 1위, `node` 2위, `uv` 3위, `mise` 10위였다. cask에서는 `codex` 1위, `claude-code` 2위, `visual-studio-code` 6위였다. 이 수치는 업그레이드·재설치를 포함한 이벤트 순위다. `gh`는 공통 설치, Node는 프로젝트 버전 전환, uv는 Python 프로젝트 선택 설치로 반영했다. 상위권의 CMake·FFmpeg도 실제 빌드나 미디어 작업이 요구할 때 추가한다. [Homebrew formula 통계](https://formulae.brew.sh/analytics/install-on-request/30d/) · [cask 통계](https://formulae.brew.sh/analytics/cask-install/30d/)

같은 날 GitHub에서 `topic:dotfiles archived:false fork:false`를 별 수 내림차순으로 조회한 상위 세 저장소는 `mathiasbynens/dotfiles`(31,524개), `NvChad/NvChad`(28,557개), `gpakosz/.tmux`(25,478개)였다. 이 저장소에는 참고 저장소의 chezmoi 구성과 임시 홈 테스트, 첫 번째 Mac에서 쓰는 tmux 마우스 설정을 채택한다. Neovim 배포판과 tmux 테마 전체는 기본 설치에서 제외한다. [GitHub 검색](https://github.com/search?q=topic%3Adotfiles+archived%3Afalse+fork%3Afalse&type=repositories&s=stars&o=desc) · [참고 저장소의 테스트](https://github.com/kimchanhyung98/dotfiles/tree/main/tests)
