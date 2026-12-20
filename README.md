# devsetup

Apple Silicon Mac에 개발 도구를 설치하고 터미널과 편집기 설정을 적용합니다. [`devsetup`](devsetup)은 터미널에서 입력한 명령에 따라 설치와 점검을 진행하는 셸 스크립트입니다. 설치할 도구와 버전은 아래 표의 설정 파일에서 고릅니다.

[설치 항목](#설치-항목) · [Node 설치 과정](#nodejs는-어디서-설치하나요) · [빠른 시작](#빠른-시작) · [명령어](#명령어) · [저장소 구조](#저장소-구조) · [홈 설정](#홈-설정) · [복원](#홈-설정-되돌리기) · [문제 해결](#문제-해결) · [검증](#저장소-변경-검증)

## 설치 항목

**`./devsetup install`은 [Brewfile](Brewfile)과 [Brewfile.apps](Brewfile.apps)를 모두 설치합니다.** [Brewfile.optional](Brewfile.optional)은 선택입니다. 아래 표에서 필요한 목록을 먼저 열어 보세요.

| 구분 | 필수 설치 항목 | 원본 |
| --- | --- | --- |
| 기본 도구 | chezmoi(홈 설정), jq(JSON 처리), ripgrep(검색), mise(버전 관리) | [Brewfile](Brewfile) |
| Git | Git, Git LFS, GitHub CLI(`gh`) | [Brewfile](Brewfile) |
| 개발 CLI | Bun, EAS CLI(`eas`), pipx, uv | [Brewfile](Brewfile) |
| 터미널 에이전트 | Claude Code(`claude`), Codex CLI(`codex`), Kimi Code(`kimi`) | [Brewfile](Brewfile) |
| 데스크톱 앱 | Slack, Google Chrome, ChatGPT, Claude Desktop, iTerm2, Docker Desktop | [Brewfile.apps](Brewfile.apps) |
| 편집기·글꼴 | WebStorm, JetBrains Toolbox, VS Code, JetBrains Mono | [Brewfile.apps](Brewfile.apps) |
| VS Code 확장 14개 | ESLint, Prettier, 한국어 언어 팩, vscode-icons, Tailwind CSS IntelliSense, Pretty TypeScript Errors, GitLens, Todo Tree, Better Comments, DotENV, Image Preview, i18n Ally, Auto Rename Tag, Code Spell Checker | [Brewfile.apps](Brewfile.apps) |
| 개발 환경 기본 버전 | Node.js LTS, pnpm 최신 버전, JDK LTS | [mise 설정](home/dot_config/mise/config.toml) |
| 홈 설정 | zsh, Git, mise, Ghostty와 VS Code 설정·단축키 | [적용 경로](#홈-설정) |

Claude Code와 Docker의 VS Code 확장은 설치하지 않습니다. 기존 앱은 `/Applications`와 `~/Applications`에서 확인하므로 Toolbox로 설치한 WebStorm도 그대로 쓸 수 있습니다. 계정이 필요한 앱은 설치까지만 합니다. 로그인, 대화 기록, 브라우저 프로필과 계정 동기화는 각 기기에서 관리하세요.

| 선택 항목 | 설치·적용 방법 |
| --- | --- |
| Ghostty, Herdr TUI, GitHub Desktop, Rectangle, Amphetamine, 카카오톡 | Mac App Store에 로그인한 뒤 `./devsetup packages install optional`로 [선택 목록](Brewfile.optional)을 설치합니다. Ghostty만 필요하면 `brew install --cask ghostty`를 사용하세요. |
| Xcode | iOS 개발에 필요할 때 [Mac App Store](https://apps.apple.com/kr/app/xcode/id497799835)에서 따로 받습니다. |
| egasu | [최신 정식 릴리스](https://github.com/kimchanhyung98/egasu/releases/latest)에서 DMG를 받아 응용 프로그램으로 옮깁니다. |
| macOS | `./devsetup macos check`로 비교하고 `./devsetup macos apply`로 적용합니다. [적용 범위](docs/manual-setup.md#macos) |

## Node.js는 어디서 설치하나요?

`./devsetup packages install`은 버전 관리 도구인 **mise**를 설치합니다. Homebrew가 다른 도구의 의존성으로 Node를 가져올 수도 있습니다. **Node.js는 `./devsetup install` 중에 mise가 설치**합니다. 스크립트를 읽을 때는 [devsetup](devsetup)에서 `cmd_install()`을 검색하면 아래 순서가 나옵니다.

| 순서 | 스크립트에서 찾을 이름 | 실제로 하는 일 |
| --- | --- | --- |
| 1 | `cmd_bootstrap` | Homebrew를 준비합니다. |
| 2 | `cmd_packages install` | [Brewfile](Brewfile)의 기본 도구를 설치합니다. [Git LFS 필터](https://github.com/git-lfs/git-lfs/blob/main/docs/man/git-lfs-install.adoc)도 초기화합니다. 저장소 훅과 Git 신원 설정은 건드리지 않습니다. |
| 3 | `cmd_apply` | [home/](home/)의 설정을 적용합니다. 기본 버전은 [config.toml](home/dot_config/mise/config.toml)의 `[tools]`에서 정합니다. |
| 4 | `cmd_packages install apps` | [필수 앱과 글꼴, VS Code 확장](Brewfile.apps)을 설치합니다. |
| 5 | [install-runtimes.zsh](tooling/scripts/install-runtimes.zsh) | 사용할 설정을 찾고 `mise install`로 Node.js, pnpm, JDK를 설치합니다. |
| 6 | `cmd_doctor` | 새 셸에서 `node`, `pnpm`, `java`, `javac`의 경로와 실행 여부를 검사합니다. |

설치 후 새 터미널에서 `mise current`와 `node --version`으로 확인하세요. 프로젝트가 별도 버전을 지정했다면 해당 폴더에서 `mise install`을 실행합니다. [프로젝트별 도구](docs/manual-setup.md#프로젝트별-도구)

## 빠른 시작

[Homebrew의 공식 지원 기준](https://docs.brew.sh/Installation#macos-requirements)은 Apple Silicon Mac에서 macOS 15(Sequoia) 이상입니다.

Git으로 저장소를 복제하세요. 비공개 저장소라면 먼저 접근 권한이 있는 GitHub 계정으로 HTTPS 인증을 설정하세요. macOS가 Command Line Tools 설치를 요청하면 설치를 마친 뒤 다시 실행하세요.

```sh
git clone https://github.com/LeeByeongMuk/devsetup.git
cd devsetup
```

### 1. 기본 도구를 설치하고 변경 내용 확인하기

다음 명령은 Homebrew와 기본 명령줄 도구를 설치합니다. 마지막 `diff`에서 기존 홈 파일과 저장소 설정의 차이를 확인하세요. 아직 홈 설정은 적용되지 않습니다.

```sh
./devsetup bootstrap
./devsetup packages install
./devsetup diff
```

`DEVSETUP_HOME`은 홈 설정과 런타임의 대상만 바꿉니다. Homebrew 패키지와 앱, VS Code 확장은 현재 Mac에 설치됩니다. 다른 홈을 지정할 때는 신뢰하는 디렉터리의 절대 경로만 `DEVSETUP_HOME`에 넣으세요. `diff`와 `status`도 mise 설정 경로를 확인하려고 대상 홈의 `.zshenv`를 실행합니다. [zsh 시작 파일](https://zsh.sourceforge.io/Doc/Release/Files.html)

### 2. 홈 설정과 개발 환경 적용하기

```sh
./devsetup install
```

기존 파일과 충돌하면 `diff`로 내용을 비교하세요. `skip`은 기존 파일을 유지하고, `overwrite`는 원본을 백업한 뒤 교체합니다. `quit`으로 중단해도 앞서 적용한 변경은 남습니다. [홈 설정 되돌리기](#홈-설정-되돌리기)

설치가 끝나면 새 터미널을 열거나 `exec /bin/zsh -l`을 실행하세요. 저장소로 돌아와 `./devsetup doctor`로 다시 진단할 수 있습니다. 건너뛴 파일은 설치 직후 자동 진단에서 `kept`로 표시되고, 이후 직접 실행한 진단에서는 차이로 표시됩니다.

## 명령어

저장소 최상위 폴더에서 실행하세요. 설치된 환경에서 공통 설정만 갱신할 때는 `./devsetup diff`로 먼저 확인하고 `./devsetup apply`를 실행합니다.

| 명령어 | 하는 일 |
| --- | --- |
| `./devsetup help` | 명령어와 환경 변수를 표시합니다. |
| `./devsetup install` | Homebrew 준비 → 기본 도구 설치 → 홈 설정 적용 → 필수 앱 설치 → mise로 런타임 설치 → 진단 순으로 실행합니다. |
| `./devsetup bootstrap` | Homebrew가 없으면 설치하고 실행 여부를 확인합니다. |
| `./devsetup packages check` | 누락된 기본 도구를 확인합니다. |
| `./devsetup packages install` | 누락된 기본 도구를 설치합니다. |
| `./devsetup packages check apps` | 누락된 필수 앱, 글꼴, 확장을 확인합니다. |
| `./devsetup packages install apps` | 누락된 필수 앱, 글꼴, 확장을 설치합니다. |
| `./devsetup packages check optional` | 선택 앱에서 빠진 항목을 확인합니다. |
| `./devsetup packages install optional` | 선택 앱을 설치합니다. App Store 로그인이 필요합니다. |
| `./devsetup install --cli-only` · `./devsetup doctor --cli-only` | 필수 앱·글꼴·확장을 생략합니다. 홈 설정과 런타임은 포함합니다. |
| `./devsetup macos check` · `./devsetup macos apply` | 현재 사용자의 화면 모드, Dock, Finder, 입력 소스를 비교하거나 적용합니다. |
| `./devsetup status` | 저장소와 다른 홈 파일의 목록을 보여줍니다. |
| `./devsetup diff` | 홈 파일에서 바뀔 내용을 줄 단위로 보여줍니다. |
| `./devsetup apply` | 교체할 파일을 백업하고 홈 설정만 적용합니다. |
| `./devsetup backups` | 현재 홈의 백업을 오래된 순서로 나열합니다. |
| `./devsetup restore` | 최신 백업을 복원합니다. 특정 백업은 `./devsetup restore <백업 이름>`으로 선택합니다. |
| `./devsetup doctor` | 필수 도구와 앱, 셸별 실행 경로, 런타임, 홈 설정을 진단합니다. |
| `make help` | 저장소 검사 명령을 표시합니다. |
| `make check` 또는 `make test` | [저장소 검사와 회귀 테스트](#저장소-변경-검증)를 실행합니다. |

`packages check`와 `packages install`은 그룹을 생략하면 `base`를 사용합니다. 세 그룹 모두 `--no-upgrade`로 설치하며 새 패키지에 필요한 의존성은 갱신될 수 있습니다.

## 저장소 구조

```text
devsetup/
├── README.md              설치와 사용 방법
├── devsetup               명령어 실행, 설정 적용, 백업과 복원, 진단
├── Brewfile               기본 명령줄 도구
├── Brewfile.apps          필수 앱, 글꼴, VS Code 확장
├── Brewfile.optional      선택 앱과 App Store 항목
├── .chezmoiroot           홈 설정 원본 폴더를 home/으로 지정
├── home/
│   ├── .chezmoiignore     기존 VS Code 파일과 별도 mise 경로의 적용 예외
│   ├── dot_zprofile       로그인 셸
│   ├── dot_zshrc          대화형 셸
│   ├── dot_config/        Ghostty, mise, Git 설정
│   └── private_Library/   macOS용 VS Code 설정과 단축키
├── docs/                  수동 설정 안내와 공개 전 점검표
├── Makefile               make check와 make test 실행
├── tooling/
│   ├── scripts/           런타임 설치, 저장소 검사, 민감 정보 검사
│   │   └── macos.swift    별도 명령으로 macOS 설정 확인과 적용
│   └── tests/             설치와 복원, 셸, 버전 선택, 민감 정보 검사의 회귀 테스트
├── .github/workflows/     GitHub Actions 자동 검사
├── .gitignore             이 저장소에서 제외할 로컬 파일
└── LICENSE                MIT 라이선스
```

설치할 패키지를 바꾸려면 [Brewfile](Brewfile), [Brewfile.apps](Brewfile.apps), [Brewfile.optional](Brewfile.optional)을, 공통 설정을 바꾸려면 [home/](home/)을 엽니다. 검사 항목은 [검사 스크립트](tooling/scripts/check.sh)와 [테스트 폴더](tooling/tests/)에서 확인할 수 있습니다.

## 홈 설정

chezmoi는 [`.chezmoiroot`](.chezmoiroot)가 가리키는 `home/`을 사용자 홈(`~`)에 대응시킵니다. `dot_`는 이름 앞의 점(`.`)으로 바뀌고, `private_`는 접근 권한을 제한하는 표시라서 실제 이름에서 빠집니다.

| `home/` 아래 원본 | Mac의 기본 적용 경로 | 바뀌는 내용 |
| --- | --- | --- |
| [dot_zprofile](home/dot_zprofile) | `~/.zprofile` | 로그인 셸에 Homebrew, mise, 개인 실행 경로를 등록합니다. |
| [dot_zshrc](home/dot_zshrc) | `~/.zshrc` | 대화형 셸에서 개인 실행 경로, Bun 자동 완성과 mise를 활성화합니다. 두 셸 모두 기존 Bun, Kimi, Toolbox 실행 경로를 인식합니다. |
| [dot_config/ghostty/config.ghostty](home/dot_config/ghostty/config.ghostty) | `~/.config/ghostty/config.ghostty` | JetBrains Mono 14pt, 좌우·상하 여백 8, 최소 대비 1, `Shift+Enter`와 `Cmd+V`를 설정합니다. |
| [dot_config/ghostty/themes/](home/dot_config/ghostty/themes/) | `~/.config/ghostty/themes/` | 밝은 화면에서 Herdr Paper, 어두운 화면에서 Herdr Graphite를 사용합니다. |
| [dot_config/mise/config.toml](home/dot_config/mise/config.toml) | `~/.config/mise/config.toml` | 기본 버전과 프로젝트별 버전 파일을 지정합니다. |
| [dot_config/private_git/private_ignore](home/dot_config/private_git/private_ignore) | `~/.config/git/ignore` | Git에서 `mise.local.toml`과 `.claude/settings.local.json`을 무시합니다. |
| [private_Library/…/settings.json](home/private_Library/private_Application%20Support/private_Code/User/settings.json) | `~/Library/Application Support/Code/User/settings.json` | JetBrains Mono, 자동 저장, 미니맵 숨김, 아이콘 테마, 상단 활동 표시줄과 명령 센터를 설정합니다. |
| [private_Library/…/keybindings.json](home/private_Library/private_Application%20Support/private_Code/User/keybindings.json) | `~/Library/Application Support/Code/User/keybindings.json` | 터미널의 `Shift+Enter`, 새 파일 `Ctrl+N`, 새 폴더 `Ctrl+Shift+N`을 지정합니다. |

**VS Code**의 두 파일은 [각각 없을 때만 생성](home/.chezmoiignore)합니다. 이미 있는 파일은 [수동 설정 안내](docs/manual-setup.md#vs-code)에 따라 필요한 항목을 옮기세요. 새 파일·폴더 단축키는 편집기와 터미널에 포커스가 없을 때 동작합니다.

**Ghostty**는 `Shift+Enter`를 일반 Enter와 구분해 전달합니다. `Cmd+V`는 기본 붙여넣기를 사용하며 이미지 첨부는 실행 중인 프로그램의 지원이 필요합니다. [줄바꿈과 이미지 붙여넣기 확인](docs/manual-setup.md#ghostty)

### 기기별 설정

- 기기별 경로와 함수는 `~/.zprofile.local` 또는 `~/.zshrc.local`에, 기기별 런타임 버전은 mise 설정 디렉터리의 `config.local.toml`에 둡니다.
- mise 설정·데이터 경로를 바꾸려면 `~/.zshenv`에서 `MISE_CONFIG_DIR`·`MISE_DATA_DIR`를 절대 경로로 `export`하세요. `install`은 사용자 지정 경로에 활성 전역 설정이 없으면 기본 설정을 한 번 생성합니다. 기존 설치에서 경로를 바꾸면 이전 `~/.config/mise/config.toml`이 프로젝트 설정으로 읽힐 수 있습니다. `mise config ls`로 확인하고 필요하면 `MISE_IGNORED_CONFIG_PATHS`에 이전 파일 경로를 추가하세요. [mise 설정 우선순위](https://mise.jdx.dev/configuration.html#global-config)
- `XDG_CONFIG_HOME`을 다른 경로로 지정해도 devsetup은 Git과 Ghostty 공통 설정을 `~/.config`에 적용합니다. 각 앱이 실제로 읽는 파일에 원하는 항목을 반영하세요. [Git과 Ghostty 설정 경로 확인](docs/manual-setup.md#xdg_config_home을-바꾼-경우)
- 프로젝트가 `.nvmrc`, `.node-version`, `package.json`의 `packageManager`(npm·pnpm) 또는 `mise.toml`로 버전을 지정하면 해당 디렉터리에서 `mise install`을 실행하세요. [전역 기본값](home/dot_config/mise/config.toml) · [프로젝트별 도구와 수동 설정](docs/manual-setup.md)
- 에이전트 설정은 Codex CLI와 Claude Code를 설치한 뒤 dotagents의 `managed` 방식으로 연결합니다. [dotagents 설치](https://github.com/LeeByeongMuk/dotagents/blob/main/docs/install.md#managed-설치)

## 홈 설정 되돌리기

덮어쓰기를 선택하면 그 시점의 파일을 백업합니다. 복사하는 동안 원본 변경을 감지하면 적용을 중단합니다. 이미 바뀐 파일은 그대로 남으므로 `./devsetup diff`로 확인한 뒤 다시 적용하거나 백업에서 복원하세요.

`./devsetup backups`는 현재 홈의 백업을 오래된 순서로 보여줍니다. `./devsetup restore`는 가장 최근 백업을, `./devsetup restore <백업 이름>`은 선택한 백업을 복원합니다. 덮어쓴 파일의 내용·권한·심볼릭 링크를 되돌리며 새로 추가된 파일과 설치한 패키지는 남습니다.

목록과 자동 선택에는 devsetup이 붙인 날짜·시각 형식의 이름만 사용합니다. 이동이나 복사로 디렉터리 생성 시각이 바뀌었다면 내용을 확인한 뒤 백업 이름을 지정하세요. 목록에 `Incomplete backup`이 표시되면 자동 복원을 중단하므로 정상 백업 이름을 직접 지정하세요.

복원 시 교체되는 현재 파일과 링크는 별도로 보관합니다. 적용 뒤 편집한 내용이 필요하면 출력된 `Pre-restore files` 경로에서 찾으세요. 복원 준비 중 대상 파일의 변경을 감지하면 해당 파일을 교체하기 전에 중단합니다. 앞서 복원한 파일은 그대로 남으므로 편집 내용을 확인한 뒤 같은 백업으로 다시 실행하세요.

| 이전 백업이나 중단된 작업 | 복구 방법 |
| --- | --- |
| 이전 형식의 `before-apply.*` | 백업의 `files/`와 현재 홈을 비교해 필요한 파일만 복사합니다. 건너뛴 파일도 백업에 포함됩니다. `initially-absent.txt`는 당시 없던 파일 목록입니다. |
| 이전 형식의 `manifest.tsv` | `~/.local/state/devsetup/backups/`에 있으면 백업 이름을 지정해 복원합니다. |
| 손상된 `manifest.tsv` 또는 권한이 바뀐 백업 파일 | 복원을 시작하기 전에 중단합니다. 백업의 `files/`와 현재 홈을 비교해 필요한 파일과 원래 권한을 확인하세요. |
| 적용 중 중단된 `.pending.*` | `backups`가 알려주는 `files/`에서 원본을 확인해 복구하고 해당 디렉터리를 백업 목록 밖으로 옮깁니다. |

기본 백업은 `~/.local/state/devsetup/` 아래에 있습니다. `XDG_STATE_HOME`을 따로 지정했다면 당시 경로의 `devsetup/` 아래를 확인하세요.

## 문제 해결

### 터미널과 IDE에서 도구 버전이 다를 때

`doctor`는 대화형 로그인 셸, 비로그인 대화형 셸, 비대화형 로그인 셸에서 도구의 경로와 실행 여부를 확인합니다.

`zsh -lc`로 실행하는 작업은 `~/.zshrc`를 읽지 않습니다. `install`과 `doctor`는 로그인 셸을 시작한 뒤 mise 설정 경로가 달라지는지 확인합니다. 현재 터미널에서 물려받은 경로가 있으면 그 값을 뺀 상태에서도 비교합니다. 셸마다 다른 설정이나 실행 파일을 선택한다는 안내가 나오면 `~/.zshenv`에서 공통 경로를 내보내고 `mise config ls`로 확인하세요. `ZDOTDIR`을 별도로 지정했다면 해당 디렉터리의 시작 파일에서 홈에 적용한 설정을 불러와야 합니다.

### 패키지 설치나 홈 설정 적용이 중단될 때

기존 Mac에서 pnpm 설치 중 Sigstore의 `bad protocol version` 오류가 나오면 `brew update && brew upgrade mise`로 mise를 갱신한 뒤 `./devsetup install`을 다시 실행하세요. Homebrew용 mise 2026.12.2에서 서명 검증 서버에 연결할 때 발생하던 오류가 수정됐습니다. [mise 수정 내역](https://github.com/jdx/mise/pull/16410)

홈 설정을 적용하려면 chezmoi 2.71.0 이상이 필요합니다. 기존 Mac에서 chezmoi의 `unknown flag` 오류가 나오면 `brew update && brew upgrade chezmoi`로 갱신한 뒤 다시 실행하세요. [chezmoi 2.71.0 변경 내역](https://github.com/twpayne/chezmoi/releases/tag/v2.71.0)

각 Brewfile은 이 Mac에서 쓸 패키지의 일부만 담습니다. 설치 시 셸에서 상속한 Bundle 자동 정리 설정은 제외합니다. [Homebrew 환경 파일](https://docs.brew.sh/Manpage#environment)에서 `HOMEBREW_BUNDLE_FORCE_INSTALL_CLEANUP`이나 `HOMEBREW_BUNDLE_INSTALL_CLEANUP`을 켜 두었다면 설치가 중단됩니다. 표시된 `brew.env`의 해당 설정을 확인하세요.

## 저장소 변경 검증

`make check`는 셸 문법, 패키지 목록 형식, 민감 정보 패턴과 회귀 테스트를 검사합니다. 민감 정보 검사에는 기본 CLI에 포함된 ripgrep(`rg`)이 필요합니다. 작업 트리에서 수정하거나 지웠어도 Git에 스테이징한 내용은 검사하며, 해당 경로에는 `[staged]`를 표시합니다. Git이 무시하는 로컬 파일도 `.env.local`이나 개인 키처럼 민감한 파일명이면 검사에 걸리므로 체크아웃 밖에 보관하세요.

로컬에서 도구가 없거나 오래되어 건너뛴 테스트는 출력에 표시됩니다. Apple Silicon Mac에서 기본 CLI와 Ghostty를 설치한 뒤 `DEVSETUP_REQUIRE_ALL_TESTS=1 make check`를 실행하면 건너뛴 테스트도 실패로 처리합니다. GitHub Actions는 이 검사에 이어 빈 임시 홈에서 `./devsetup install --cli-only`로 Node·pnpm·JDK를 설치하고 `./devsetup doctor --cli-only`를 다시 실행합니다. [CI 설정](.github/workflows/check.yml)

공개 전에는 과거 커밋의 작성자·커미터 이메일, 삭제한 파일, 닫힌 PR도 확인하세요. 계정·인증 정보, 이메일·Git 신원 설정, 내부 주소·프로젝트명, 다른 사람의 실명과 개인 경로는 기기에 보관하고 커밋 메시지와 PR 본문에도 쓰지 마세요. [공개 전 점검](docs/TODO.md#저장소-공개)

[남은 작업](docs/TODO.md) · [MIT 라이선스](LICENSE)
