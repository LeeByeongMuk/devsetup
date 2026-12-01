# 프로젝트별 도구와 수동 설정

기본 CLI와 홈 파일을 적용한 뒤 필요한 항목만 설정하세요. [빠른 시작](../README.md#빠른-시작)

## 프로젝트별 도구

- **Android** — 프로젝트의 JDK 선언과 Gradle Wrapper 버전을 확인하고 IDE의 Gradle JDK와 CLI의 `JAVA_HOME`을 맞춥니다. JDK 17이 필요한 저장소는 로컬 `mise.local.toml`의 `[tools]`에 `java = "temurin-17"`을 지정할 수 있습니다. SDK 플랫폼·Build Tools·NDK는 프로젝트가 지정한 버전을 설치하세요. [Android 빌드 JDK](https://developer.android.com/build/jdks) · [Gradle 호환표](https://docs.gradle.org/current/userguide/compatibility.html)
- **iOS·컨테이너·Python** — iOS 빌드는 전체 Xcode와 시뮬레이터, Compose는 실행 중인 Docker 엔진이 필요합니다. `uv.lock`을 쓰는 프로젝트에서는 `uv sync --locked`로 설치합니다. 추가 SDK·CLI는 프로젝트 README와 CI를 따르세요.
- **에이전트** — dotagents의 기존 `legacy` 설치에서 전환할 때는 Claude 설정과 사용자 정의 Codex 훅을 먼저 백업합니다. 설치 후 dotagents에서 `make doctor`, Codex에서 `/hooks`로 연결을 확인하세요. [dotagents 이행 절차](https://github.com/LeeByeongMuk/dotagents/blob/main/docs/designs/install-layouts.md#이행과-제거)

## 앱 설정 복원

| 대상 | 복원 방법 |
| --- | --- |
| Ghostty·Herdr | Ghostty 테마가 예상과 다르면 macOS 전용 설정이 공통 설정을 덮는지 확인하고 `ghostty +validate-config`를 실행하세요. Herdr의 확대율·최소 대비·소리는 앱에서 설정합니다. [공통 설정](../home/dot_config/ghostty/config.ghostty) · [Ghostty 설정 위치](https://ghostty.org/docs/config) |
| VS Code·Antigravity | 단축키를 옮긴 뒤 통합 터미널에서 `Shift+Enter` 동작을 확인하세요. Antigravity IDE는 `brew install --cask antigravity-ide`로 설치합니다. 편집기별 확장·자동 저장 값을 복원하고 기기 ID가 든 `argv.json`은 기기에 둡니다. [Antigravity IDE 패키지](https://formulae.brew.sh/cask/antigravity-ide) |
| WebStorm·IntelliJ IDEA | Toolbox에서 IDE를 설치한 뒤 설정 동기화 또는 내보낸 파일로 테마·단축키를 복원하세요. [JetBrains 설정 이전](https://www.jetbrains.com/help/webstorm/sharing-your-ide-settings.html) |
| macOS·Rectangle | 입력 소스, Finder 보기 및 Dock은 시스템에서 설정합니다. Rectangle 단축키는 이전 Mac에서 내보낸 JSON을 가져오세요. |
| App Store·DMG 앱 | OpenUsage는 릴리스에서 DMG를 받고, Amphetamine과 카카오톡은 App Store에서 설치하세요. [OpenUsage](https://github.com/kimchanhyung98/egasu/releases/latest) · [Amphetamine](https://apps.apple.com/kr/app/amphetamine/id937984704) · [카카오톡](https://apps.apple.com/kr/app/kakaotalk/id869223134) |
