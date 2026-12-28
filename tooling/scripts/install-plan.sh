# Sourced by devsetup. The chooser runs before bootstrap, even on a bare Mac.
# Use only Bash 3.2 and system tools. Package names come from literal Brewfile
# entries, never from the terminal or a shell expression.
pack_ids=()
pack_labels=()
pack_items=()
item_ids=()
item_labels=()
item_files=()
item_lines=()
defaults=' '
cli_defaults=' '

add_pack() {
  pack_ids+=("$1")
  pack_labels+=("$2")
  pack_items+=("")
}

add_item() {
  local pack="$1" id="$2" label="$3" file="${4:-}" line="${5:-}" i
  for i in "${!pack_ids[@]}"; do
    [[ "${pack_ids[i]}" == "$pack" ]] || continue
    pack_items[i]+=" $id"
    item_ids+=("$id")
    item_labels+=("$label")
    item_files+=("$file")
    item_lines+=("$line")
    case "$pack" in mobile|optional) return 0 ;; esac
    defaults+="$id "
    [[ "$file" == Brewfile.apps ]] || cli_defaults+="$id "
    return 0
  done
  fail "unknown pack: $pack"
}

load_catalog() {
  local group file line kind name extra id pack label
  add_pack core '기본 도구'
  add_pack git 'Git · GitHub'
  add_pack runtime '개발 런타임 · Expo'
  add_pack python 'Python'
  add_pack agents 'AI 명령줄 도구'
  add_pack apps '업무 앱 · Docker'
  add_pack editors '편집기 · 글꼴'
  add_pack extensions 'VS Code 확장'
  add_pack home '홈 설정'
  add_pack mobile '모바일 네이티브 빌드'
  add_pack optional '선택 앱 · 도구'

  add_item runtime node 'Node.js + npm'
  add_item runtime pnpm 'pnpm'
  add_item runtime java 'JDK'
  add_item home shell 'zsh 프로필과 개발 도구 경로'
  add_item home git-ignore 'Git 공통 제외 규칙'
  add_item home ghostty-config 'Ghostty 설정과 테마'
  add_item home vscode-settings 'VS Code 설정'
  add_item home vscode-keys 'VS Code 단축키'

  for group in base apps mobile optional; do
    file="$(brewfile_for "$group")"
    while IFS= read -r line || [[ -n "$line" ]]; do
      [[ "$line" != '#'* && "$line" == *[![:space:]]* ]] || continue
      IFS='"' read -r kind name extra <<< "$line"
      id="$name"
      label="$name"
      case "$kind" in
        'vscode ') id="${name%@*}" ;;
        'mas ') id="mas-${extra##* }"; label="$name (App Store)" ;;
        'brew '|'cask ') ;;
        *) fail "invalid package entry in ${file##*/}" ;;
      esac
      case "$group:$id" in
        base:git|base:git-lfs|base:gh) pack=git ;;
        base:bun|base:eas-cli) pack=runtime ;;
        base:pipx|base:uv) pack=python ;;
        base:kimi-code|base:claude-code|base:codex) pack=agents ;;
        base:*) pack=core ;;
        apps:jetbrains-toolbox|apps:webstorm|apps:visual-studio-code|apps:font-*) pack=editors ;;
        *) pack="$group" ;;
      esac
      if [[ "$kind" == 'vscode ' ]]; then pack=extensions; fi
      case "$id" in
        ruby) label='Ruby + Bundler' ;;
        cocoapods) label='CocoaPods (pod)' ;;
        fastlane) label='Fastlane' ;;
        android-studio) label='Android Studio' ;;
        eas-cli) label='EAS CLI' ;;
      esac
      [[ "$id" =~ ^[[:alnum:]][[:alnum:]@+_./-]*$ && " ${item_ids[*]} " != *" $id "* ]] ||
        fail "invalid or duplicate item in ${file##*/}"
      add_item "$pack" "$id" "$label" "${file##*/}" "$line"
    done < "$file"
  done
}

# Selections are sets of space-delimited catalog IDs with a space at both ends.
requested_item() { [[ "$requested" == *" $1 "* ]]; }
selected_item() { [[ "$selected" == *" $1 "* ]]; }

