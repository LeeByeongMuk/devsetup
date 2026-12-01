# devsetup

Apple Silicon Mac에 개발 도구를 설치하고 평소 쓰는 zsh, tmux, Ghostty와 VS Code 단축키를 복원합니다. 저장소를 받은 뒤 `./devsetup install`을 실행하면 기본 개발 환경이 준비됩니다.

## 빠른 시작

처음 쓰는 Mac에서는 Homebrew를 설치하고 설치기가 안내하는 `brew shellenv`를 현재 터미널에 적용하세요. 이 저장소는 비공개이므로 복제하려면 GitHub 인증이 필요합니다. [Homebrew 설치 안내](https://docs.brew.sh/Installation)

```sh
brew install gh
gh auth login
gh repo clone LeeByeongMuk/devsetup
cd devsetup
```

Git 인증이 준비돼 있으면 `git clone https://github.com/LeeByeongMuk/devsetup.git`으로도 받을 수 있습니다. 저장소 루트에서 실행하세요.

```sh
./devsetup install
```

Homebrew 준비 → 기본 CLI 6개 설치 → 홈 설정 적용 → mise 런타임(Node LTS, pnpm, JDK LTS) 설치 → `doctor` 순으로 진행합니다. 중간에 실패하면 원인을 해결하고 같은 명령을 다시 실행하세요. 설치가 끝나면 새 터미널을 열거나 `exec /bin/zsh -l`로 현재 셸에 설정을 반영하세요.

적용 전 차이를 보려면 `./devsetup packages install` 후 `./devsetup diff`를 실행하세요. 설치 중 충돌하면 `skip`은 해당 파일을 보존하고 다음 단계로 진행합니다. `quit`은 설치를 중단합니다. 그 전에 덮어쓴 파일은 `./devsetup restore`로 복원할 수 있습니다.

VS Code 단축키 파일이 없으면 터미널용 `Shift+Enter`를 추가한 파일을 만듭니다. 기존 파일에는 원하는 항목만 직접 복사하세요. [단축키 원본](home/private_Library/private_Application%20Support/private_Code/User/keybindings.json)

## 선택 앱과 기기별 설정

- 앱·글꼴·VS Code 확장 전체는 `./devsetup packages install apps`로, Ghostty 하나만 필요하면 `brew install --cask ghostty`로 설치합니다. 누락 목록만 보려면 `./devsetup packages check` 또는 `./devsetup packages check apps`를 실행하세요. 두 묶음 모두 `--no-upgrade`로 설치하며 새 패키지에 필요한 의존성은 갱신될 수 있습니다. [기본 CLI 목록](Brewfile) · [선택 앱 목록](Brewfile.apps)
- 기기별 경로와 함수는 `~/.zprofile.local` 또는 `~/.zshrc.local`에, 기기별 런타임 버전은 `~/.config/mise/config.local.toml`에 둡니다. mise 설정·데이터 경로를 바꿀 때는 `~/.zshenv`에서 지정하고 `mise config ls`로 읽는 설정을 확인하세요. 공통 설정은 [home/](home/)을 수정한 뒤 `apply`로 반영합니다.
- 프로젝트가 `.nvmrc`, `.node-version`, `package.json`의 `packageManager` 또는 `mise.toml`로 버전을 지정하면 해당 디렉터리에서 `mise install`을 실행하세요. [전역 기본값](home/dot_config/mise/config.toml) · [프로젝트별 예외와 수동 복원](PLAN.md)
- 에이전트 설정은 Codex CLI와 Claude Code를 설치한 뒤 `dotagents`의 `managed` 방식으로 연결합니다. [Claude Code 설치](https://code.claude.com/docs/en/setup) · [dotagents 설치](https://github.com/LeeByeongMuk/dotagents/blob/main/docs/install.md#managed-설치)

## 홈 설정 되돌리기

`./devsetup backups`로 현재 홈의 백업을 확인하세요. `./devsetup restore`는 가장 최근에 덮어쓴 파일을, `./devsetup restore <백업 이름>`은 선택한 백업의 파일을 복원합니다. 내용·권한·심볼릭 링크가 복원되며 새로 추가한 파일은 남습니다. 복원 시 교체되는 현재 파일과 링크는 먼저 별도로 보관합니다. 적용 뒤 편집한 내용이 필요하면 출력된 `Pre-restore files` 경로에서 찾으세요.

| 이전 백업이나 중단된 작업 | 복구 방법 |
| --- | --- |
| 첫 번째 Mac의 `before-apply.*` | 백업의 `files/`와 현재 홈을 비교해 필요한 파일만 복사합니다. 건너뛴 파일도 백업에 포함됩니다. `initially-absent.txt`는 당시 없던 파일 목록입니다. |
| 이전 형식의 `manifest.tsv` | `~/.local/state/devsetup/backups/`에 있으면 백업 이름을 지정해 복원합니다. |
| 적용 중 중단된 `.pending.*` | `backups`가 알려주는 `files/`에서 원본을 확인해 복구하고 해당 디렉터리를 백업 목록 밖으로 옮깁니다. |

기본 백업은 `~/.local/state/devsetup/` 아래에 있습니다. `XDG_STATE_HOME`을 따로 지정했다면 당시 경로의 `devsetup/` 아래를 확인하세요.

## 상태와 저장소 변경 확인

`./devsetup doctor`는 로그인 셸과 비로그인 대화형 셸에서 Node·pnpm·Java가 mise가 선택한 실행 파일로 동작하는지 확인합니다. 설치 중 건너뛴 파일은 `kept`로 표시합니다. 나중에 `doctor`를 따로 실행하면 그 파일도 차이로 보고합니다.

푸시 전에 `make check`로 셸 문법, 패키지 목록 형식, 민감 정보와 회귀 테스트를 검사하세요. 일부 도구가 없으면 건너뛴 테스트가 출력됩니다. 민감 정보 검사는 저장소 파일과, 아직 원격 기본 브랜치에 없는 커밋의 작성자 메일·메시지·파일을 확인합니다. 계정·인증 정보, 이메일·Git 신원, 내부 주소·프로젝트명, 개인 경로·실명과 로컬 설정은 기기에 두고 파일, 커밋 메시지, PR 본문에 쓰지 않습니다. 실명·프로젝트명과 PR 본문은 검사가 찾지 못하므로 직접 확인하세요. [공개 전환 절차](PLAN.md#공개-전환)
