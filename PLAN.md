# 새 Mac에서 확인할 것

두 Mac의 설정이 다르면 두 번째 Mac의 값을 기준으로 합니다. 설치와 백업 복원은 README에, chezmoi 구성과 임시 홈 테스트의 참고 자료는 dotfiles 저장소에 있습니다. [설치 안내](README.md) · [참고한 dotfiles](https://github.com/kimchanhyung98/dotfiles/tree/main/tests)

## 수동으로 복원할 설정

| 대상 | 적용할 값과 확인 방법 |
| --- | --- |
| Ghostty·Herdr·글꼴 | 기존 Mac에서는 macOS 전용 설정이 [공통 설정](home/dot_config/ghostty/config.ghostty)을 덮는지 확인하고 `ghostty +validate-config`를 실행합니다. Herdr의 확대율·최소 대비·소리를 복원하고 TUI를 엽니다. JetBrains Mono, Pretendard·Pretendard JP의 표시를 확인합니다. [Ghostty 설정 위치](https://ghostty.org/docs/config) |
| VS Code·Antigravity | VS Code에서 한국어 표시와 터미널 `Shift+Enter`(ESC와 Return)를 확인합니다. Antigravity IDE는 `brew install --cask antigravity-ide`로 설치하고 첫 Mac의 `Shift+Enter`(`ESC[13;2u`), vscode-icons, 미니맵, 자동 저장 값을 대조합니다. 기기 ID가 든 `argv.json`은 기기에 둡니다. [Antigravity IDE 패키지](https://formulae.brew.sh/cask/antigravity-ide) |
| WebStorm·IntelliJ IDEA | Toolbox에서 IDE를 설치하고 설정 동기화 또는 내보내기로 복원합니다. WebStorm은 사용자 지정 Dark, IntelliJ IDEA는 Islands Dark에서 구문 색상을 확인합니다. [JetBrains 설정 이전](https://www.jetbrains.com/help/webstorm/sharing-your-ide-settings.html) |
| App Store·DMG 앱 | OpenUsage DMG의 번들 ID(`com.kimchanhyung98.openusage`)와 메뉴 막대 사용량을 확인합니다. App Store에서 Amphetamine과 카카오톡을 설치해 잠자기 방지와 알림을 확인합니다. [OpenUsage](https://github.com/kimchanhyung98/egasu/releases/latest) · [Amphetamine](https://apps.apple.com/kr/app/amphetamine/id937984704) · [카카오톡](https://apps.apple.com/kr/app/kakaotalk/id869223134) |
| macOS·Rectangle | 다크 모드, ABC·한국어 두벌식, Finder 목록 보기, Dock 자동 숨김·크기 47을 설정합니다. Rectangle은 기존 Mac에서 내보낸 JSON으로 단축키를 복원합니다. |

## 프로젝트별 도구

- **Android** — 프로젝트의 JDK 선언(Corretto 8·17 등)을 우선합니다. 조사한 Gradle Wrapper 8.13·9.0.0 프로젝트는 선언이 없으면 로컬 `mise.local.toml`의 `[tools]`에 `java = "temurin-17"`을 지정합니다. IDE의 Gradle JDK와 CLI의 `JAVA_HOME`을 맞추고, 프로젝트에 필요한 SDK 플랫폼(35·36), Build Tools(35.0.0·36.0.0), NDK(`27.1.12297006`)만 준비합니다. [Android 빌드 JDK](https://developer.android.com/build/jdks) · [Gradle 호환표](https://docs.gradle.org/current/userguide/compatibility.html)
- **iOS·컨테이너·Python** — iOS 빌드는 전체 Xcode와 시뮬레이터, Compose는 실행 중인 Docker 엔진이 필요합니다. `uv.lock`이 있으면 `uv sync --locked`를 실행합니다. 추가 SDK·CLI는 프로젝트 README와 CI를 따릅니다.
- **에이전트** — 기존 `legacy` 설치에서 전환할 때는 Claude 설정과 사용자 정의 Codex 훅을 먼저 백업합니다. 설치 후 dotagents에서 `make doctor`, Codex에서 `/hooks`를 확인합니다. 사용 가이드 스킬을 쓰는 Mac에는 Chrome 또는 Chromium, Python 3, Poppler도 준비합니다. [이행 절차](https://github.com/LeeByeongMuk/dotagents/blob/main/docs/designs/install-layouts.md#이행과-제거) · [스킬 요구 사항](https://github.com/LeeByeongMuk/dotagents/blob/main/agents/skills/owned/usage-guide/SKILL.md)

## 실기기에서 남은 검증

- **새 Mac** — Homebrew와 Command Line Tools가 없는 상태에서 [빠른 시작](README.md#빠른-시작)을 따릅니다. 로그인 셸과 IDE 터미널에서 도구를 찾고, 적용 직후 `./devsetup diff`가 비며 `./devsetup doctor`가 통과하는지 확인합니다.
- **기존 Mac** — SDK 경로를 로컬 셸 설정으로 옮기고 두 셸에서 `type -a node pnpm`으로 실행 경로를 확인한 뒤 중복 설치를 정리합니다.
- **대표 프로젝트** — 웹 프로젝트 루트·하위 폴더·IDE 태스크·GitHub Desktop 훅에서 Node 버전을 대조하고 잠금 파일대로 설치해 테스트합니다. JDK 17로 Gradle Wrapper 기동까지 확인했으며, 두 번째 Mac에서 Android 디버그 빌드가 남아 있습니다.
- **에이전트** — 두 번째 Mac에서 `managed` 설치와 dotagents의 `make doctor`를 확인했습니다. 임시 홈에서 두 설치기의 적용 순서를 바꿔 파일 보존을 확인하고 새 Mac의 Codex와 Claude에서 프로젝트를 엽니다.

## 공개 전환

공개 전 `make audit`으로 전체 Git 이력의 작성자 메일, 커밋 메시지와 파일을 검사하고, PR·이슈 본문과 그 수정 이력은 [저장소 변경 기준](README.md#상태와-저장소-변경-확인)에 따라 직접 검토합니다. GitHub에서 병합하면 계정 메일이 커밋에 남을 수 있으므로 메일 비공개 설정을 먼저 켭니다. 제거할 수 없는 민감 정보가 있으면 검토한 파일로 새 저장소를 만듭니다. 공개 후 secret scanning, push protection, 기본 브랜치 보호를 설정하고 인증 없는 clone으로 설치를 확인합니다.
