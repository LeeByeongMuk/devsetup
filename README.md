# devsetup

Apple Silicon Mac에 기본 개발 도구를 설치하고 zsh, tmux, Ghostty, Git, mise와 VS Code 단축키 설정을 적용합니다. 기본 런타임은 Node LTS, pnpm, JDK LTS입니다.

## 빠른 시작

[Homebrew의 공식 지원 기준](https://docs.brew.sh/Installation#macos-requirements)은 Apple Silicon Mac에서 macOS 15(Sequoia) 이상입니다.

Git으로 저장소를 복제하세요. 비공개 저장소라면 먼저 접근 권한이 있는 GitHub 계정으로 HTTPS 인증을 설정하세요. macOS가 Command Line Tools 설치를 요청하면 설치를 마친 뒤 다시 실행하세요.

```sh
git clone https://github.com/LeeByeongMuk/devsetup.git
cd devsetup
```

먼저 홈 디렉터리에서 바뀔 파일을 확인하세요. 아래 명령은 Homebrew와 기본 CLI를 설치한 뒤 chezmoi로 차이를 보여줍니다. 홈 설정을 적용하는 단계는 다음 `install`입니다. [기본 CLI 목록](Brewfile)

```sh
./devsetup bootstrap
./devsetup packages install
./devsetup diff
```

다른 홈을 지정할 때는 신뢰하는 디렉터리의 절대 경로만 `DEVSETUP_HOME`에 넣으세요. `diff`와 `status`도 mise 설정 경로를 확인하려고 대상 홈의 `.zshenv`를 실행합니다. [zsh 시작 파일](https://zsh.sourceforge.io/Doc/Release/Files.html)

차이를 확인한 뒤 설치하세요.

```sh
./devsetup install
```

`install`은 기본 패키지를 확인하고 홈 설정을 적용한 뒤 mise 런타임을 설치합니다. 마지막에 `doctor`가 대화형 로그인 셸, 비로그인 대화형 셸, 비대화형 로그인 셸에서 도구의 경로와 실행 여부를 확인합니다. 설치 후 새 터미널을 열거나 `exec /bin/zsh -l`을 실행하세요. 나중에 같은 진단을 실행하려면 `./devsetup doctor`를 사용하세요.

`zsh -lc`로 실행하는 작업은 `~/.zshrc`를 읽지 않습니다. `install`과 `doctor`는 로그인 셸을 시작한 뒤 mise 설정 경로가 달라지는지 확인합니다. 현재 터미널에서 물려받은 경로가 있으면 그 값을 뺀 상태에서도 비교합니다. 셸마다 다른 설정이나 실행 파일을 선택한다는 안내가 나오면 `~/.zshenv`에서 공통 경로를 내보내고 `mise config ls`로 확인하세요. `ZDOTDIR`을 별도로 지정했다면 해당 디렉터리의 시작 파일에서 홈에 적용한 설정을 불러와야 합니다.

기존 Mac에서 pnpm 설치 중 Sigstore의 `bad protocol version` 오류가 나오면 `brew update && brew upgrade mise`로 mise를 갱신한 뒤 `./devsetup install`을 다시 실행하세요. Homebrew용 mise 2026.12.2에서 서명 검증 서버에 연결할 때 발생하던 오류가 수정됐습니다. [mise 수정 내역](https://github.com/jdx/mise/pull/16410)

홈 설정을 적용하려면 chezmoi 2.71.0 이상이 필요합니다. 기존 Mac에서 chezmoi의 `unknown flag` 오류가 나오면 `brew update && brew upgrade chezmoi`로 갱신한 뒤 다시 실행하세요. [chezmoi 2.71.0 변경 내역](https://github.com/twpayne/chezmoi/releases/tag/v2.71.0)

기존 홈 파일과 충돌하면 `skip`으로 해당 파일을 보존하고 계속할 수 있습니다. `quit`은 설치를 중단하며, 이미 덮어쓴 파일은 백업으로 되돌릴 수 있습니다. 설치 중 건너뛴 파일은 `kept`로 표시하고 이후 별도로 실행한 `doctor`에서는 차이로 보고합니다. [복원 방법](#홈-설정-되돌리기)

덮어쓰기를 선택하면 그 시점의 파일을 백업합니다. 복사하는 동안 원본 변경을 감지하면 적용을 중단합니다. 이미 바뀐 파일은 그대로 남으므로 `./devsetup diff`로 확인한 뒤 다시 적용하거나 백업에서 복원하세요.

VS Code 단축키 파일이 없으면 터미널용 `Shift+Enter`를 담은 파일을 만듭니다. 기존 파일을 쓰고 있다면 원하는 항목만 직접 복사하세요. [단축키 원본](home/private_Library/private_Application%20Support/private_Code/User/keybindings.json)

## 선택 앱과 기기별 설정

- 앱·글꼴·VS Code 확장 전체는 `./devsetup packages install apps`로, Ghostty 하나만 필요하면 `brew install --cask ghostty`로 설치합니다. 누락 목록은 `./devsetup packages check` 또는 `./devsetup packages check apps`로 확인하세요. 두 묶음 모두 `--no-upgrade`로 설치하며 새 패키지에 필요한 의존성은 갱신될 수 있습니다. [선택 앱 목록](Brewfile.apps)
- 각 Brewfile은 이 Mac에서 쓸 패키지의 일부만 담습니다. 설치 시 셸에서 상속한 Bundle 자동 정리 설정은 제외합니다. [Homebrew 환경 파일](https://docs.brew.sh/Manpage#environment)에서 `HOMEBREW_BUNDLE_FORCE_INSTALL_CLEANUP`이나 `HOMEBREW_BUNDLE_INSTALL_CLEANUP`을 켜 두었다면 설치가 중단됩니다. 표시된 `brew.env`의 해당 설정을 확인하세요.
- 기기별 경로와 함수는 `~/.zprofile.local` 또는 `~/.zshrc.local`에, 기기별 런타임 버전은 mise 설정 디렉터리의 `config.local.toml`에 둡니다. 공통 설정을 수정했다면 `./devsetup diff`로 확인한 뒤 `./devsetup apply`로 반영하세요. [공통 홈 설정](home/)
- mise 설정·데이터 경로를 바꾸려면 `~/.zshenv`에서 `MISE_CONFIG_DIR`·`MISE_DATA_DIR`를 절대 경로로 `export`하세요. `install`은 사용자 지정 경로에 활성 전역 설정이 없으면 기본 설정을 한 번 생성합니다. 기존 설치에서 경로를 바꾸면 이전 `~/.config/mise/config.toml`이 프로젝트 설정으로 읽힐 수 있습니다. `mise config ls`로 확인하고 필요하면 `MISE_IGNORED_CONFIG_PATHS`에 이전 파일 경로를 추가하세요. [mise 설정 우선순위](https://mise.jdx.dev/configuration.html#global-config)
- `XDG_CONFIG_HOME`을 다른 경로로 지정해도 devsetup은 Git과 Ghostty 공통 설정을 `~/.config`에 적용합니다. 각 앱이 실제로 읽는 파일에 원하는 항목을 반영하세요. [Git과 Ghostty 설정 경로 확인](docs/manual-setup.md#xdg_config_home을-바꾼-경우)
- 프로젝트가 `.nvmrc`, `.node-version`, `package.json`의 `packageManager`(npm·pnpm) 또는 `mise.toml`로 버전을 지정하면 해당 디렉터리에서 `mise install`을 실행하세요. [전역 기본값](home/dot_config/mise/config.toml) · [프로젝트별 도구와 수동 설정](docs/manual-setup.md)
- 에이전트 설정은 Codex CLI와 Claude Code를 설치한 뒤 dotagents의 `managed` 방식으로 연결합니다. [Claude Code 설치](https://code.claude.com/docs/en/setup) · [dotagents 설치](https://github.com/LeeByeongMuk/dotagents/blob/main/docs/install.md#managed-설치)

## 홈 설정 되돌리기

`./devsetup backups`는 현재 홈의 백업을 오래된 순서로 보여줍니다. `./devsetup restore`는 가장 최근 백업을, `./devsetup restore <백업 이름>`은 선택한 백업을 복원합니다. 덮어쓴 파일의 내용·권한·심볼릭 링크를 되돌리며 새로 추가된 파일은 남습니다.

목록과 자동 선택에는 devsetup이 붙인 날짜·시각 형식의 이름만 사용합니다. 이동이나 복사로 디렉터리 생성 시각이 바뀌었다면 내용을 확인한 뒤 백업 이름을 지정하세요. 목록에 `Incomplete backup`이 표시되면 자동 복원을 중단하므로 정상 백업 이름을 직접 지정하세요.

복원 시 교체되는 현재 파일과 링크는 별도로 보관합니다. 적용 뒤 편집한 내용이 필요하면 출력된 `Pre-restore files` 경로에서 찾으세요. 복원 준비 중 대상 파일의 변경을 감지하면 해당 파일을 교체하기 전에 중단합니다. 앞서 복원한 파일은 그대로 남으므로 편집 내용을 확인한 뒤 같은 백업으로 다시 실행하세요.

| 이전 백업이나 중단된 작업 | 복구 방법 |
| --- | --- |
| 이전 형식의 `before-apply.*` | 백업의 `files/`와 현재 홈을 비교해 필요한 파일만 복사합니다. 건너뛴 파일도 백업에 포함됩니다. `initially-absent.txt`는 당시 없던 파일 목록입니다. |
| 이전 형식의 `manifest.tsv` | `~/.local/state/devsetup/backups/`에 있으면 백업 이름을 지정해 복원합니다. |
| 손상된 `manifest.tsv` 또는 권한이 바뀐 백업 파일 | 복원을 시작하기 전에 중단합니다. 백업의 `files/`와 현재 홈을 비교해 필요한 파일과 원래 권한을 확인하세요. |
| 적용 중 중단된 `.pending.*` | `backups`가 알려주는 `files/`에서 원본을 확인해 복구하고 해당 디렉터리를 백업 목록 밖으로 옮깁니다. |

기본 백업은 `~/.local/state/devsetup/` 아래에 있습니다. `XDG_STATE_HOME`을 따로 지정했다면 당시 경로의 `devsetup/` 아래를 확인하세요.

## 저장소 변경 검증

`make check`는 셸 문법, 패키지 목록 형식, 민감 정보 패턴과 회귀 테스트를 검사합니다. 민감 정보 검사에는 기본 CLI에 포함된 ripgrep(`rg`)이 필요합니다. 작업 트리에서 수정하거나 지웠어도 Git에 스테이징한 내용은 검사하며, 해당 경로에는 `[staged]`를 표시합니다. Git이 무시하는 로컬 파일도 `.env.local`이나 개인 키처럼 민감한 파일명이면 검사에 걸리므로 체크아웃 밖에 보관하세요.

로컬에서 도구가 없거나 오래되어 건너뛴 테스트는 출력에 표시됩니다. Apple Silicon Mac에서 기본 CLI와 Ghostty를 설치한 뒤 `DEVSETUP_REQUIRE_ALL_TESTS=1 make check`를 실행하면 건너뛴 테스트도 실패로 처리합니다. GitHub Actions는 이 검사에 이어 빈 임시 홈에서 `./devsetup install`로 Node·pnpm·JDK를 설치하고 `./devsetup doctor`를 다시 실행합니다. [CI 설정](.github/workflows/check.yml)

공개 전에는 과거 커밋의 작성자·커미터 이메일, 삭제한 파일, 닫힌 PR도 확인하세요. 계정·인증 정보, 이메일·Git 신원 설정, 내부 주소·프로젝트명, 다른 사람의 실명과 개인 경로는 기기에 보관하고 커밋 메시지와 PR 본문에도 쓰지 마세요. [공개 전 점검](docs/TODO.md#저장소-공개)

[남은 작업](docs/TODO.md) · [MIT 라이선스](LICENSE)
