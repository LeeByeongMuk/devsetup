# 새 Mac 개발 환경 복원 계획

새 Apple Silicon Mac에서 평소 쓰는 터미널과 에디터를 열고 프로젝트가 지정한 Node·JDK로 작업을 시작하는 것이 목표다. 설치 명령, 변경 미리보기, 충돌 처리와 백업 복원 순서는 [README](README.md)에 있다.

## 구현과 검증 상태

`devsetup`은 Homebrew를 준비하고 기본 패키지와 선택 앱을 따로 설치한다. Git은 macOS Command Line Tools에서 제공한다. chezmoi는 zsh 시작 파일, tmux·Ghostty·mise 설정, Git 공용 ignore와 VS Code 단축키를 관리한다. 실제 설치 목록은 [Brewfile](Brewfile)과 [Brewfile.apps](Brewfile.apps)에 있다.

- 임시 홈에서 두 번째 적용의 diff가 비는 것, 충돌을 건너뛴 파일이 유지되는 것, 백업 복원 후 내용·권한·심볼릭 링크가 원래대로 돌아오는 것을 확인했다. 빈 Mac의 실제 Homebrew 설치와 사용자 홈 적용은 실측할 과제다.
- 프로젝트의 `.nvmrc`와 `package.json`에서 Node와 패키지 관리자 버전이 선택되는 것을 확인했다. JDK 17로 Gradle Wrapper 8.13과 9.0.0의 기동까지 확인했고 Android 앱 빌드는 남아 있다.
- 구현은 두 번째 Mac에서 작성했다. 두 기기의 설정이 다르면 두 번째 Mac의 값을 쓰고, 첫 번째 Mac에만 있는 설정은 작업본과 대조한다. chezmoi 소스 구성과 임시 홈 테스트는 [참고 dotfiles](https://github.com/kimchanhyung98/dotfiles/tree/main/tests)의 방식을 따랐다.

## 남은 작업

| 작업 | 완료 기준 |
|---|---|
| 첫 번째 Mac 작업본 대조 | tmux 마우스 설정과 테스트를 대조하고 Antigravity 설정·단축키에서 이관할 값을 선별한다. 두 에디터에서 각각 아래 표의 키 입력을 확인한다. |
| 새 Mac에서 README 실행 | Homebrew와 Command Line Tools가 없는 상태에서 시작해 기본 패키지 검사를 통과한다. 홈 적용 후 새 로그인 셸과 비로그인 IDE 터미널에서 도구가 보이고 `./devsetup doctor`가 통과한다. 재적용 전 diff가 비는지 확인한다. |
| 기존 Mac 전환 | 기기별 SDK 경로와 설치기가 추가한 줄을 로컬 override로 옮긴다. 두 종류의 셸에서 `type -a node pnpm`으로 mise가 선택되는지 확인한 뒤 중복 설치를 정리한다. 공통으로 쓸 전역 npm 도구가 있으면 mise 설정에 선언한다. |
| 프로젝트에서 검증 | 웹 프로젝트의 루트와 하위 폴더에서 Node·패키지 관리자 버전을 대조하고 잠금 파일대로 설치해 테스트한다. IDE 태스크와 GitHub Desktop의 커밋 훅에서도 같은 Node가 실행되는지 확인한다. Android SDK가 갖춰진 두 번째 Mac에서 대표 앱을 디버그 빌드한다. |
| 에이전트 설치 검증 | 두 번째 Mac은 `dotagents`를 `managed`로 전환해 `make doctor`를 통과했다. 임시 홈에서 두 설치기의 적용 순서를 바꿔 상대 파일이 보존되는지 확인하고, 새 Mac의 Codex·Claude에서 각각 프로젝트를 연다. |

## 앱과 기기 설정 복원표

| 대상 | 설치 후 복원하고 확인할 항목 |
|---|---|
| Ghostty·Herdr·글꼴 | Ghostty는 15pt, 여백 8, 최소 대비 1, 내장 테마 `Atom One Dark`를 쓴다. 기존 Mac에서는 macOS 전용 설정이 `~/.config/ghostty/config.ghostty`를 덮어쓰는지 확인하고 `ghostty +validate-config`를 실행한다. Herdr 데스크톱의 확대율·최소 대비·소리를 복원하고 TUI도 연다. JetBrains Mono와 Pretendard·Pretendard JP의 표시를 확인한다. [Ghostty 설정 위치](https://ghostty.org/docs/config) |
| VS Code·Antigravity | VS Code의 한국어 표시와 터미널 `Shift+Enter`(ESC와 Return)를 확인한다. 첫 번째 Mac에서 Antigravity의 `Shift+Enter`(`ESC[13;2u`), vscode-icons, 미니맵, 자동 저장 값을 가져온다. 두 제품의 공통 설정을 선별하고 기기 ID가 든 `argv.json`은 기기에 둔다. |
| WebStorm·IntelliJ IDEA | JetBrains Toolbox로 설치한 뒤 설정 동기화나 내보내기로 옮긴다. WebStorm은 사용자가 수정한 Dark, IntelliJ IDEA는 Islands Dark를 기준으로 기존 프로젝트의 구문 색상을 확인한다. [JetBrains 설정 이전](https://www.jetbrains.com/help/webstorm/sharing-your-ide-settings.html) |
| OpenUsage·Amphetamine·카카오톡 | OpenUsage는 `kimchanhyung98/egasu`의 DMG를 받아 번들 ID `com.kimchanhyung98.openusage`와 메뉴 막대의 사용량을 확인한다. App Store에서 Amphetamine(ID `937984704`)과 카카오톡(ID `869223134`)을 복원해 잠자기 방지와 알림을 확인한다. [OpenUsage](https://github.com/kimchanhyung98/egasu/releases/latest) · [Amphetamine](https://apps.apple.com/kr/app/amphetamine/id937984704) · [카카오톡](https://apps.apple.com/kr/app/kakaotalk/id869223134) |
| macOS·Rectangle | 다크 모드, ABC·한국어 두벌식, Finder 목록 보기, Dock 자동 숨김·크기 47을 설정한다. Rectangle은 기존 Mac에서 내보낸 JSON을 가져와 창 배치 단축키를 확인한다. |

## 프로젝트별 예외

- **Android와 JDK.** 프로젝트가 `mise.toml`에 Corretto 8 또는 17을 지정하면 그 선언을 따른다. JDK 선언 없이 Gradle Wrapper 8.13·9.0.0을 쓰는 조사 대상에는 `mise.local.toml`로 JDK 17을 지정한다. Android Studio의 Gradle JDK와 CLI의 `JAVA_HOME`을 맞추고 프로젝트의 Wrapper를 쓴다. SDK Manager에서 프로젝트가 요구하는 플랫폼(35 또는 36), Build Tools(35.0.0 또는 36.0.0), NDK(`27.1.12297006`)를 준비한다. [Android 빌드 JDK](https://developer.android.com/build/jdks) · [Gradle 호환표](https://docs.gradle.org/current/userguide/compatibility.html)
- **iOS·컨테이너·Python.** iOS 프로젝트는 전체 Xcode와 시뮬레이터를 준비해 프로젝트 명령으로 빌드한다. Compose 프로젝트는 Docker Desktop에서 엔진을 시작한 뒤 실제 서비스에 연결한다. `uv.lock`이 있으면 `uv sync --locked`로 복원한다. 추가 SDK·클라우드 CLI는 대상 저장소의 README와 CI를 따른다.
- **에이전트.** Codex CLI와 네이티브 Claude Code를 설치한 뒤 규칙·스킬·훅은 `dotagents`의 `managed` 방식으로 연결한다. 기존 `legacy` 설치를 제거하기 전 Claude 설정과 사용자 정의 Codex 훅을 백업하고 유지할 설정은 일반 파일로 복원한다. 설치 후 `dotagents`에서 `make doctor`, Codex에서 `/hooks`로 확인한다. 사용 가이드 스킬을 쓸 Mac에는 Chrome 또는 Chromium, Python 3, Poppler를 준비한다. [dotagents 이행 절차](https://github.com/LeeByeongMuk/dotagents/blob/main/docs/designs/install-layouts.md#이행과-제거) · [스킬 요구 사항](https://github.com/LeeByeongMuk/dotagents/blob/main/agents/skills/owned/usage-guide/SKILL.md)

## 민감 정보와 공개 전환

푸시 전에 `make check`를 실행하고 변경 내용·커밋 메시지·PR 본문을 [README의 저장소에 넣지 않는 항목](README.md#저장소에-넣지-않는-것)과 대조한다.

공개 전환은 별도 작업이다. 전환 전 전체 Git 이력과 PR·이슈 본문을 검토한다. 제거할 수 없는 민감 정보가 있으면 검토한 파일로 새 저장소를 만든다. 공개 후 secret scanning, push protection, 기본 브랜치 보호를 설정하고 인증 없는 clone으로 설치 절차를 확인한다.