configure_items() {
  local action="$1" id
  shift
  for id do
    requested="${requested/ "$id" / }"
    if [[ "$action" == on ]]; then requested+="$id "; fi
  done
}

select_only() {
  local token i found
  local -a tokens
  [[ -n "$1" && "$1" != ,* && "$1" != *, && "$1" != *,,* && "$1" != *[[:space:]]* ]] ||
    fail 'use --only with comma-separated pack or item names'
  IFS=, read -r -a tokens <<< "$1"
  requested=' '
  for token in "${tokens[@]}"; do
    found=0
    for i in "${!pack_ids[@]}"; do
      if [[ "$token" == "@${pack_ids[i]}" ]]; then
        configure_items on ${pack_items[i]}
        found=1
        break
      fi
    done
    if [[ "$found" == 0 ]]; then
      [[ " ${item_ids[*]} " == *" $token "* ]] || fail "unknown pack or item: $token"
      configure_items on "$token"
    fi
  done
}

add_dependency() {
  selected_item "$1" && return 0
  [[ " ${item_ids[*]} " == *" $1 "* ]] || fail "missing catalog dependency: $1"
  selected+="$1 "
  dependencies+=" $1"
}

resolve_selection() {
  local i id
  selected="$requested"
  dependencies=''
  use_home=0
  use_shell=0
  use_lfs=0
  runtime_tools=''
  for i in "${!pack_ids[@]}"; do
    case "${pack_ids[i]}" in
      extensions|home)
        for id in ${pack_items[i]}; do
          requested_item "$id" || continue
          if [[ "${pack_ids[i]}" == home ]]; then use_home=1; else add_dependency visual-studio-code; fi
          break
        done ;;
    esac
  done
  if requested_item git-lfs; then use_lfs=1; add_dependency git; fi
  if requested_item shell; then use_shell=1; fi
  for id in node pnpm java; do
    if requested_item "$id"; then runtime_tools+=" $id"; fi
  done
  if [[ -n "$runtime_tools" ]]; then
    use_home=1
    add_dependency mise
    add_dependency jq
  fi
  if [[ "$use_home" == 1 ]]; then add_dependency chezmoi; fi
}

# Set the caller's mark and count for a pack or individual item.
selection_mark() {
  local id
  count=0
  for id do
    if requested_item "$id"; then count=$((count + 1)); fi
  done
  if [[ "$count" == 0 ]]; then mark=' '
  elif [[ "$count" == "$#" ]]; then mark=x
  else mark=-
  fi
}

item_label() {
  local j
  for j in "${!item_ids[@]}"; do
    if [[ "${item_ids[j]}" == "$1" ]]; then label="${item_labels[j]}"; return 0; fi
  done
  fail "unknown item: $1"
}

list_catalog() {
  local i id label state
  echo '환경팩과 세부 항목 · --only 뒤에 @팩이나 항목 이름을 쉼표로 연결하세요.'
  for i in "${!pack_ids[@]}"; do
    state='선택 설치'
    for id in ${pack_items[i]}; do
      if [[ "$defaults" == *" $id "* ]]; then state='기본 선택'; break; fi
    done
    printf '\n@%s  ·  %s  (%s)\n' "${pack_ids[i]}" "${pack_labels[i]}" "$state"
    for id in ${pack_items[i]}; do
      item_label "$id"
      printf '  %s' "$id"
      if [[ "$id" != "$label" ]]; then printf '  ·  %s' "$label"; fi
      printf '\n'
    done
  done
}

