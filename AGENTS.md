# devsetup 작업 지침

Apple Silicon Mac의 개발 환경을 관리한다. [설치 범위와 복원 절차](README.md), [수동 설정](docs/manual-setup.md), [실기기에서 확인할 항목](docs/TODO.md)을 기준으로 작업한다.

- 패키지 목록은 `Brewfile*`, 홈 설정 원본은 `home/`, 진단과 설치 동작은 `devsetup`과 `tooling/scripts/`에서 관리한다. 실제 계정 정보와 에이전트의 개인 설정은 홈 원본에 넣지 않는다.
- 진단과 미리보기는 대상 프로젝트의 스크립트를 실행하거나 파일을 변경하지 않는다. 설치·적용·복원 동작을 검증할 때는 기존 테스트처럼 임시 홈과 대역을 사용한다. 실제 홈이나 시스템에 적용하는 작업은 사용자 요청 범위를 따른다.

## 검증

변경 후 `make check`를 실행한다. 도구 누락으로 건너뛴 검사는 결과에 구분한다. CI와 같은 도구가 준비됐으면 `DEVSETUP_REQUIRE_ALL_TESTS=1 make check`로 한 번에 검증한다. [검사 범위와 준비 사항](README.md#저장소-변경-검증)을 확인한다.
