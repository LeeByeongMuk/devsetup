# 남은 작업

## 저장소 공개

- [ ] 병합 커밋 `efeed66`과 `e0c2f6d`의 작성자 정보에 개인 이메일이 남아 있다. 이메일을 비공개로 유지하려면 기존 저장소는 비공개로 보관하고, 검증한 파일만 새 Git 이력으로 공개한다. 새 커밋과 웹 병합에는 GitHub의 비공개용 이메일을 설정한다. [GitHub 커밋 이메일 설정](https://docs.github.com/en/account-and-profile/how-tos/email-preferences/setting-your-commit-email-address)
- [ ] 병합된 `main`과 닫힌 PR의 커밋을 포함해 Gitleaks를 다시 실행한다. 마지막 검토 이후 바뀐 PR·이슈 본문도 확인한다.
- [ ] 공개할 저장소의 주소를 [빠른 시작](../README.md#빠른-시작)에 반영한다. 사용자 설치 테스트와 이력 검토를 마친 뒤 공개하고, GitHub에 로그인하지 않은 환경에서 복제해 확인한다.
- [ ] 공개 저장소에서 secret scanning과 push protection이 켜져 있는지 확인한다.
- [ ] `main`에 PR을 통한 변경만 허용하고 강제 푸시와 브랜치 삭제를 막는 규칙을 적용한다.

## 기존 개발 환경에서 확인할 항목

- [ ] 테스트용 Apple Silicon Mac에서 [빠른 시작](../README.md#빠른-시작)을 따라 설치한다. 새 터미널에서 `./devsetup doctor`를 실행하고 `./devsetup diff`에 직접 보존한 변경만 표시되는지 확인한다.
- [ ] 웹 프로젝트에서 루트·하위 디렉터리·IDE 태스크·GitHub Desktop 커밋 훅이 프로젝트가 지정한 Node 버전을 쓰는지 확인하고, 잠금 파일에 맞춰 의존성을 설치한 뒤 테스트를 실행한다.
- [ ] Android 프로젝트에서 IDE와 CLI의 JDK 버전을 맞춘 뒤 프로젝트의 Gradle Wrapper로 디버그 빌드를 완료한다. [프로젝트별 도구](manual-setup.md#프로젝트별-도구)
- [ ] VS Code와 Antigravity의 통합 터미널에서 `Shift+Enter`를 확인하고, 공통으로 배포할 단축키를 정한다. [앱 설정 복원](manual-setup.md#앱-설정-복원)
