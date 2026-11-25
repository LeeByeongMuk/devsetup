# devsetup 첫 구축 계획

새 Apple Silicon 맥에서 평소 쓰는 터미널과 개발 도구를 복원하고, 현재 맥에서도 적용 전에 무엇이 바뀌는지 확인한다. 첫 작업은 임시 홈 하나에서 zsh와 tmux 설정을 복원하는 것이다. 그 흐름이 검증되면 패키지, Git, Ghostty 순서로 범위를 넓힌다.

## 현재 맥에서 확인한 내용

2026-11-25 기준 macOS 26.6.2 arm64, Homebrew 경로는 `/opt/homebrew`다. 아래에서 ‘설치됨’은 관찰한 상태이며 새 맥의 필수 목록은 다음 단계에서 선별한다.

| 영역 | 관찰 | 이관 시 결정 |
|---|---|---|
| zsh | `~/.zprofile`과 `~/.zshrc` 모두 `~/.local/bin`과 Antigravity 관련 경로를 다룬다. Bun 실행 파일과 완성 스크립트는 `~/.bun/`에 있다. | 로그인 셸과 대화형 셸에서 필요한 경로를 한 번씩만 추가한다. 앱이나 완성 파일이 없는 새 맥에서도 셸이 열린다. |
| Homebrew | formula 60개, cask 4개. 직접 설치로 기록된 formula는 17개다. Git, gh, jq, ripgrep, tmux, Node, pnpm, uv가 있고, CocoaPods·EAS CLI·AWS CLI·Ollama처럼 용도가 구분되는 도구도 있다. | 기본 CLI부터 Brewfile에 명시한다. 프로젝트 도구와 GUI 앱은 실제 설치 필요가 확인될 때 추가한다. |
| 런타임 | 이 세션에서 Node·pnpm·uv는 Homebrew, Bun은 사용자 홈에서 실행된다. 인접 프로젝트의 `.nvmrc`에는 Node 22·24·26이 함께 쓰인다. | 현재 버전을 전역 표준으로 고정하지 않는다. 프로젝트별 버전 전환이 필요해지는 단계에 관리자 도입 여부를 결정한다. |
| Git | `~/.gitconfig`에 사용자 정보와 Git LFS 필터가 있고 `~/.config/git/ignore`도 있다. 현재 세션의 PATH에서는 `git-lfs`를 찾을 수 없다. | 공용 ignore부터 검토한다. 이름·이메일은 기기에서 입력한다. LFS를 사용하는 프로젝트가 있는지와 일반 터미널의 실행 경로를 확인한 뒤 필터와 패키지를 함께 다룬다. |
| 터미널 | tmux에는 마우스 설정이 있다. Ghostty 설정은 `~/Library/Application Support/com.mitchellh.ghostty/config.ghostty`, 테마 두 파일은 `~/.config/ghostty/themes/`에 있다. iTerm도 설치돼 있다. | tmux는 첫 검증 대상으로 삼는다. Ghostty는 설정과 참조 테마를 한 단위로 검증한다. iTerm 설정 내보내기는 실제 복원 수요가 생기면 추가한다. |
| 에이전트 | `dotagents`가 규칙·스킬·훅을 제공한다. 그 저장소에는 별도 선택형 셸·Git 프로필도 있으나, 현재 홈에서 기본 배치 경로와 zsh·Git의 참조는 발견되지 않았다. | `devsetup`은 셸·Git·터미널·패키지를 맡는다. AI 도구 설정은 기존 `dotagents` 설치 절차로 연결한다. |

## 관리 방식

- `chezmoi`를 사용해 저장소의 `home/`과 실제 홈의 차이를 먼저 본다. 현재 세션에서 chezmoi는 발견되지 않았으므로 구현 첫 단계에서 도구 준비와 설정 적용을 별개로 다룬다. 루트의 `.chezmoiroot`가 `home/`을 가리키도록 한다.
- 저장소 루트의 `Brewfile`은 새 맥에 의도적으로 설치할 도구 목록이다. chezmoi로 설정을 적용하는 명령과 Homebrew 패키지를 설치하는 명령을 분리한다.
- 저장소에는 검토한 파일과 옵션만 담는다. Git 신원·서명과 자격 증명, SSH 키, 서비스 로그인, 기기별 경로와 로컬 override는 기기에 둔다. 셸·Git 원본에 필요한 로컬 값이 있으면 적용 전 보존 위치부터 확인한다.
- 참고 저장소에서 채택할 부분은 배포 원본을 모으는 구조, 선언형 패키지 목록, 임시 홈 검증이다. 현재 맥의 설정을 기준으로 새로 작성한다. 첫 버전의 대상은 Apple Silicon macOS이며 Linux, 백그라운드 자동 업데이트, macOS 시스템 설정 일괄 변경은 후속 수요가 생길 때 결정한다.

