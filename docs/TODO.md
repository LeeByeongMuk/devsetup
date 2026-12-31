# 실기기 확인 항목

자동 검사와 임시 환경에서 확인한 범위, 그리고 실제 Mac에서 직접 확인해야 하는 항목입니다.

| 항목 | 확인한 범위 | 남은 확인 |
| --- | --- | --- |
| 새 Mac | [macOS CI](../.github/workflows/check.yml)에서 임시 홈에 CLI와 런타임 설치 | Command Line Tools와 Homebrew가 없는 Apple Silicon Mac에서 전체 설치 후 새 터미널의 `doctor`와 `diff` 확인 |
| [환경팩 선택](../README.md#환경팩-선택) | [임시 홈과 가상 터미널](../tooling/tests/selection_test.sh)에서 팩·개별 항목 선택, 취소, 의존성, 부분 설치와 복원 확인 | 새 Mac에서 필요한 팩을 고르고 설치 후 같은 범위를 `doctor --only`로 확인 |
| 웹 | [임시 프로젝트](../tooling/tests/mise_test.sh)에서 Node·pnpm 버전 출처와 잠금 설치 확인. GitHub Desktop에 포함된 Git으로 pre-commit 훅 실행 | 실제 프로젝트에서 IDE 작업과 GitHub Desktop으로 커밋할 때 같은 버전을 사용하는지 확인 |
| Android | JDK로 Java 17 대상 컴파일과 실행 확인 | [IDE와 CLI의 JDK](manual-setup.md#프로젝트별-도구)를 맞추고 프로젝트의 Gradle Wrapper로 디버그 빌드 |
| [모바일 빌드](manual-setup.md#모바일-빌드-준비) | [모의 환경](../tooling/tests/mobile_test.sh)에서 iOS·Android 단독 및 통합 진단, Xcode·Ruby·JDK·SDK·NDK 누락 감지 확인 | 실제 두 플랫폼에서 `doctor --mobile`과 프로젝트 로컬 빌드 확인 |
| [VS Code](manual-setup.md#vs-code) | 임시 프로필에서 로컬 확장 14개 설치와 재실행, 터미널의 `Shift+Enter` 확인. 탐색기에서 `Ctrl+N`으로 파일, `Ctrl+Shift+N`으로 폴더를 만들고 편집기 안에서는 두 명령이 실행되지 않음을 확인 | 기존 프로필을 유지한다면 확장 목록과 단축키 충돌 확인 |
| [macOS 설정](manual-setup.md#macos) | [macOS CI](../.github/workflows/check.yml)에서 `macos apply` 후 `macos check` 통과 | 로그아웃 후 다시 로그인해 다크 모드, Dock, Finder와 한영 전환 확인 |
| [Ghostty](manual-setup.md#ghostty) | 테마, 글꼴과 키 매핑을 CLI로 확인. 임시 터미널에서 `Shift+Enter`에 해당하는 `CSI 13;2u` 수신 확인 | 사용하는 터미널 앱에서 `Shift+Enter` 줄바꿈과 `Cmd+V` 이미지 첨부 확인 |
