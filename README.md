# devsetup

Apple Silicon Mac에서 zsh, tmux, Ghostty와 개발 도구를 복원한다. 기본 CLI는 [Brewfile](Brewfile), 홈 설정은 [chezmoi 원본](home/), Node·패키지 관리자·JDK는 [mise 설정](home/dot_config/mise/config.toml)으로 관리한다. 에이전트 규칙·스킬·훅은 `dotagents`가 맡는다.

## 새 Mac에서 시작하기

비공개 저장소에 처음 접근하는 Mac에서는 [Homebrew를 설치](https://docs.brew.sh/Installation)하고, 설치기가 출력하는 `brew shellenv` 안내를 현재 셸에 적용한 뒤 저장소를 받는다.

```sh
brew install gh
gh auth login
gh repo clone LeeByeongMuk/devsetup
```

Git의 HTTPS 인증이 이미 준비된 Mac에서는 `git clone https://github.com/LeeByeongMuk/devsetup.git`으로 받을 수 있다. Git은 macOS Command Line Tools에 포함된 것을 사용한다. 첫 실행에서 설치 창이 뜨면 설치 후 다시 실행한다.

저장소를 받은 위치에서 아래 명령을 하나씩 실행한다. `packages check`에서 누락이 표시되면 다음 줄의 `install`로 설치한다.

```sh
cd devsetup
./devsetup bootstrap          # Homebrew가 없을 때만 공식 설치 스크립트를 실행한다
./devsetup packages check     # 기본 패키지 중 빠진 것을 본다
./devsetup packages install   # 빠진 기본 패키지를 설치한다
./devsetup status             # 홈 파일 중 달라질 것을 본다
./devsetup diff               # 바뀔 내용을 본다
./devsetup apply              # 바뀌는 기존 파일을 백업한 뒤 적용한다
```

- 패키지 설치는 `brew bundle install --no-upgrade`를 쓴다. 설치에 필요한 의존성은 Homebrew가 업그레이드할 수 있다.
- `apply`는 이 저장소가 쓴 적 없는 기존 파일과 적용 뒤에 직접 고친 파일마다 어떻게 할지 묻는다. `skip`한 파일은 이후 복원 대상에서도 빠진다.
- 기존 상위 디렉터리의 권한은 보존한다. 관리할 파일 자리에 디렉터리가 있거나 상위 경로가 심볼릭 링크이면 `status`가 충돌 경로를 알려 주고 `apply`는 적용 전에 멈춘다.

적용한 뒤에는 같은 디렉터리에서 `exec /bin/zsh -l`로 로그인 셸을 다시 시작하고 다음을 실행한다.

```sh
mise install                  # 전역 기본값인 Node LTS, pnpm, JDK LTS를 받는다
./devsetup doctor             # 새 셸에서 brew, tmux, mise, chezmoi가 보이는지 확인한다
```

## 되돌리기

`apply`가 덮어쓴 파일과 심볼릭 링크는 대상 홈별로 백업한다. 기본 저장 위치는 `~/.local/state/devsetup/` 아래이며, `XDG_STATE_HOME`을 설정하면 그 아래의 `devsetup/`을 쓴다. `apply`가 출력하는 백업 경로와 이름으로 해당 실행을 찾을 수 있다.

```sh
./devsetup backups            # 현재 대상 홈의 백업 목록
./devsetup restore            # 현재 홈에서 가장 최근에 덮어쓴 파일들을 복원한다
```

특정 백업을 선택하려면 `./devsetup restore` 뒤에 백업 이름을 붙인다. `restore`는 백업에 담긴 파일의 내용과 권한, 심볼릭 링크의 대상을 되돌린다. `apply`가 새로 만든 파일은 그대로 둔다. 이전 버전이 이 홈의 기본 경로인 `~/.local/state/devsetup/backups/`에 보관한 백업은 `manifest.tsv`가 있으면 이름을 지정해 복원할 수 있다.

첫 번째 Mac의 `before-apply.*` 백업에는 적용 전 존재했던 파일이 모두 들어 있어, 적용을 건너뛴 파일도 포함된다. 이 형식은 파일별로 수동 복원한다. `./devsetup restore <백업 이름>`이 출력하는 `files/` 경로에서 원본을 찾는다. 당시 다른 `XDG_STATE_HOME`을 사용했다면 그 경로의 `devsetup/backups/` 아래에서 찾는다. 예를 들어 `.zshrc`를 복원할 때는 백업의 `files/.zshrc`와 현재 `~/.zshrc`를 비교하고 필요한 변경만 옮긴다. `initially-absent.txt`는 백업 당시 없었던 파일 목록이다.

전원 차단 등으로 백업 기록이 중단되면 `./devsetup backups`가 남아 있는 원본의 `.pending.*/files/` 경로를 표시한다. 여기에는 적용을 건너뛴 파일도 있을 수 있다. 현재 홈과 대조해 필요한 파일만 복구한 뒤 해당 `.pending.*` 디렉터리를 백업 목록 밖으로 옮긴다.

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

[Brewfile.apps](Brewfile.apps)에 있는 앱·글꼴·VS Code 확장을 한꺼번에 설치하려면 아래 명령을 실행한다.

```sh
./devsetup packages check apps
./devsetup packages install apps
```

- 개별 설치 명령은 항목 종류에 따라 다르다. 예를 들어 Herdr CLI는 `brew install herdr`, Ghostty는 `brew install --cask ghostty`, VS Code의 ESLint 확장은 VS Code 설치 후 `code --install-extension dbaeumer.vscode-eslint`로 설치한다.
- Claude Code는 [네이티브 설치](https://code.claude.com/docs/en/setup)를 따른다. Codex와 Claude Code를 설치한 뒤 `dotagents`를 [managed 방식](https://github.com/LeeByeongMuk/dotagents/blob/main/docs/install.md#managed-설치)으로 설치한다.
- App Store·DMG 앱의 배포처와 Android·iOS·컨테이너 프로젝트에서 추가할 도구는 [복원 계획](PLAN.md)에서 확인한다.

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
- 기기별 경로와 로컬 override, MCP 접속 설정과 신뢰 프로젝트 목록

`make check`가 이 가운데 기계적으로 찾을 수 있는 것을 검사한다. 공개 전환 절차는 [복원 계획](PLAN.md#민감-정보와-공개-전환)에 있다.
