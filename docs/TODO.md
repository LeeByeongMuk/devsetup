# 공개 전 점검표

## 저장소 공개

> [!WARNING]
> 기존 커밋과 GitHub의 임시 병합 커밋에서 비공개용이 아닌 작성자 이메일이 확인됐습니다. 새 커밋의 주소를 바꿔도 기존 기록은 남습니다. 공개 범위를 결정하기 전까지 저장소를 비공개로 유지하세요.

- [x] 현재 저장소의 브랜치·태그와 닫힌 PR을 포함해 Git 이력을 Gitleaks로 검사하고 작성자·커미터 이메일을 확인했습니다. PR·이슈·댓글과 조회 가능한 Actions 로그, 로그에 남은 임시 병합 커밋도 확인했습니다.
- [x] [빠른 시작](../README.md#빠른-시작)의 주소로 인증된 복제를 확인했습니다. 현재 `main`의 활성 규칙은 PR과 상태 검사를 요구하고 강제 푸시와 삭제를 차단합니다.
- [ ] [GitHub 이메일 설정](https://docs.github.com/en/account-and-profile/how-tos/email-preferences/setting-your-commit-email-address)에서 웹 작업에도 비공개용 주소를 쓰도록 설정하고 새 병합 커밋에서 확인하세요.
- [ ] 과거 이메일을 보호하려면 기존 저장소는 비공개로 보관하세요. 최종 승인한 소스만 검증해 새 저장소의 첫 커밋으로 만들고 복제 주소와 브랜치 규칙을 다시 확인하세요. 위 경고와 완료 표시는 기존 저장소의 기록이므로 새 저장소에 넣기 전에 지우거나 다시 확인하세요.
- [ ] 공개 직전 최종 이력과 새 PR·로그를 다시 검사하세요. 로컬 `make check`는 과거 기록과 GitHub 로그를 검사하지 않습니다.
- [ ] 공개 후 로그아웃 상태에서 복제하고 [secret scanning](https://docs.github.com/en/code-security/secret-scanning/introduction/about-secret-scanning)과 [push protection](https://docs.github.com/en/code-security/secret-scanning/introduction/about-push-protection)의 활성 상태를 확인하세요.

## 개발 환경

| 항목 | 확인한 범위 | 남은 확인 |
| --- | --- | --- |
| 새 Mac | [macOS CI](../.github/workflows/check.yml)에서 임시 홈에 CLI와 런타임 설치 | Command Line Tools와 Homebrew가 없는 Apple Silicon Mac에서 전체 설치 후 새 터미널의 `doctor`와 `diff` 확인 |
| 웹 | [임시 프로젝트](../tooling/tests/mise_test.sh)에서 Node·pnpm 버전 출처, 잠금 파일 설치, 테스트와 Git 훅 실행 | 실제 프로젝트의 IDE 작업과 GitHub Desktop 커밋 훅에서 동일 버전 확인 |
| Android | JDK로 Java 17 대상 컴파일과 실행 확인 | [IDE와 CLI의 JDK](manual-setup.md#프로젝트별-도구)를 맞추고 프로젝트의 Gradle Wrapper로 디버그 빌드 |
| [VS Code](manual-setup.md#vs-code) | 임시 프로필에서 확장 14개 설치와 터미널의 `Shift+Enter` 확인 | 탐색기에서 `Ctrl+N`·`Ctrl+Shift+N` 확인. 기존 프로필을 유지한다면 확장 목록과 단축키 충돌 확인 |
| [macOS 설정](manual-setup.md#macos) | [macOS CI](../.github/workflows/check.yml)에서 `macos apply` 후 `macos check` 통과 | 로그아웃 후 다시 로그인해 다크 모드, Dock, Finder와 한영 전환 확인 |
| [Ghostty](manual-setup.md#ghostty) | 테마, 글꼴 및 두 키 매핑을 Ghostty CLI로 확인 | 사용하는 터미널 앱에서 `Shift+Enter` 줄바꿈과 `Cmd+V` 이미지 첨부 확인 |
