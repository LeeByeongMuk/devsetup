# devsetup

Apple Silicon Mac에 개발 도구와 앱을 설치하고, 터미널과 편집기 설정을 맞춥니다.

[설치 항목](#설치-항목) · [빠른 시작](#빠른-시작) · [명령어](#명령어) · [저장소 구조](#저장소-구조) · [백업과 복원](#홈-설정-되돌리기) · [문제 해결](#문제-해결)

## 설치 항목

`./devsetup install`은 아래 항목을 설치한 뒤 `doctor`로 확인합니다. 목록은 왼쪽 파일에서 바꾸세요. Brewfile을 편집할 때는 [패키지와 실행 이름](docs/manual-setup.md#brewfile-수정)을 함께 확인하세요.

| 원본 | 기본 설치 항목 |
| --- | --- |
| [Brewfile](Brewfile) | **명령줄 도구** · Git, Git LFS, GitHub CLI, Bun, EAS CLI, pipx, uv, Claude Code, Codex CLI, Kimi Code, chezmoi, jq, ripgrep, mise |
| [Brewfile.apps](Brewfile.apps) | **앱과 글꼴** · Slack, Chrome, ChatGPT, Claude Desktop, iTerm2, Docker Desktop, WebStorm, JetBrains Toolbox, VS Code, 확장 14개, JetBrains Mono |
| [mise 설정](home/dot_config/mise/config.toml) | **런타임** · Node.js LTS, pnpm 최신 버전, JDK LTS |
| [home/](home/) | **홈 설정** · zsh, Git, mise, Ghostty, VS Code 설정과 단축키 |

<details>
<summary>VS Code 확장 14개 보기</summary>

- 코드 검사와 서식 — ESLint, Prettier, Pretty TypeScript Errors, Code Spell Checker
- 웹 개발 — Tailwind CSS IntelliSense, Auto Rename Tag, Image Preview
- 탐색과 주석 — GitLens, Todo Tree, Better Comments
- 환경과 언어 — DotENV, i18n Ally, 한국어 언어 팩, vscode-icons

Claude Code는 명령줄 도구로, Docker는 데스크톱 앱으로 설치합니다. 두 제품의 VS Code 확장은 제외합니다.

</details>

### 선택 설치

- [Brewfile.optional](Brewfile.optional) — Ghostty, Herdr TUI, GitHub Desktop, Rectangle, Amphetamine, 카카오톡. Mac App Store에 로그인한 뒤 `./devsetup packages install optional`을 실행하세요. Ghostty만 필요하면 `brew install --cask ghostty`를 사용하세요.
- [Xcode와 egasu](docs/manual-setup.md#앱과-계정) — 각각 App Store와 정식 릴리스의 DMG에서 직접 설치합니다.
- [macOS 설정](docs/manual-setup.md#macos) — 다크 모드, Dock, Finder, 한영 입력 소스는 `./devsetup macos apply`를 실행할 때만 바뀝니다.

기존 앱은 `/Applications`, `~/Applications`, Homebrew가 기록한 [사용자 지정 설치 폴더](docs/manual-setup.md#설치-문제-해결)에서 찾습니다. Toolbox로 설치한 WebStorm도 유지합니다. **로그인 정보, 채팅 기록, Chrome 프로필은 옮기지 않습니다.**

아래 위치에서 찾은 명령줄 도구는 유지합니다. 다른 위치의 도구는 Homebrew 버전이 추가로 설치될 수 있습니다. devsetup이 직접 실행하는 chezmoi, Git, Git LFS, mise는 항상 Homebrew로 설치합니다.

- [Bun의 실행 폴더](docs/manual-setup.md#셸과-설정-경로) (기본값 `~/.bun/bin`), `~/.local/bin`, `~/.kimi-code/bin`에 있는 도구 — 터미널에서 설치할 때 Homebrew 패키지도 설치할지 묻습니다. Enter를 누르면 기존 도구만 유지합니다. 질문에 `stays first on PATH`가 있으면 `y`를 입력해도 기존 도구가 먼저 실행됩니다.
- 다른 방법으로 Homebrew의 `bin`에 넣은 명령 — 예를 들어 Homebrew의 npm으로 전역 설치한 EAS CLI입니다. Homebrew 패키지와 충돌하므로 묻지 않고 유지합니다. [Homebrew 패키지로 바꾸기](docs/manual-setup.md#설치-문제-해결)

## 빠른 시작

[Homebrew 지원 환경](https://docs.brew.sh/Installation#macos-requirements)에 맞춰 Apple Silicon Mac과 macOS 15 이상을 준비하세요. 비공개 저장소는 GitHub HTTPS 인증이 필요합니다. Mac에서 Command Line Tools 설치를 요청하면 설치 후 복제를 다시 시도하세요.

```sh
git clone https://github.com/LeeByeongMuk/devsetup.git
cd devsetup
```

### 1. 기본 도구 설치 후 홈 설정 비교하기

**설치 전에 목록만 확인하려면** [설치 항목](#설치-항목)을 보세요. 이미 Homebrew가 있다면 [`packages check`](#명령어)로 Mac에 빠진 항목을 확인할 수 있습니다.

아래 명령은 `./devsetup bootstrap`으로 Homebrew를 준비하고 기본 도구를 설치합니다. 마지막 `diff`에서 홈 설정을 적용하기 전에 변경 내용을 확인하세요.

```sh
./devsetup bootstrap
./devsetup packages install
./devsetup diff
```

> [!IMPORTANT]
> `DEVSETUP_HOME`을 바꿔도 패키지, 앱, 확장은 현재 Mac에 설치됩니다. `diff`와 `status`도 대상 홈의 `.zshenv`를 실행하므로 신뢰하는 홈의 절대 경로만 지정하세요.

### 2. 설치하고 확인하기

```sh
./devsetup install
```

기존 파일과 충돌하면 `diff`로 비교하세요. `skip`은 기존 파일을 유지하고, `overwrite`는 원본을 백업하고 교체합니다. `quit`을 선택해도 앞서 적용한 변경은 남습니다.

설치가 끝나면 새 터미널을 열거나 `exec /bin/zsh -l`을 실행하세요. 저장소 폴더에서 `./devsetup doctor`로 다시 확인할 수 있습니다. 건너뛴 파일은 설치 직후 `kept`로 표시되고 다음 진단에서는 차이로 표시됩니다.

<details>
<summary>Node.js는 언제 설치되나요? 설치 순서와 버전 확인</summary>

[devsetup](devsetup)의 `cmd_install()`이 아래 순서로 실행됩니다.

1. Homebrew와 기본 도구를 설치합니다.
2. 홈 설정을 적용한 뒤 대상 홈의 로그인 셸에서 전역·시스템 [Git LFS 필터](https://github.com/git-lfs/git-lfs/blob/main/docs/man/git-lfs-install.adoc)가 없으면 전역 필터를 설정하고 다시 확인합니다. [조건부 설정](docs/manual-setup.md#셸과-설정-경로)에서만 필터를 찾으면 기존 규칙을 보존하고 확인을 요청합니다. 저장소별 필터와 훅, Git 신원 설정은 유지합니다.
3. [설치 스크립트](tooling/scripts/install-runtimes.zsh)가 `mise install`로 [기본 버전](home/dot_config/mise/config.toml)의 Node.js, pnpm, JDK를 설치합니다.
4. 필수 앱, 글꼴, 확장을 설치합니다.
5. `doctor`가 각 셸에서 필수 명령의 경로와 실행 권한, 스크립트의 인터프리터를 확인합니다. 계정 클라이언트는 실행하지 않습니다. `node`, `pnpm`, `java`, `javac`는 버전 명령까지 실행합니다.

기본 도구 설치에 실패하거나 홈 설정 적용을 멈추면 설치를 바로 끝냅니다. Git LFS, 런타임, 앱 설치는 실패해도 나머지 단계를 계속하고 마지막에 종료 코드 1을 반환합니다. `error`로 표시된 원인을 해결한 뒤 다시 실행하세요.

Homebrew가 의존성으로 Node.js를 설치할 수도 있습니다. 실제 선택된 버전은 `mise current`와 `node --version`으로 확인하세요. [프로젝트별 버전 선택](docs/manual-setup.md#프로젝트별-도구)

</details>

## 명령어

저장소 최상위에서 실행하세요. `./devsetup help`로 전체 명령어와 주요 환경 변수를 볼 수 있습니다.

| 작업 | 먼저 확인 | 설치 또는 적용 |
| --- | --- | --- |
| 기본 명령줄 도구 | `./devsetup packages check` | `./devsetup packages install` |
| 필수 앱·글꼴·확장 | `./devsetup packages check apps` | `./devsetup packages install apps` |
| 선택 앱 | `./devsetup packages check optional` | `./devsetup packages install optional` |
| 홈 설정 | `./devsetup status`로 목록, `./devsetup diff`로 내용 확인 | `./devsetup apply` |
| macOS 설정 | `./devsetup macos check` | `./devsetup macos apply` |

- `./devsetup packages install`은 기본 도구(`base`)만 설치합니다. 표의 세 패키지 그룹은 기존 패키지 업그레이드를 건너뛰지만 새 도구의 의존성은 갱신될 수 있습니다.
- **설정만 갱신할 때**는 `./devsetup diff`로 비교한 뒤 `./devsetup apply`를 실행하세요. 패키지 설치와 macOS 설정 변경은 생략합니다.
- `./devsetup install --cli-only`는 필수 앱·글꼴·확장을 생략합니다. 홈 설정과 Node.js·pnpm·JDK는 그대로 적용합니다. 같은 범위로 진단하려면 `./devsetup doctor --cli-only`를 실행하세요.

## 저장소 구조

```text
devsetup/
├── README.md             설치와 사용 방법
├── devsetup              터미널에서 실행하는 셸 스크립트
├── Brewfile              기본 명령줄 도구
├── Brewfile.apps         필수 앱·글꼴·확장
├── Brewfile.optional     선택 앱
├── .chezmoiroot          홈 설정 원본을 home/으로 지정
├── home/
│   ├── .chezmoiignore    기존 VS Code 파일 등 적용 예외
│   ├── dot_zprofile      로그인 셸
│   ├── dot_zshrc         대화형 셸
│   ├── dot_config/       Ghostty, Git, mise
│   └── private_Library/  VS Code 설정·단축키
├── docs/                 수동 설정과 공개 전 점검표
├── Makefile              저장소 검사 명령
├── tooling/
│   ├── scripts/          설치와 검사 도구
│   │   └── macos.swift   macOS 설정 확인과 적용
│   └── tests/            회귀 테스트
├── .github/workflows/    GitHub Actions 자동 검사
├── .gitignore            저장소에 넣지 않을 로컬 파일
└── LICENSE               MIT 라이선스
```

### 홈 설정

chezmoi는 [home/](home/) 아래의 파일을 사용자 홈(`~`)에 적용합니다. `dot_`는 점으로 바뀌고, 접근 권한을 지정하는 `private_`는 경로에서 빠집니다. 예를 들어 [dot_config/private_git/private_ignore](home/dot_config/private_git/private_ignore)는 `~/.config/git/ignore`가 됩니다.

- **개인 경로와 함수**는 `~/.zprofile.local`이나 `~/.zshrc.local`에 둡니다. [셸과 설정 경로](docs/manual-setup.md#셸과-설정-경로)
- **VS Code**는 설정과 단축키 파일을 [각각 없을 때만 생성](home/.chezmoiignore)합니다. [기존 설정에 반영하기](docs/manual-setup.md#vs-code)
- **Ghostty** 설정과 두 테마는 앱 설치 여부와 관계없이 적용합니다. [글꼴·줄바꿈·이미지 붙여넣기](docs/manual-setup.md#ghostty)

## 홈 설정 되돌리기

`./devsetup backups`로 현재 홈의 백업을 오래된 순서로 확인하세요. `./devsetup restore`는 최신 백업을 복원합니다. 특정 시점을 선택할 때는 `./devsetup restore <백업 이름>`에서 꺾쇠 부분을 목록에 나온 이름으로 바꾸세요.

**복원 범위는 덮어쓴 홈 파일의 내용·권한·심볼릭 링크입니다.** 새로 만든 파일, 설치한 도구와 앱, Git LFS 필터, macOS 설정은 그대로 남습니다. 복원할 때 교체되는 파일은 `Pre-restore files`로 표시된 경로에 보관합니다.

<details>
<summary>백업이 보이지 않거나 작업이 중단된 경우</summary>

기본 위치는 `~/.local/state/devsetup/` 아래입니다. `XDG_STATE_HOME`을 지정했다면 당시 경로의 `devsetup/` 아래를 확인하세요. 목록에는 날짜와 시각으로 이름을 붙이고 원본 파일과 링크가 기록대로 남은 백업이 표시됩니다. 파일 권한도 기록과 비교합니다. 링크가 가리키는 대상은 없어도 됩니다. 복사나 이동으로 생성 시각이 바뀌었다면 백업 이름을 직접 지정하세요.

- **적용 또는 복원 중 파일이 변경됨** — 앞서 처리한 파일은 그대로 남습니다. `./devsetup diff`로 확인한 뒤 다시 적용하거나 같은 백업으로 복원하세요.
- **`Incomplete backup` 또는 `.pending.*`** — 자동 복원을 중단합니다. `backups`가 안내한 경로의 `files/`에서 원본을 확인하고 정상 백업 이름을 직접 지정하세요.
- **`manifest.tsv` 손상 또는 백업 권한 변경** — 복원 전 검사가 실패합니다. `files/`와 현재 홈을 비교해 파일과 원래 권한을 확인하세요.
- **이전 형식의 백업** — `~/.local/state/devsetup/backups/`에 `manifest.tsv`가 있는 백업은 이름을 지정해 복원하세요.
- **`before-apply.*`** — 건너뛴 파일도 들어 있습니다. `files/`와 현재 홈을 비교하고 필요한 것만 직접 복사하세요. `initially-absent.txt`는 당시 없던 파일 목록입니다.

</details>

## 문제 해결

- [설치가 멈추거나 도구 버전이 다를 때](docs/manual-setup.md#설치-문제-해결)
- [VS Code 단축키와 확장](docs/manual-setup.md#vs-code) · [Ghostty](docs/manual-setup.md#ghostty) · [Herdr 알림](docs/manual-setup.md#herdr-알림)
- [프로젝트별 도구](docs/manual-setup.md#프로젝트별-도구) · [macOS 설정](docs/manual-setup.md#macos)

## 저장소 변경 검증

`make help`로 검사 목록을 확인하세요. `make check` 또는 `make test`는 [셸 문법·패키지 목록·민감 정보 검사](tooling/scripts/check.sh)와 [회귀 테스트](tooling/tests/)를 실행합니다. [GitHub Actions](.github/workflows/check.yml)처럼 건너뛴 테스트도 실패로 처리하려면 기본 도구와 Ghostty를 설치한 뒤 `DEVSETUP_REQUIRE_ALL_TESTS=1 make check`를 실행하세요.

[민감 정보 검사](tooling/scripts/scan-sensitive.sh)는 ripgrep(`rg`)을 사용합니다. 스테이징한 내용은 `[staged]`로 표시하며, Git이 무시하는 파일도 민감한 파일명이면 감지합니다. 인증 파일과 개인 키는 저장소 밖에 보관하세요. 과거 커밋과 PR은 [공개 전 점검표](docs/TODO.md)에서 별도로 확인하세요.

[MIT 라이선스](LICENSE)
