# devsetup

Apple Silicon Mac에서 개발 도구와 앱을 설치하고 터미널과 편집기를 설정합니다. `./devsetup install`을 실행하면 환경팩을 통째로 고르거나 팩 안에서 필요한 항목만 선택할 수 있습니다.

[설치 항목](#설치-항목) · [빠른 시작](#빠른-시작) · [환경팩 선택](#환경팩-선택) · [기존 Mac에 설치](#기존-환경에-설치할-때) · [명령어](#명령어) · [백업과 복원](#홈-설정-되돌리기) · [설치 후 설정과 문제 해결](#설치-후-설정과-문제-해결)

## 설치 항목

환경팩 11개 가운데 1~9번이 처음부터 선택되어 있습니다. 번호는 선택 화면에서, `@`로 시작하는 이름은 [명령행](#명령행에서-선택)에서 씁니다.

### 기본 설치

| 번호 | 팩 | 설치 항목 |
| --- | --- | --- |
| 1 | `@core` | chezmoi, jq, ripgrep, mise |
| 2 | `@git` | Git, Git LFS, GitHub CLI |
| 3 | `@runtime` | Node.js LTS와 npm, pnpm 최신 버전, JDK LTS, Bun, EAS CLI |
| 4 | `@python` | pipx, uv |
| 5 | `@agents` | Kimi Code, Claude Code, Codex CLI |
| 6 | `@apps` | Slack, Chrome, ChatGPT, Claude Desktop, iTerm2, Docker Desktop |
| 7 | `@editors` | JetBrains Toolbox, WebStorm, VS Code, JetBrains Mono |
| 8 | `@extensions` | VS Code 확장 14개 |
| 9 | `@home` | zsh 프로필과 개발 도구 경로, Git 공통 제외 규칙, Ghostty 설정과 테마, VS Code 설정과 단축키 |

원본은 [Brewfile](Brewfile)(1~5번의 명령줄 도구), [Brewfile.apps](Brewfile.apps)(6~8번), [mise 설정](home/dot_config/mise/config.toml)(Node.js·pnpm·JDK 버전), [home/](home/)(9번)입니다. 목록을 바꾸려면 [패키지 목록 바꾸기](#패키지-목록-바꾸기)를 확인하세요.

<details>
<summary>VS Code 확장 14개 보기</summary>

- 코드 검사와 서식: ESLint, Prettier, Pretty TypeScript Errors, Code Spell Checker
- 웹 개발: Tailwind CSS IntelliSense, Auto Rename Tag, Image Preview
- 탐색과 주석: GitLens, Todo Tree, Better Comments
- 환경과 언어: DotENV, i18n Ally, 한국어 언어 팩, vscode-icons

Claude Code는 명령줄 도구로, Docker는 데스크톱 앱으로 설치합니다. 두 제품의 VS Code 확장은 제외합니다.

</details>

### 선택 설치

| 번호 | 팩 | 설치 항목 |
| --- | --- | --- |
| 10 | `@mobile` | Ruby와 Bundler, CocoaPods, Fastlane, Android Studio |
| 11 | `@optional` | Ghostty, Herdr TUI, GitHub Desktop, Rectangle, Amphetamine, 카카오톡 |

- **`@mobile`**: Expo 앱을 로컬에서 빌드할 때 씁니다. [Xcode와 Android SDK·NDK](docs/manual-setup.md#모바일-빌드-준비)는 따로 준비합니다.
- **`@optional`**: Amphetamine과 카카오톡을 받으려면 먼저 Mac App Store에 로그인하세요.
- **나중에 추가하기**: 팩 전체는 `./devsetup packages install mobile`이나 `./devsetup packages install optional`로, 한 항목은 `./devsetup install --only ghostty`처럼 이름을 지정해 설치합니다.

원본은 [Brewfile.mobile](Brewfile.mobile)과 [Brewfile.optional](Brewfile.optional)입니다. 아래 항목은 환경팩에 없으므로 따로 준비합니다.

- **Xcode와 egasu**: 각각 App Store와 정식 릴리스의 DMG에서 직접 설치합니다. [받는 곳](docs/manual-setup.md#앱과-계정)
- **macOS 설정**: 다크 모드, Dock, Finder, 한영 입력 소스는 `./devsetup macos apply`를 실행할 때만 바뀝니다. [바뀌는 값](docs/manual-setup.md#macos)

## 빠른 시작

Apple Silicon Mac과 macOS 15 이상이 필요합니다([Homebrew 지원 환경](https://docs.brew.sh/Installation#macos-requirements)). Mac이 Command Line Tools 설치를 요청하면 설치를 마친 뒤 복제를 다시 시도하세요.

```sh
git clone https://github.com/LeeByeongMuk/devsetup.git
cd devsetup
./devsetup install
```

1. 환경팩 목록이 열리면 필요한 팩을 고르고 Enter를 누릅니다. 기본 구성을 그대로 쓰려면 바로 Enter를 누르세요. [선택 방법](#환경팩-선택)
2. **확인 화면에서 `y`를 입력한 뒤에** Homebrew 준비와 설치가 시작됩니다.
3. 이미 있는 명령줄 도구나 내용이 다른 홈 파일을 만나면 어떻게 할지 묻습니다. [기존 앱·도구·파일 처리](#기존-환경에-설치할-때)
4. 설치가 끝나면 `doctor`가 선택한 범위를 진단합니다.

### 설치 후 확인

새 터미널을 열거나 `exec /bin/zsh -l`을 실행한 뒤 다시 진단해 `error` 줄이 없는지 확인하세요.

```sh
./devsetup doctor
```

선택 목록은 저장하지 않습니다. 구성을 직접 골랐다면 확인 화면에 표시된 `./devsetup doctor --only …` 명령을 사용하세요. `error`가 남으면 [설치 문제 해결](docs/manual-setup.md#설치-문제-해결)에서 메시지를 찾아보세요.

<details>
<summary>설치 순서와 중간에 실패했을 때</summary>

`install`은 선택한 단계만 아래 순서로 실행합니다.

1. Homebrew와 기본 도구를 설치합니다.
2. 홈 설정을 적용하고 [Git LFS 전역 필터](docs/manual-setup.md#git-lfs-설정)를 확인합니다.
3. [설치 스크립트](tooling/scripts/install-runtimes.zsh)가 `mise install`로 [기본 버전](home/dot_config/mise/config.toml)의 Node.js, pnpm, JDK를 설치합니다.
4. 앱, 글꼴, 확장과 모바일 도구, 선택 앱을 설치합니다.
5. `doctor`로 선택한 범위를 진단합니다. [확인하는 내용](#명령어)

기본 도구 설치에 실패하거나 홈 설정 적용을 멈추면 설치를 바로 끝냅니다. Git LFS, 런타임, 앱 설치는 실패해도 나머지 단계를 계속하고 마지막에 종료 코드 1을 반환합니다. `error`로 표시된 원인을 해결한 뒤 다시 실행하세요.

Homebrew가 의존성으로 Node.js를 설치할 수도 있습니다. 실제 선택된 버전은 `mise current`와 `node --version`으로 확인하세요. [프로젝트별 버전 선택](docs/manual-setup.md#프로젝트별-도구)

</details>

## 환경팩 선택

터미널에서 `./devsetup install`을 실행하면 선택 화면이 열립니다. 옵션을 붙이면 화면 없이 고르거나 설치 전에 미리 볼 수 있습니다.

### 선택 화면에서 고르기

| 입력 | 동작 |
| --- | --- |
| `10` 또는 `10,11` | 해당 팩의 선택 상태를 바꿉니다. 일부만 선택한 팩은 전체가 선택됩니다. |
| `d 10` | 모바일 팩을 엽니다. 번호로 항목을 선택하고 Enter로 돌아옵니다. |
| `a` · `n` · `r` | 현재 화면에서 전체 선택, 전체 해제, 기본값 복원을 합니다. |
| Enter | 환경팩 목록에서 누르면 설치할 항목과 함께 필요한 도구를 보여 줍니다. |
| `y` · `b` · Enter | 확인 화면에서 설치, 선택 수정, 취소를 합니다. 선택 중에는 `q`로 취소할 수 있습니다. |

- **기본 구성에 iOS 도구만 추가**: `d 10`을 입력한 뒤 `1,2,3`으로 Ruby·Bundler, CocoaPods, Fastlane을 고르세요. Enter를 두 번 누르면 Android Studio가 빠진 설치 목록을 확인할 수 있습니다.
- **기존 Mac에 일부 항목만 추가**: 처음에 `n`으로 전체 선택을 해제한 뒤 필요한 항목만 고르세요.
- **함께 선택되는 항목**: Git LFS에는 Git, VS Code 확장에는 VS Code, 홈 설정에는 chezmoi가 함께 필요합니다. Node.js·pnpm·JDK를 고르면 mise·jq·chezmoi와 해당 런타임의 mise 설정이 포함됩니다. 개발 도구 경로도 자동으로 맞추려면 홈 설정의 `shell`을 선택하세요.

### 명령행에서 선택

| `install` 옵션 | 동작 |
| --- | --- |
| `--list` | 팩별 기본 선택 상태와 세부 항목의 이름을 보여 줍니다. |
| `--dry-run` | 선택 화면에서 고른 구성을 설치하지 않고 보여 줍니다. 같은 항목을 설치하거나 진단할 명령도 표시합니다. 아래 옵션 뒤에 붙여도 됩니다. |
| `--only 항목` | 팩 이름이나 `--list`에 나온 항목 이름을 쉼표로 연결합니다. **선택 화면과 최종 확인을 건너뛰고 바로 설치합니다.** |
| `--defaults` | 선택 화면 없이 기본 구성을 바로 설치합니다. |
| `--cli-only` | 선택 화면 없이 앱·글꼴·확장을 뺀 기본 구성을 설치합니다. 홈 설정과 Node.js·pnpm·JDK는 그대로 적용합니다. |
| `--interactive` | 표준 입력이 터미널이 아니어도 선택 화면을 엽니다. |

`--list`와 `--dry-run`은 Homebrew가 없어도 실행됩니다. 아래 명령은 Git 팩과 Node.js, pnpm, 셸 설정만 미리 보고 설치한 뒤 같은 범위를 다시 진단합니다.

```sh
./devsetup install --only @git,node,pnpm,shell --dry-run
./devsetup install --only @git,node,pnpm,shell
./devsetup doctor --only @git,node,pnpm,shell
```

표준 입력이 터미널이 아니면 기본 구성을 사용하고 입력은 기존 파일 충돌 처리에 남겨 둡니다.

## 기존 환경에 설치할 때

쓰던 Mac에서도 실행할 수 있습니다. 선택하지 않은 앱과 도구는 삭제하지 않고 이미 설치된 패키지는 업그레이드하지 않습니다. 새 도구의 의존성은 갱신될 수 있습니다.

| 이미 있는 항목 | 처리 |
| --- | --- |
| 앱 | 그대로 둡니다. `/Applications`, `~/Applications`, Homebrew가 기록한 [사용자 지정 설치 폴더](docs/manual-setup.md#앱과-기존-도구)에서 찾으며 Toolbox로 설치한 WebStorm도 유지합니다. |
| [Bun의 실행 폴더](docs/manual-setup.md#셸과-설정-경로)(기본값 `~/.bun/bin`), `~/.local/bin`, `~/.kimi-code/bin`의 명령줄 도구 | 터미널에서는 Homebrew 패키지도 설치할지 묻습니다. Enter를 누르면 기존 도구만 유지합니다. 질문에 `stays first on PATH`가 있으면 `y`를 입력해도 기존 도구가 먼저 실행됩니다. 터미널이 아니면 묻지 않고 유지합니다. |
| 다른 방법으로 Homebrew의 `bin`에 넣은 명령 | Homebrew의 npm으로 전역 설치한 EAS CLI가 그 예입니다. Homebrew 패키지와 충돌하므로 묻지 않고 유지합니다. [Homebrew 패키지로 바꾸기](docs/manual-setup.md#앱과-기존-도구) |
| 그 밖의 위치에 있는 명령줄 도구 | Homebrew 버전이 추가로 설치될 수 있습니다. |
| chezmoi, Git, Git LFS, mise | devsetup이 직접 실행하므로 선택하면 Homebrew로 설치합니다. |
| 홈 파일 | 내용이 다르면 어떻게 할지 묻습니다. `diff`로 비교한 뒤 고르세요. `skip`은 기존 파일을 유지하고, `overwrite`는 원본을 [백업](#홈-설정-되돌리기)하고 교체합니다. `quit`을 선택해도 앞서 적용한 변경은 남습니다. |

- **로그인 정보, 채팅 기록, Chrome 프로필은 옮기지 않습니다.**
- 설치 전에 홈 설정 전체의 차이를 보려면 chezmoi가 설치된 상태에서 `./devsetup diff`를 실행하세요.
- 건너뛴 파일은 설치 직후 `kept`로 표시되고 다음 진단에서는 차이로 표시됩니다.

## 명령어

저장소 최상위에서 실행하세요. `./devsetup help`로 전체 명령어와 환경 변수를 볼 수 있습니다.

| 대상 | 먼저 확인 | 설치 또는 적용 |
| --- | --- | --- |
| 기본 도구 | `./devsetup packages check` | `./devsetup packages install` |
| 기본 앱 | `./devsetup packages check apps` | `./devsetup packages install apps` |
| 모바일 도구 | `./devsetup packages check mobile` | `./devsetup packages install mobile` |
| 선택 앱 | `./devsetup packages check optional` | `./devsetup packages install optional` |
| 홈 설정 | `./devsetup status`(목록), `./devsetup diff`(내용) | `./devsetup apply` |
| macOS 설정 | `./devsetup macos check` | `./devsetup macos apply` |

- `./devsetup packages install`은 기본 명령줄 도구(`base`)만 설치합니다. `packages install apps`는 기본 앱과 글꼴, 편집기, VS Code 확장을 설치합니다.
- `./devsetup apply`는 이전 환경팩 선택과 관계없이 홈 설정 전체를 대상으로 합니다. 패키지 설치와 macOS 설정 변경은 하지 않습니다.

`doctor`는 확인만 하고 설치하거나 설정을 바꾸지 않습니다. 셸 설정이 범위에 있으면 각 셸에서 명령의 경로와 실행 권한, 스크립트의 인터프리터를 확인합니다. 계정 클라이언트는 실행하지 않고 선택한 런타임만 버전 명령까지 실행합니다. 셸 설정을 제외했다면 mise에서 직접 찾은 실행 파일을 확인합니다.

| 명령 | 확인하는 범위 |
| --- | --- |
| `./devsetup doctor` | 기본 구성 |
| `./devsetup doctor --only @git,node` | 직접 고른 팩과 항목 |
| `./devsetup doctor --cli-only` | 앱·글꼴·확장을 뺀 기본 구성 |
| `./devsetup doctor --mobile` | Expo 로컬 빌드 준비 상태. 뒤에 `ios`나 `android`를 붙이면 한 플랫폼만 확인합니다. [플랫폼별 검사 항목](docs/manual-setup.md#준비-상태-확인) |
| `./devsetup doctor --web ../my-app` | 현재 셸의 Node.js·npm·pnpm과 프로젝트가 요구하는 버전. [결과 읽는 법](docs/manual-setup.md#웹-프로젝트-버전-확인) |

> [!IMPORTANT]
> `DEVSETUP_HOME`으로 다른 홈을 지정해도 패키지, 앱, 확장은 현재 Mac에 설치됩니다. `diff`와 `status`도 대상 홈의 `.zshenv`를 실행하므로 신뢰하는 홈의 절대 경로만 지정하세요.

## 홈 설정 되돌리기

`apply`와 `install`은 홈 파일을 교체하기 전에 원본을 백업합니다. **복원 범위는 덮어쓴 홈 파일의 내용·권한·심볼릭 링크입니다.** 새로 만든 파일, 설치한 도구와 앱, Git LFS 필터, macOS 설정은 그대로 남습니다.

먼저 백업 목록을 오래된 순서로 보고 최신 백업의 복원 범위를 확인하세요.

```sh
./devsetup backups
./devsetup restore --dry-run
```

특정 시점이 필요하면 `./devsetup restore <백업 이름> --dry-run`에서 꺾쇠 부분을 목록에 나온 이름으로 바꾸세요. 미리보기는 홈 파일과 백업을 바꾸지 않고 파일 내용이나 링크 대상을 표시하지 않습니다.

| 미리보기 | 실제 복원 시 동작 |
| --- | --- |
| `would save current entry and restore` | 현재 파일이나 링크를 별도로 보관한 뒤 백업으로 교체합니다. |
| `would restore missing` | 현재 없는 파일이나 링크를 복원합니다. |
| `would restore mode` | 디렉터리 권한을 복원합니다. |
| `already restored` · `left in place` | 백업과 이미 같거나 적용할 때 새로 만든 항목을 유지합니다. |

**실제로 되돌릴 때는 미리보기 마지막 줄에 나온 백업 이름이 들어간 명령을 실행하세요.** `./devsetup restore`만 실행하면 그 시점의 최신 백업을 바로 복원합니다.

- 미리보기 뒤에 파일을 수정했다면 다시 확인하세요.
- 다른 적용이나 복원이 진행 중이면 작업이 끝난 뒤 다시 시도하세요.
- 복원할 때 교체되는 파일은 `Pre-restore files`로 표시된 경로에 보관합니다.

<details>
<summary>백업이 보이지 않거나 작업이 중단된 경우</summary>

기본 위치는 `~/.local/state/devsetup/` 아래입니다. `XDG_STATE_HOME`을 지정했다면 당시 경로의 `devsetup/` 아래를 확인하세요. 목록에는 날짜와 시각으로 이름을 붙이고 원본 파일과 링크가 기록대로 남은 백업이 표시됩니다. 파일 권한도 기록과 비교합니다. 링크가 가리키는 대상은 없어도 됩니다. 복사나 이동으로 생성 시각이 바뀌었다면 백업 이름을 직접 지정하세요.

- **적용 또는 복원 중 파일이 변경됨**: 앞서 처리한 파일은 그대로 남습니다. `./devsetup diff`로 확인한 뒤 다시 적용하거나 같은 백업으로 복원하세요.
- **`Incomplete backup` 또는 `.pending.*`**: 자동 복원을 중단합니다. `backups`가 안내한 경로의 `files/`에서 원본을 확인하고 정상 백업 이름을 직접 지정하세요.
- **`manifest.tsv` 손상 또는 백업 권한 변경**: 복원 전 검사가 실패합니다. `files/`와 현재 홈을 비교해 파일과 원래 권한을 확인하세요.
- **이전 형식의 백업**: `~/.local/state/devsetup/backups/`에 `manifest.tsv`가 있는 백업은 이름을 지정해 복원하세요.
- **`before-apply.*`**: 건너뛴 파일도 들어 있습니다. `files/`와 현재 홈을 비교하고 필요한 것만 직접 복사하세요. `initially-absent.txt`는 당시 없던 파일 목록입니다.

</details>

## 설치 후 설정과 문제 해결

앱별 설정과 오류 메시지는 [설치 후 설정과 문제 해결](docs/manual-setup.md) 문서에 있습니다.

| 하려는 일 | 문서 |
| --- | --- |
| 설치가 멈추거나 `error` 메시지가 나왔을 때 | [설치 문제 해결](docs/manual-setup.md#설치-문제-해결) |
| 터미널과 IDE의 도구 버전이 다르거나 설정 경로를 바꿨을 때 | [셸과 설정 경로](docs/manual-setup.md#셸과-설정-경로) |
| 앱 설정을 맞추거나 직접 받아야 할 때 | [VS Code](docs/manual-setup.md#vs-code) · [Ghostty](docs/manual-setup.md#ghostty) · [Herdr 알림](docs/manual-setup.md#herdr-알림) · [macOS](docs/manual-setup.md#macos) · [Xcode·egasu·App Store 앱](docs/manual-setup.md#앱과-계정) |
| 프로젝트를 준비할 때 | [프로젝트별 도구 버전](docs/manual-setup.md#프로젝트별-도구) · [웹 프로젝트 버전 대조](docs/manual-setup.md#웹-프로젝트-버전-확인) · [Expo 로컬 빌드 준비](docs/manual-setup.md#모바일-빌드-준비) |
| 실제 Mac에서 직접 확인할 항목을 볼 때 | [실기기 확인 항목](docs/TODO.md) |

## 저장소 구조

```text
devsetup/
├── devsetup              터미널에서 실행하는 셸 스크립트
├── Brewfile              기본 명령줄 도구
├── Brewfile.apps         기본 앱·글꼴·확장
├── Brewfile.mobile       모바일 빌드 도구
├── Brewfile.optional     선택 앱
├── .chezmoiroot          홈 설정 원본을 home/으로 지정
├── home/
│   ├── .chezmoiignore    기존 VS Code 파일 등 적용 예외
│   ├── dot_zprofile      로그인 셸
│   ├── dot_zshrc         대화형 셸
│   ├── dot_config/       Ghostty, Git, mise, 모바일 도구 경로
│   └── private_Library/  VS Code 설정·단축키
├── docs/                 설치 후 설정, 문제 해결, 실기기 확인 항목
├── Makefile              저장소 검사 명령
├── tooling/
│   ├── scripts/          설치와 검사 도구
│   │   └── macos.swift   macOS 설정 확인과 적용
│   └── tests/            회귀 테스트
└── .github/workflows/    GitHub Actions 자동 검사
```

### 홈 설정

chezmoi는 [home/](home/) 아래의 파일을 사용자 홈(`~`)에 적용합니다. `dot_`는 점으로 바뀌고, 접근 권한을 지정하는 `private_`는 경로에서 빠집니다. 예를 들어 [dot_config/private_git/private_ignore](home/dot_config/private_git/private_ignore)는 `~/.config/git/ignore`가 됩니다.

- **개인 경로와 함수**는 저장소 대신 `~/.zprofile.local`이나 `~/.zshrc.local`에 둡니다. [셸 시작 파일의 역할](docs/manual-setup.md#셸과-설정-경로)
- **VS Code**는 설정과 단축키 파일을 [각각 없을 때만 생성](home/.chezmoiignore)합니다. [기존 설정에 반영하기](docs/manual-setup.md#vs-code)
- **Ghostty** 설정과 두 테마는 홈 설정에서 `ghostty-config`를 선택하면 앱 설치 여부와 관계없이 적용합니다. [글꼴·줄바꿈·이미지 붙여넣기](docs/manual-setup.md#ghostty)

### 패키지 목록 바꾸기

Brewfile에 패키지를 추가할 때는 아래 항목도 함께 맞추세요.

- **명령줄 도구**: 기본 목록의 패키지마다 `doctor`가 같은 이름의 명령을 찾습니다. 패키지명이 `neovim`이고 명령이 `nvim`인 경우처럼 이름이 다르면 [devsetup](devsetup)의 `cli_tools`에 대응을 추가하세요. 실행 명령이 없는 라이브러리는 기본 목록에 넣으면 진단에 실패합니다.
- **앱**: `Brewfile.apps`, `Brewfile.mobile`, `Brewfile.optional`에 앱 cask를 추가할 때는 `scan_apps`에 실제 `.app` 이름도 등록하세요. 검사 시점과 설치 직후에 앱 번들을 확인합니다. `font-*` 글꼴과 App Store 앱은 Bundle에서 확인합니다.
- **환경팩**: [선택 화면](tooling/scripts/install-plan.sh)의 `load_catalog`가 각 Brewfile을 읽습니다. 새 패키지를 추가하면 팩 분류와 `./devsetup install --defaults --dry-run`의 기본 구성을 확인하세요.

## 저장소 변경 검증

```sh
make check
```

[셸 문법·패키지 목록·민감 정보 검사](tooling/scripts/check.sh)와 [회귀 테스트](tooling/tests/)를 실행합니다. 필요한 도구가 없는 테스트는 건너뜁니다. [GitHub Actions](.github/workflows/check.yml)처럼 건너뛴 테스트도 실패로 처리하려면 기본 도구와 Ghostty, Node.js를 준비한 뒤 `DEVSETUP_REQUIRE_ALL_TESTS=1 make check`를 실행하세요.

[민감 정보 검사](tooling/scripts/scan-sensitive.sh)는 ripgrep(`rg`)을 사용합니다. 스테이징한 내용은 `[staged]`로 표시하며, Git이 무시하는 파일도 민감한 파일명이면 감지합니다. 인증 파일과 개인 키는 저장소 밖에 보관하세요. 이 검사는 과거 커밋과 PR 본문을 확인하지 않습니다.

[MIT 라이선스](LICENSE)