choose_items() {
  local page=main index i id input action mark count number invalid label seen
  local -a entries numbers
  while :; do
    if [[ "$page" == main ]]; then
      printf '\n환경팩 선택   [x] 전체   [-] 일부   [ ] 제외\n'
      entries=("${pack_ids[@]}")
      for i in "${!pack_ids[@]}"; do
        selection_mark ${pack_items[i]}
        printf '  %2d  [%s] %s  · %d개 선택  (@%s)\n' "$((i + 1))" "$mark" "${pack_labels[i]}" "$count" "${pack_ids[i]}"
      done
      echo '번호로 선택 전환 · d 번호로 상세 선택 (모바일은 d 10) · Enter로 설치 목록 확인'
    else
      printf '\n%s · 상세 선택\n' "${pack_labels[page]}"
      entries=(${pack_items[page]})
      for i in "${!entries[@]}"; do
        id="${entries[i]}"
        selection_mark "$id"
        item_label "$id"
        printf '  %2d  [%s] %s' "$((i + 1))" "$mark" "$label"
        if [[ "$label" != "$id" ]]; then printf '  (%s)' "$id"; fi
        printf '\n'
      done
      echo '번호로 선택 전환 · Enter로 환경팩 목록으로 돌아가기'
    fi
    printf '여러 번호는 공백 또는 쉼표로 구분 · a 전체 · n 해제 · r 기본값 · q 취소\n> '
    read -r input || fail '입력이 끝나 설치를 취소했습니다.'
    case "$input" in
      q|Q) echo '설치를 취소했습니다.'; exit 0 ;;
      '') if [[ "$page" == main ]]; then return 0; fi; page=main; continue ;;
      a|n|r)
        for i in "${!pack_ids[@]}"; do
          [[ "$page" == main || "$page" == "$i" ]] || continue
          for id in ${pack_items[i]}; do
            action=off
            if [[ "$input" == a || ( "$input" == r && "$defaults" == *" $id "* ) ]]; then action=on; fi
            configure_items "$action" "$id"
          done
        done
        continue ;;
    esac
    if [[ "$page" == main && "$input" =~ ^[dD][[:space:]]*([1-9][0-9]?)$ ]]; then
      index=$((BASH_REMATCH[1] - 1))
      if (( index < ${#entries[@]} )); then page="$index"; continue; fi
    fi
    invalid=0
    seen=' '
    read -r -a numbers <<< "${input//,/ }"
    if [[ "${#numbers[@]}" == 0 ]]; then echo '목록에 있는 번호를 입력하세요.'; continue; fi
    for number in "${numbers[@]}"; do
      if [[ ! "$number" =~ ^[1-9][0-9]?$ || "$seen" == *" $number "* ]] ||
          (( number > ${#entries[@]} )); then invalid=1; break; fi
      seen+="$number "
    done
    if [[ "$invalid" == 1 ]]; then echo '목록에 있는 번호를 중복 없이 입력하세요.'; continue; fi
    for number in "${numbers[@]}"; do
      index=$((number - 1))
      if [[ "$page" == main ]]; then
        selection_mark ${pack_items[index]}
        if [[ "$mark" == x ]]; then action=off; else action=on; fi
        configure_items "$action" ${pack_items[index]}
      else
        id="${entries[index]}"
        if requested_item "$id"; then action=off; else action=on; fi
        configure_items "$action" "$id"
      fi
    done
  done
}

show_selection() {
  local i id mark count list repeat='' label
  printf '\n설치할 항목 · Homebrew가 없으면 먼저 설치합니다.\n'
  for i in "${!pack_ids[@]}"; do
    selection_mark ${pack_items[i]}
    [[ "$mark" != ' ' ]] || continue
    list=''
    for id in ${pack_items[i]}; do
      requested_item "$id" || continue
      item_label "$id"
      list+="${list:+, }$label"
      if [[ "$mark" != x ]]; then repeat+=",$id"; fi
    done
    if [[ "$mark" == x ]]; then repeat+=",@${pack_ids[i]}"; fi
    printf '  %s  ·  %s\n' "${pack_labels[i]}" "$list"
  done
  if [[ -n "$dependencies" ]]; then echo "  함께 필요한 도구 ·$dependencies"; fi
  if [[ -n "$runtime_tools" ]]; then echo '  선택한 런타임의 mise 설정도 적용합니다.'; fi
  if [[ "$use_lfs" == 1 ]]; then echo '  공용 Git LFS 필터가 없으면 설정합니다.'; fi
  if [[ "$selected" == *' mas-'* ]]; then echo '  App Store 앱을 받으려면 Mac에서 로그인해야 합니다.'; fi
  if selected_item cocoapods; then echo '  iOS 빌드에 필요한 Xcode는 별도로 준비하세요.'; fi
  if selected_item android-studio; then echo '  Android SDK·NDK는 SDK Manager에서 별도로 준비하세요.'; fi
  printf '같은 항목 설치  ./devsetup install --only %s\n' "${repeat#,}"
  printf '같은 범위 진단  ./devsetup doctor --only %s\n' "${repeat#,}"
}

review_selection() {
  local answer
  while :; do
    if [[ "$interactive" == 1 ]]; then choose_items >&2; fi
    if [[ "$requested" == ' ' ]]; then
      echo '선택한 항목이 없습니다. 설치하지 않습니다.'
      exit 0
    fi
    resolve_selection
    show_selection
    if [[ "$dry_run" == 1 ]]; then echo '미리보기만 마쳤습니다. 변경한 항목이 없습니다.'; exit 0; fi
    if [[ "$interactive" != 1 ]]; then return 0; fi
    while :; do
      printf '이대로 설치할까요? (y 설치 · b 선택 수정 · Enter 취소) [y/b/N] ' >&2
      read -r answer || fail '입력이 끝나 설치를 취소했습니다.'
      case "$answer" in
        y|Y|yes|YES) return 0 ;;
        b|B) break ;;
        ''|n|N|no|q|Q) echo '설치를 취소했습니다.'; exit 0 ;;
        *) echo 'y, b 또는 n을 입력하세요.' >&2 ;;
      esac
    done
  done
}

# Use the ordinary Bundle, chezmoi and backup paths for a smaller source tree.
# No selection is persisted in the checkout or evaluated as shell code.
copy_home_source() {
  local path
  for path do
    mkdir -p "$(dirname "$plan_dir/home/$path")"
    cp "$REPO_ROOT/home/$path" "$plan_dir/home/$path"
  done
}

write_runtime_config() {
  local config=dot_config/mise/config.toml existing="$destination/.config/mise/config.toml"
  # Keep unselected pins in the managed [tools] layout, including versions
  # edited since the last install. Other edits use the normal conflict prompt.
  if [[ -L "$destination/.config" || -L "$destination/.config/mise" ||
        -L "$existing" || ! -f "$existing" ]]; then existing=/dev/null; fi
  mkdir -p "$plan_dir/home/dot_config/mise"
  awk -v keep=" $runtime_tools " '
    FILENAME == ARGV[1] {
      if (/^\[/) previous = ($0 == "[tools]")
      if (previous && /^(node|pnpm|java) = "[[:alnum:]_.:+@\/-]+"$/) pin[$1]=$0
      next
    }
    /^\[tools\]$/ { in_tools=1 }
    in_tools && /^[a-z]+ = / && !index(keep, " " $1 " ") {
      if ($1 in pin) print pin[$1]
      next
    }
    { print }
  ' "$existing" "$REPO_ROOT/home/$config" > "$plan_dir/home/$config"
}

prepare_selection() {
  local i vscode='private_Library/private_Application Support/private_Code/User'
  setup_paths
  plan_dir="$(mktemp -d "${TMPDIR:-/tmp}/devsetup-plan.XXXXXXXX")"
  [[ -n "$plan_dir" && -d "$plan_dir" ]] || fail 'could not prepare the selection'
  trap 'rm -rf -- "${plan_dir:?}"' EXIT
  for i in "${!item_ids[@]}"; do
    [[ -n "${item_files[i]}" ]] || continue
    selected_item "${item_ids[i]}" || continue
    printf '%s\n' "${item_lines[i]}" >> "$plan_dir/${item_files[i]}"
  done
  if [[ "$use_home" == 1 ]]; then
    home_source="$plan_dir"
    cp "$REPO_ROOT/.chezmoiroot" "$plan_dir/"
    copy_home_source .chezmoiignore
    if selected_item shell; then copy_home_source dot_zprofile dot_zshrc dot_config/devsetup/mobile.zsh; fi
    if selected_item git-ignore; then copy_home_source dot_config/private_git/private_ignore; fi
    if selected_item ghostty-config; then
      copy_home_source dot_config/ghostty/config.ghostty 'dot_config/ghostty/themes/Herdr Graphite' 'dot_config/ghostty/themes/Herdr Paper'
    fi
    if selected_item vscode-settings; then copy_home_source "$vscode/settings.json"; fi
    if selected_item vscode-keys; then copy_home_source "$vscode/keybindings.json"; fi
    if [[ -n "$runtime_tools" ]]; then write_runtime_config; fi
  fi
}
