# 남은 작업

## 저장소 공개

- [ ] 공개할 저장소의 브랜치·태그와 닫힌 PR까지 Gitleaks로 검사한다. 커밋의 작성자·커미터 이메일, PR·이슈·댓글과 Actions 로그도 확인한다. PR의 임시 병합 커밋은 이전 실행 로그에 남은 SHA로 조회될 수 있다.
- [ ] 과거 이메일을 비공개로 유지해야 하면 기존 저장소는 비공개로 보관하고, 검증한 소스 파일만 새 저장소의 첫 커밋에 담는다. 새 커밋과 웹 병합에는 GitHub의 비공개용 이메일을 설정한다. [GitHub 커밋 이메일 설정](https://docs.github.com/en/account-and-profile/how-tos/email-preferences/setting-your-commit-email-address)
- [ ] [빠른 시작](../README.md#빠른-시작)의 복제 주소를 확인하고, 공개 후 GitHub에 로그인하지 않은 환경에서 복제한다.
- [ ] 공개 저장소에서 secret scanning과 push protection이 켜져 있는지 확인한다.
- [ ] `main`에 PR을 통한 변경만 허용하고 강제 푸시와 브랜치 삭제를 막는 규칙을 적용한다.

## 기존 개발 환경에서 확인할 항목

- [ ] Command Line Tools와 Homebrew가 없는 Apple Silicon Mac에서 [빠른 시작](../README.md#빠른-시작)을 따라 최초 설치한다. 새 터미널에서 `./devsetup doctor`를 실행하고 `./devsetup diff`에 직접 보존한 변경만 표시되는지 확인한다. macOS CI는 두 도구가 설치된 환경에서 시작한다.
- [ ] 웹 프로젝트에서 루트·하위 디렉터리·IDE 태스크·GitHub Desktop 커밋 훅이 프로젝트가 지정한 Node 버전을 쓰는지 확인하고, 잠금 파일에 맞춰 의존성을 설치한 뒤 테스트를 실행한다.
- [ ] Android 프로젝트에서 IDE와 CLI의 JDK 버전을 맞춘 뒤 프로젝트의 Gradle Wrapper로 디버그 빌드를 완료한다. [프로젝트별 도구](manual-setup.md#프로젝트별-도구)
- [ ] VS Code의 통합 터미널에서 `Shift+Enter`를 확인한다. VS Code 탐색기에서 `Ctrl+N`과 `Ctrl+Shift+N`을 확인하고 실제 사용하는 프로필의 확장을 [필수 앱 목록](../Brewfile.apps)과 비교한다. [VS Code 설정](manual-setup.md#vs-code)
- [ ] Ghostty에서 사용하는 터미널 앱별로 `Shift+Enter` 줄바꿈과 `Cmd+V` 이미지 첨부를 확인한다. [Ghostty 설정](manual-setup.md#ghostty)
