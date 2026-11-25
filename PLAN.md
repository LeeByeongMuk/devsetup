# 새 Mac 개발 환경 복원 계획

새 Apple Silicon Mac에서 Ghostty와 Herdr를 열고, 평소 쓰는 에디터에서 프로젝트가 지정한 Node 또는 JDK로 작업을 시작할 수 있게 한다. `devsetup`은 기기 설정과 도구 설치를 맡는다. 에이전트 규칙·스킬·훅의 원본은 `dotagents`에 둔다. [참고한 dotfiles](https://github.com/kimchanhyung98/dotfiles) · [dotagents 설치 안내](https://github.com/LeeByeongMuk/dotagents/blob/main/docs/install.md)

## 출발점

2026-11-25에 현재 Mac의 설치 경로, 앱 번들, 셸·에디터 설정과 로컬 Git 저장소 22곳의 추적 파일을 대조했다.

| 확인한 범위 | 현재 상태와 남은 검증 |
|---|---|
| 저장소 | 이 계획의 기준 커밋 `a1ff8f4`에는 README와 계획서가 있다. 설치 스크립트, Brewfile, 홈 설정, 테스트는 로컬 작업본에 있다. 다음 구현 PR을 병합해야 새 Mac에서 받아 실행할 수 있다. |
| 기본 복원 | 로컬 작업본의 Brewfile은 `chezmoi`, `gh`, `git`, `jq`, `ripgrep`, `tmux` 여섯 개다. 홈 파일 일곱 개는 zsh 시작 파일 두 개, tmux 설정, Git 공용 ignore, Ghostty 설정과 테마 두 개다. 임시 홈에서 재적용 후 빈 diff, 백업 복원 후 파일 내용·권한 일치를 확인했다. 현재 Mac의 기본 패키지 중 누락된 것은 chezmoi다. |
| 발견한 결함 | 시스템 PATH만 받은 비로그인 대화형 zsh에서 Homebrew 경로가 빠진다. IDE 통합 터미널이 이 방식으로 시작되면 `brew`, `tmux`, Homebrew판 `codex`를 찾지 못할 수 있다. 현 테스트도 이 경로가 빠진 상태를 기대한다. |
| 개발 환경 | 7개 저장소의 `.nvmrc`에서 Node 22·24·26, `packageManager`에서 pnpm 8·9·10 및 npm 지정값을 확인했다. 임시 환경에서 디렉터리별 버전 전환, JDK 17·21 전환, JDK 17로 두 Gradle Wrapper 기동까지 검증했다. 실제 새 Mac 설치와 Android 앱 빌드는 남아 있다. |

## 구현 순서와 완료 기준

| 순서 | 다음 구현에서 할 일 | 완료를 확인하는 방법 |
|---|---|---|
| **1. 기본 환경 배포** | 로컬 작업본의 원본과 테스트를 검토해 별도 구현 PR로 올린다. zsh가 Homebrew 경로를 상속받지 않아도 도구를 찾도록 수정하고 기존 PATH 우선순위와 개인 override를 보존한다. README에 비공개 저장소 접근 준비, Command Line Tools·Homebrew 설치, 누락 패키지 확인·설치, `status → diff → apply`와 백업 복원 순서를 담는다. | 구현 병합 후 별도 경로로 새로 clone해 `test -x devsetup`을 확인한다. 누락 패키지는 `brew bundle install --no-upgrade --file=Brewfile`로 설치한 뒤 `brew bundle check --no-upgrade --file=Brewfile`과 `make check`를 통과한다. 빈 홈에서 두 번 적용해 두 번째 diff가 비고, 충돌을 건너뛰거나 백업으로 복원할 수 있다. 깨끗한 PATH의 로그인 셸과 비로그인 대화형 셸에서 `brew`·`tmux`가 보이고 `~/.local/bin`이 한 번만 들어간다. |
| **2. Codex·Claude Code** | Codex CLI는 Homebrew cask `codex`, Claude Code는 현재 사용 중인 Anthropic 네이티브 설치로 준비한다. 두 CLI 설치 후 `dotagents`의 managed 설치와 계정별 첫 실행을 안내한다. | 일반 터미널에서 `type -a codex claude`, `codex --version`, `claude --version`으로 선택된 실행 파일을 확인한다. Claude 경로는 `~/.local/bin/claude`다. `dotagents`에서 `make doctor`를 통과하고 각 CLI에서 로그인 후 프로젝트를 연다. Codex에서는 `/hooks`로 설치한 훅의 신뢰 상태까지 확인한다. |
| **3. 매일 쓰는 앱·에디터** | 아래 복원표를 기준으로 Homebrew 앱 선택 목록, App Store·공식 DMG 설치 경로, 개인 설정 원본을 준비한다. 기존 Mac에서는 번들 ID와 설치 위치를 대조한다. | 앱별 확인 동작을 새 사용자 프로필에서 수행하고 IDE 통합 터미널에서도 2단계 CLI 경로·버전을 재확인한다. 로그인·동기화·손쉬운 사용 권한은 사용할 기기에서 설정한다. |
| **4. Node·JDK 전환** | `mise`를 설치하고 관리되는 대화형 zsh 설정에 활성화 구문을 한 번 둔다. 사용자 mise 설정의 `idiomatic_version_file_enable_tools`에 `node`, `npm`, `pnpm`을 지정해 기존 팀 저장소의 선언을 읽는다. Android 빌드에는 Temurin 17과 프로젝트의 `android/gradlew`를 사용한다. | 서로 다른 프로젝트의 루트와 하위 폴더에서 `node -v`, `pnpm -v` 또는 `npm -v`가 선언과 맞는다. IDE 태스크에서는 `mise exec`로도 확인한다. JDK 17에서 `JAVA_HOME`, `javac -version`과 Wrapper 8.13·9.0.0의 `--version`을 확인한다. 로컬·CI의 Node 선언이 다른 프로젝트는 양쪽을 기록한다. |
| **5. 대표 프로젝트 검증** | 아래 선택 항목 중 실제 작업할 프로젝트가 요구하는 도구만 설치한다. 각 저장소 README·잠금 파일·CI에서 복원 명령을 가져온다. | 웹 프로젝트 하나에서 잠금 파일로 설치 후 테스트를 실행하고, 선택한 모바일 또는 백엔드 프로젝트도 빌드나 서비스 연결까지 확인한다. 새 Mac 실측 결과와 임시 홈 검증 결과를 구분해 기록한다. |

## 개인 앱과 설정 복원표

| 대상 | 복원할 내용 | 직접 확인할 동작 |
|---|---|---|
| Ghostty·Herdr | Ghostty cask와 Herdr의 데스크톱 cask `herdr-app` 및 TUI formula `herdr`. Ghostty 14pt·여백 8·최소 대비 1, Herdr 데스크톱의 확대율·최소 대비·소리와 테마 파일을 보존한다. | Ghostty에서 밝은 모드의 Herdr Paper와 어두운 모드의 Herdr Graphite를 각각 확인하고, Herdr 앱과 `herdr` 명령을 모두 연다. |
| OpenUsage·Amphetamine | 김찬형님의 `kimchanhyung98/egasu` 릴리스 DMG를 사용한다. 설치 후 번들 ID는 `com.kimchanhyung98.openusage`다. “ampletat”은 로컬 설치본을 근거로 Amphetamine(App Store ID `937984704`)으로 해석했다. | 메뉴 막대에서 연결한 서비스의 사용량을 확인하고 잠자기 방지 세션을 시작·종료한다. [OpenUsage 배포](https://github.com/kimchanhyung98/egasu/releases/latest) · [Amphetamine](https://apps.apple.com/kr/app/amphetamine/id937984704) |
| WebStorm | JetBrains Toolbox에서 설치한다. 확인된 에디터 색상표는 **Islands Dark**다. 앱 전체 테마는 별도로 확인하고, AI Assistant·Junie는 사용할 경우 선택한다. | 기존 프로젝트에서 같은 파일을 열어 구문 색상을 대조한다. [WebStorm 설정 이전](https://www.jetbrains.com/help/webstorm/sharing-your-ide-settings.html) |
| VS Code·Antigravity | VS Code는 로컬에 사용자 단축키 한 개가 남아 있고 표준 위치에서 앱과 `code`는 발견되지 않았다. 정식판의 테마는 미확인이다. Antigravity에는 설정 7개·단축키 4개와 선택된 `vscode-icons`가 있다. 조건·인자를 포함한 단축키와 필요한 확장을 제품별로 선별한다. | VS Code의 터미널 `Shift+Enter`는 ESC와 Return, Antigravity는 `ESC[13;2u`를 보낸다. 두 에디터에서 키 입력을 확인하고 Antigravity의 아이콘·미니맵·자동 저장을 대조한다. [VS Code 프로필](https://code.visualstudio.com/docs/configure/profiles) |
| 카카오톡·GitHub Desktop | 카카오톡은 Mac App Store ID `869223134`, GitHub Desktop은 cask `github`다. GitHub Desktop의 기존 테마는 미확인이다. | 카카오톡에서 로그인·알림을 확인하고 Desktop에서 로컬 저장소를 열어 변경 내역을 본다. [카카오톡](https://apps.apple.com/kr/app/kakaotalk/id869223134) · [GitHub Desktop](https://desktop.github.com/download/) |
| macOS·Rectangle | Dark 화면 모드, ABC·한국어 두벌식, Finder 목록 보기, Dock 자동 숨김·크기 50을 수동 복원표에 둔다. Rectangle은 앱의 JSON 내보내기·가져오기로 창 배치 단축키를 옮긴다. | 한영 전환과 창 배치 단축키를 직접 사용한다. 반복 복원이 필요한 설정부터 자동화한다. |

## 프로젝트를 열 때 추가할 항목

- **Android.** SDK 플랫폼 35·36, Build Tools 35.0.0·36.0.0, 공통 NDK `27.1.12297006`을 대상 저장소에 맞춰 준비한다. 현재 SDK·`adb`가 없어 앱 빌드는 미검증이다. Android Studio의 Gradle JDK를 CLI와 맞추고 대표 앱의 디버그 빌드까지 실행한다. [Android 빌드 JDK](https://developer.android.com/build/jdks) · [Gradle 호환표](https://docs.gradle.org/current/userguide/compatibility.html)
- **iOS·Expo.** 로컬 시뮬레이터가 필요하면 전체 Xcode 선택과 라이선스 동의 후 `xcrun simctl list`로 확인한다. 프로젝트 요구에 따라 CocoaPods·EAS를 추가하고 잠금 파일을 보존해 빌드한다. Swift 패키지는 자체 `swift test`로 확인한다.
- **백엔드·Python.** Compose 프로젝트는 Docker Desktop 엔진과 `docker compose`를 준비해 설정 해석·서비스 기동·연결을 확인한다. PostgreSQL·Redis·PHP는 해당 프로젝트가 선언한 환경을 사용한다. `uv.lock`이 있는 프로젝트는 `uv sync --locked`로 복원한다.
- **웹 테스트·Git 훅.** 프로젝트 패키지에 맞는 Playwright 브라우저로 대표 테스트를 실행한다. Husky를 추적하는 저장소는 의존성 설치 후 그 저장소의 `core.hooksPath`와 훅 실행을 확인한다. Git 신원과 프로젝트별 환경 변수는 새 기기에서 입력한다.

## 기본 설치에서 덜어낸 항목

| 항목 | 결정 근거와 다시 추가할 조건 |
|---|---|
| fnm·nvm·jEnv·SDKMAN!, 전역 Gradle | Node와 Java의 프로젝트 전환은 mise 하나로 재현했고, 조사한 두 Android 프로젝트는 Wrapper 버전을 추적한다. 팀 도구가 특정 관리자를 요구할 때 해당 프로젝트에 추가한다. [mise Node](https://mise.jdx.dev/lang/node.html) · [mise Java](https://mise.jdx.dev/lang/java.html) |
| Claude 중복 설치, 동명의 OpenUsage cask | 새 Mac에서는 Claude의 활성 네이티브 경로 한 개를 쓴다. Homebrew의 `openusage` cask는 다른 배포자의 앱이므로 사용할 포크의 DMG를 지정한다. [cask 배포처](https://formulae.brew.sh/cask/openusage) |
| Git LFS, 호스트 DB, 추가 언어 도구 | 조사 범위에서 LFS 필터를 요구하는 추적 파일은 발견되지 않았다. LFS는 프로젝트의 `.gitattributes`, Maven·Go·Rust·Flutter·.NET은 해당 빌드 파일, 호스트 DB는 Compose 외 설치 요구가 있을 때 추가한다. |
| Kimi·Antigravity CLI·Ollama 등 추가 AI 도구, iTerm2·cmux, 업무·미디어 앱 | 현재 설치 사실만으로 기본 목록에 넣으면 별도 로그인, 모델 다운로드, 대체 터미널 설정까지 생긴다. 사용하는 Mac에서 선택한다. 외부 에이전트 스킬은 기존 dotagents 설치 절차를 따른다. |
| 전체 홈·IDE 확장 28개·macOS 설정 일괄 복사 | 필요한 동작을 복원할 수 있는 설정·단축키·테마만 관리한다. 계정·세션·메신저 데이터는 각 서비스의 복원 기능을 사용하고, 기기 경로와 조직 전용 확장은 로컬에 둔다. |

## 순위에서 참고한 범위

Homebrew의 2026-10-26~11-25 직접 요청 formula 집계에서 `gh` 1위, `node` 2위, `uv` 3위, `mise` 10위였다. cask에서는 `codex` 1위, `claude-code` 2위, `visual-studio-code` 6위였다. 이 수치는 업그레이드·재설치를 포함한 이벤트 순위다. `gh`는 공통 설치, Node는 프로젝트 버전 전환, uv는 Python 프로젝트 선택 설치로 반영했다. 상위권의 CMake·FFmpeg도 실제 빌드나 미디어 작업이 요구할 때 추가한다. [Homebrew formula 통계](https://formulae.brew.sh/analytics/install-on-request/30d/) · [cask 통계](https://formulae.brew.sh/analytics/cask-install/30d/)

같은 날 GitHub에서 `topic:dotfiles archived:false fork:false`를 별 수 내림차순으로 조회한 상위 세 저장소는 `mathiasbynens/dotfiles`(31,524개), `NvChad/NvChad`(28,557개), `gpakosz/.tmux`(25,478개)였다. 이 Mac에는 참고 저장소의 chezmoi 구성과 임시 홈 테스트, 현재 사용하는 tmux 마우스 설정을 채택한다. Neovim 배포판과 tmux 테마 전체는 기본 설치에서 제외한다. [GitHub 검색](https://github.com/search?q=topic%3Adotfiles+archived%3Afalse+fork%3Afalse&type=repositories&s=stars&o=desc) · [참고 저장소의 테스트](https://github.com/kimchanhyung98/dotfiles/tree/main/tests)
