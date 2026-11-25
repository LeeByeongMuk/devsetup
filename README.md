# devsetup

Apple Silicon 맥에서 내가 쓰는 셸, 터미널, 개발 도구를 다시 구성하기 위한 저장소다. 홈에 적용할 설정은 chezmoi로, 기본 패키지는 Homebrew의 Brewfile로 관리한다.

## 관리 범위

- zsh에서 개인 실행 파일과 Bun을 찾는 경로
- tmux와 Ghostty의 터미널 설정
- Git의 공용 ignore 규칙과 개발용 CLI 패키지

에이전트 규칙·스킬·훅은 별도 저장소인 `dotagents`에서 관리한다. 개인 맥의 설정을 어떻게 선별하고 검증할지는 [첫 구축 계획](PLAN.md)에 정리했다.