## 구현 순서와 완료 기준

| 순서 | 작업 | 다음 단계로 넘어가는 기준 |
|---|---|---|
| 1. 셸과 tmux | 현재 두 zsh 파일의 PATH 우선순위를 기록하고 공통 경로와 대화형 완성을 정리한다. `home/`에 zsh와 tmux 원본을 작성한다. | **AC-1** 임시 HOME에서 적용한 뒤 로그인·대화형 zsh가 오류 없이 열리고 `~/.local/bin`이 한 번만 나온다. Bun이 있는 경우와 없는 경우를 확인한다. 별도 tmux 서버에서 기존 마우스 옵션이 재현된다. |
| 2. 패키지 | Git·gh·jq·ripgrep·tmux를 기본 후보로 삼고 chezmoi 준비 방법을 적는다. Node·pnpm·uv·Bun은 실제 프로젝트가 기대하는 설치 경로와 버전 우선순위를 확인해 넣는다. | **AC-2** `brew bundle check --no-upgrade --file=Brewfile`로 설치 여부를 판별할 수 있고, 문서에서 누락 확인과 설치를 따로 실행할 수 있다. 기본 셋업이 프로젝트의 Node 버전을 강제하지 않는다. |
| 3. Git과 Ghostty | 공용 Git ignore, Ghostty 설정, 사용 테마를 이관한다. Git LFS 사용 여부를 확인해 필요한 경우 패키지와 필터를 함께 구성한다. | **AC-3** 임시 홈에서 ignore 규칙이 작동하고, 기존 Git 사용자 정보와 로컬 설정은 유지된다. Ghostty 설정이 가리키는 테마를 복원 경로에서 찾을 수 있다. |
| 4. 현재 맥에서 검토 | 임시 홈과 별도 chezmoi 설정·상태·캐시에서 두 차례 적용한다. 실제 홈에는 적용 예정 파일을 비교하고 기존 파일의 백업·복원 절차를 작성한다. | **AC-4** 두 번째 임시 적용의 diff가 비어 있고, 기존 설정이 있는 경우의 복원도 검증한다. 실제 홈의 변경 후보가 앞 단계에서 정한 경로 안에 있다. |
| 5. 새 맥 설치 안내 | Homebrew 준비 → 기본 패키지 확인·설치 → 셸·터미널 설정 미리보기와 적용 → 선택적 `dotagents` 설치 순으로 README를 작성한다. | **AC-5** 각 단계의 확인 명령이 있고, AI 설정이 필요한 경우에만 기존 저장소의 `managed` 설치와 `make doctor`로 이어진다. 실제 새 맥에서 검증한 항목과 임시 홈에서 검증한 항목을 구분한다. |

**다음 작업**은 1단계다. 작업 시작 시 일반 터미널에서 셸 경로 우선순위를 한 번 확인한다. Codex 세션에서는 Git과 jq가 시스템 경로에서, ripgrep은 Codex 번들에서 선택되므로 이 세션의 PATH를 그대로 새 맥의 기준으로 쓰지 않는다.

## 근거

- 참고 저장소의 [홈 디렉터리 구조](https://github.com/kimchanhyung98/dotfiles/tree/main/home)와 [임시 환경 테스트](https://github.com/kimchanhyung98/dotfiles/blob/main/tests/lib/chezmoi-test.sh)
- 기존 [dotagents 환경 프로필](../dotagents/environment/README.md)과 [에이전트 설치 절차](../dotagents/docs/install.md) (두 저장소를 같은 상위 폴더에 둔 로컬 배치 기준)
- [chezmoi diff](https://www.chezmoi.io/reference/commands/diff/)와 [Homebrew Bundle](https://docs.brew.sh/Manpage#bundle-subcommand)
