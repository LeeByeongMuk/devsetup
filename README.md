# devsetup

Apple Silicon 맥에서 내가 쓰는 셸, 터미널, 개발 도구를 다시 구성하기 위한 저장소다. Homebrew 설치부터 시작해 기본 패키지는 Brewfile로, 홈에 적용할 설정은 chezmoi로, Node와 JDK 버전은 mise로 관리한다.

## 관리 범위

- Homebrew 자체 설치와 개발용 CLI 패키지
- zsh에서 Homebrew, 개인 실행 파일, Bun을 찾는 경로와 mise 활성화
- tmux와 Ghostty의 터미널 설정, Git의 공용 ignore 규칙
- Node·패키지 관리자·JDK의 전역 기본값(LTS)과 프로젝트별 버전 전환
- VS Code의 사용자 단축키

에이전트 규칙·스킬·훅은 별도 저장소인 `dotagents`에서 관리한다. 앱과 에디터 설정, 프로젝트별 도구를 어떻게 선별하고 검증할지는 [복원 계획](PLAN.md)에 정리했다.

## 새 Mac에서 시작하기

저장소를 받아 아래 순서로 실행한다. 단계마다 따로 실행하고, 설치하거나 적용하기 전에 무엇이 바뀌는지 먼저 본다.

```sh
git clone https://github.com/LeeByeongMuk/devsetup.git
cd devsetup
./devsetup bootstrap          # Homebrew가 없을 때만 공식 설치 스크립트를 실행한다
./devsetup packages check     # 기본 패키지 중 빠진 것을 본다
./devsetup packages install   # 빠진 것만 설치하고 이미 있는 패키지는 올리지 않는다
./devsetup status             # 홈 파일 중 달라질 것을 본다
./devsetup diff               # 바뀔 내용을 본다
./devsetup apply              # 바뀌는 기존 파일을 백업한 뒤 적용한다
```

- `git`을 처음 실행하면 macOS가 Command Line Tools 설치를 묻는다. 설치를 마친 뒤 다시 clone한다.
- 저장소가 비공개인 동안에는 [Homebrew를 먼저 설치](https://docs.brew.sh/Installation)하고 `brew install gh`, `gh auth login`을 마친 뒤 `gh repo clone LeeByeongMuk/devsetup`으로 받는다.
- `apply`는 이 저장소가 쓴 적 없는 기존 파일과 적용 뒤에 직접 고친 파일마다 어떻게 할지 묻는다. `skip`은 그 파일을 그대로 두고 `overwrite`는 바꾼다. 바꾸기 전의 파일은 백업에 남는다.

적용한 뒤에는 터미널을 새로 열어 나머지를 마친다.

```sh
mise install                  # 전역 기본값인 Node LTS, pnpm, JDK LTS를 받는다
./devsetup doctor             # 새 셸에서 brew, tmux, mise, chezmoi가 보이는지 확인한다
```

## 되돌리기

`apply`는 바꾸려는 기존 파일을 `~/.local/state/devsetup/backups/` 아래에 내용과 권한 그대로 보관한다.

```sh
./devsetup backups            # 백업 목록
./devsetup restore            # 가장 최근 백업의 파일을 되돌린다
./devsetup restore <백업 이름>
```

`apply`가 새로 만든 파일은 지우지 않고 목록으로 알려 준다.

## 기기에만 두는 설정

관리하는 파일을 직접 고치면 다음 `status`에서 차이로 나온다. 기기마다 다른 내용은 아래 파일에 둔다. 이 파일들은 저장소가 관리하지 않는다.

| 파일 | 넣는 것 |
|---|---|
| `~/.zprofile.local`, `~/.zshrc.local` | 설치기가 시작 파일에 덧붙인 줄, SDK 경로, 이 기기에서만 쓰는 함수. 관리하는 시작 파일이 마지막에 읽는다. |
| `~/.config/mise/config.local.toml` | 이 기기에서만 쓰는 전역 도구와 버전 |

모든 Mac에 적용할 변경은 `home/` 아래의 원본을 고친 뒤 다시 `diff`와 `apply`를 실행한다.

## Node와 JDK 버전

- 아무것도 선언하지 않은 디렉터리에서는 전역 기본값인 Node LTS, pnpm 최신 안정판, JDK LTS를 쓴다.
- 저장소에 `.nvmrc`, `.node-version`, `package.json`의 `packageManager`, `mise.toml`이 있으면 그 버전을 쓴다. 설치돼 있지 않은 버전은 그 디렉터리에서 `mise install`로 받는다.
- 선언이 없는데 기본값으로 빌드되지 않는 저장소에는 `mise.local.toml`을 둔다. 공용 ignore 규칙이 이 파일을 Git에서 제외한다.

```toml
# mise.local.toml
[tools]
java = "temurin-17"
```

## 앱과 에디터

매일 쓰는 앱은 선택해서 설치한다. `Brewfile.apps`에는 Ghostty, Herdr, 글꼴, Codex CLI, VS Code와 확장, JetBrains Toolbox, GitHub Desktop, Rectangle이 있다.

```sh
./devsetup packages check apps
./devsetup packages install apps
```

- 일부만 설치하려면 `Brewfile.apps`에 적힌 이름으로 `brew install`을 실행한다.
- Claude Code는 [네이티브 설치](https://code.claude.com/docs/en/setup)를 따른다. Codex와 Claude Code를 설치한 뒤 `dotagents`를 [managed 방식](https://github.com/LeeByeongMuk/dotagents/blob/main/docs/install.md#managed-설치)으로 설치한다.
- App Store나 DMG로 받는 앱, Docker Desktop·Android Studio 같은 프로젝트별 도구는 [복원 계획](PLAN.md)의 표를 따른다.

## 검사

```sh
make check
```

셸 문법, Brewfile 형식, 민감 정보, 회귀 테스트를 확인한다. chezmoi나 mise가 없는 기기에서는 해당 시나리오를 건너뛰고 건너뛴 항목을 출력한다. 푸시하기 전에 실행한다.

## 저장소에 넣지 않는 것

이 저장소는 공개를 전제로 쓴다. 아래 항목은 기기에 두고 추적 파일, 커밋 메시지, PR 본문에 쓰지 않는다.

- 토큰, 자격 증명 파일, SSH 키, 서비스 로그인 상태
- Git 신원·서명 설정과 이메일 주소
- macOS 계정명과 그 이름이 들어간 절대 경로. 경로는 `$HOME` 기준으로 쓴다.
- 회사 내부 주소, 프로젝트 이름, 다른 사람의 실명
- 기기별 경로와 로컬 override

`make check`가 이 가운데 기계적으로 찾을 수 있는 것을 검사한다. 공개 전환 절차는 [복원 계획](PLAN.md#민감-정보와-공개-전환)에 있다.
