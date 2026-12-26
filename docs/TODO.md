# 공개 전 점검표

## 저장소 공개

> [!WARNING]
> 기존 커밋과 GitHub의 임시 병합 커밋에서 비공개용이 아닌 작성자 이메일이 확인됐습니다. 새 커밋의 주소를 바꿔도 기존 기록은 남습니다. 공개 범위를 결정하기 전까지 저장소를 비공개로 유지하세요.

- [x] 현재 저장소의 브랜치·태그와 닫힌 PR을 포함해 Git 이력을 Gitleaks로 검사하고 작성자·커미터 이메일을 확인했습니다. PR·이슈·댓글과 조회 가능한 Actions 로그, 로그에 남은 임시 병합 커밋도 확인했습니다.
- [x] [빠른 시작](../README.md#빠른-시작)의 주소로 인증된 복제를 확인했습니다. 현재 `main`의 활성 규칙은 PR과 상태 검사를 요구하고 강제 푸시와 삭제를 차단합니다.
- [x] #5를 병합할 때 비공개용 작성자 주소를 지정하고 `main`의 병합 커밋에서 확인했습니다. 이 설정은 해당 병합에만 적용됩니다.
- [x] 추적 파일만 담은 공개용 소스에서 Git 이력, 비공개 저장소의 복제 주소와 점검 기록을 제외했습니다. 압축을 풀어 실행 권한을 비교하고 민감 정보 검사와 전체 테스트를 실행했습니다.
- [ ] [GitHub 이메일 설정](https://docs.github.com/en/account-and-profile/how-tos/email-preferences/setting-your-commit-email-address)에서 웹 작업의 기본 주소를 확인하세요. 다음 PR의 임시 병합 커밋에도 비공개용 주소가 쓰였는지 확인하세요.
- [ ] 기존 저장소는 비공개로 보관하세요. 공개를 결정하면 검증한 소스만 새 저장소의 첫 커밋으로 만들고 복제 주소와 브랜치 규칙을 확인하세요.
- [ ] 공개 직전 새 이력과 PR·로그를 다시 검사하세요. 로컬 `make check`는 과거 기록과 GitHub 로그를 검사하지 않습니다.
- [ ] 공개 후 로그아웃 상태에서 복제하고 [secret scanning](https://docs.github.com/en/code-security/secret-scanning/introduction/about-secret-scanning)과 [push protection](https://docs.github.com/en/code-security/secret-scanning/introduction/about-push-protection)의 활성 상태를 확인하세요.

## 개발 환경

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
