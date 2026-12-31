# 실기기 확인 항목

## 기존 Mac에서 확인한 진단 결과

개발 도구가 일부 설치된 Apple Silicon Mac 한 대에서 설정을 바꾸지 않고 진단했습니다. iOS와 Android 모두 Node.js, npm, EAS CLI의 실행 경로 검사를 통과했습니다.

| 항목 | 관찰한 결과 | 다음 확인 |
| --- | --- | --- |
| [웹 프로젝트 4곳](manual-setup.md#웹-프로젝트-버전-확인) | npm 1곳과 pnpm 3곳 모두 상위 셸과 각 프로젝트 셸에서 `mismatch`가 나왔습니다. Node.js는 `engines.node` 범위에 들었지만 `.nvmrc`와 달랐고, 패키지 관리자 버전도 `packageManager`와 달랐습니다. | 프로젝트별로 버전을 선택한 뒤 각 루트에서 `doctor --web --json .`으로 다시 확인합니다. |
| [홈 복원 미리보기](../README.md#홈-설정-되돌리기) | `restore --dry-run`은 백업이 없어 종료 코드 1로 끝났습니다. 복원할 항목 수는 집계할 수 없었습니다. | 백업이 있는 Mac에서 유지·교체·누락·권한 변경 건수를 확인하고 [임시 홈 테스트](../tooling/tests/restore_preview_test.sh)처럼 미리보기 전후의 홈과 백업을 비교합니다. |
| [iOS](manual-setup.md#ios) | Xcode와 iOS SDK가 설치돼 있지만 독립형 Command Line Tools가 활성 상태였습니다. Xcode를 직접 지정해도 초기 설정 검사가 실패했습니다. 로그인 셸은 구버전 Ruby와 Bundler를 선택했고 Fastlane을 찾지 못했습니다. CocoaPods는 통과했습니다. | 전체 Xcode를 선택하고 초기 설정을 마칩니다. Homebrew Ruby와 Bundler, Fastlane 경로를 확인한 뒤 `doctor --mobile ios`를 실행합니다. |
| [Android](manual-setup.md#android) | Android Studio를 찾지 못했고 JDK 경로 검사도 실패했습니다. `ANDROID_HOME`이 없어 SDK Platform, Build-Tools, `adb`, NDK 개별 검사는 실행되지 않았습니다. | Android Studio와 JDK를 준비하고 SDK 경로를 지정한 뒤 `doctor --mobile android`로 각 구성 요소를 확인합니다. |

## 설치와 실제 사용

| 항목 | 확인한 범위 | 남은 확인 |
| --- | --- | --- |
| 새 Mac | [macOS CI](../.github/workflows/check.yml)에서 임시 홈에 CLI와 런타임 설치 | Command Line Tools와 Homebrew가 없는 Apple Silicon Mac에서 전체 설치 후 새 터미널의 `doctor`와 `diff` 확인 |
| [환경팩 선택](../README.md#환경팩-선택) | [임시 홈과 가상 터미널](../tooling/tests/selection_test.sh)에서 팩·개별 항목 선택, 취소, 의존성, 부분 설치와 복원 확인 | 새 Mac에서 필요한 팩을 고르고 설치 후 같은 범위를 `doctor --only`로 확인 |
| 웹 | [임시 프로젝트](../tooling/tests/mise_test.sh)에서 Node·pnpm 버전 출처와 잠금 설치 확인. GitHub Desktop에 포함된 Git으로 pre-commit 훅 실행 | 실제 프로젝트에서 IDE 작업과 GitHub Desktop으로 커밋할 때 같은 버전을 사용하는지 확인 |
| Android | JDK로 Java 17 대상 컴파일과 실행 확인 | [IDE와 CLI의 JDK](manual-setup.md#프로젝트별-도구)를 맞추고 프로젝트의 Gradle Wrapper로 디버그 빌드 |
| [모바일 빌드](manual-setup.md#모바일-빌드-준비) | [모의 환경](../tooling/tests/mobile_test.sh)에서 iOS·Android 단독 및 통합 진단, Xcode·Ruby·JDK·SDK·NDK 누락 감지 확인 | 플랫폼별 진단이 통과하면 실제 Mac에서 `doctor --mobile` 통합 진단과 두 플랫폼의 프로젝트 로컬 빌드 확인 |
| [VS Code](manual-setup.md#vs-code) | 임시 프로필에서 로컬 확장 14개 설치와 재실행, 터미널의 `Shift+Enter` 확인. 탐색기에서 `Ctrl+N`으로 파일, `Ctrl+Shift+N`으로 폴더를 만들고 편집기 안에서는 두 명령이 실행되지 않음을 확인 | 기존 프로필을 유지한다면 확장 목록과 단축키 충돌 확인 |
| [macOS 설정](manual-setup.md#macos) | [macOS CI](../.github/workflows/check.yml)에서 `macos apply` 후 `macos check` 통과 | 로그아웃 후 다시 로그인해 다크 모드, Dock, Finder와 한영 전환 확인 |
| [Ghostty](manual-setup.md#ghostty) | 테마, 글꼴과 키 매핑을 CLI로 확인. 임시 터미널에서 `Shift+Enter`에 해당하는 `CSI 13;2u` 수신 확인 | 사용하는 터미널 앱에서 `Shift+Enter` 줄바꿈과 `Cmd+V` 이미지 첨부 확인 |
