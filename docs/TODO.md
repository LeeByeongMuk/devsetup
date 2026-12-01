# 남은 작업

## 저장소 공개

- [ ] 병합된 `main`과 닫힌 PR의 커밋을 포함해 Gitleaks를 다시 실행한다. 마지막 검토 이후 바뀐 PR·이슈 본문도 확인한다.
- [ ] 저장소를 공개로 전환하고, GitHub에 로그인하지 않은 환경에서 [빠른 시작](../README.md#빠른-시작)의 HTTPS 주소로 복제되는지 확인한다.
- [ ] 공개 저장소에서 secret scanning과 push protection이 켜져 있는지 확인한다.
- [ ] `main`에 PR을 통한 변경만 허용하고 강제 푸시와 브랜치 삭제를 막는 규칙을 적용한다.

## 기존 개발 환경에서 확인할 항목

- [ ] 웹 프로젝트에서 루트·하위 디렉터리·IDE 태스크·GitHub Desktop 커밋 훅이 프로젝트가 지정한 Node 버전을 쓰는지 확인하고, 잠금 파일에 맞춰 의존성을 설치한 뒤 테스트를 실행한다.
- [ ] Android 프로젝트에서 IDE와 CLI의 JDK 버전을 맞춘 뒤 프로젝트의 Gradle Wrapper로 디버그 빌드를 완료한다. [프로젝트별 도구](manual-setup.md#프로젝트별-도구)
- [ ] 임시 홈에서 devsetup과 dotagents의 `managed` 설치 순서를 바꿔 실행하고, 두 순서 모두 홈 설정과 에이전트 훅을 보존하는지 확인한다.
- [ ] VS Code와 Antigravity의 통합 터미널에서 `Shift+Enter`를 확인하고, 공통으로 배포할 단축키를 정한다. [앱 설정 복원](manual-setup.md#앱-설정-복원)
