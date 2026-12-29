#!/bin/bash

# setup-alias.sh
# 자주 사용하는 alias들을 셸 RC 파일에 선택적으로 추가하는 스크립트
# 마커 블록으로 관리하여 설치/업데이트/제거를 안전하게 처리

# 색상 정의
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
DIM='\033[2m'
NC='\033[0m'

# 마커
MARKER_BEGIN="# >>> https://handy.jeongph.dev/setup-alias >>>"
MARKER_END="# <<< https://handy.jeongph.dev/setup-alias <<<"

# 레거시 마커 (구 URL로 설치된 블록을 재설치/제거 시 함께 청소하여 자동 마이그레이션)
# 세대별로 URL/파일명이 바뀌었으므로 과거 마커를 모두 나열한다 (BEGIN/END 인덱스 대응)
LEGACY_MARKER_BEGIN=(
    "# >>> https://jeongph.dev/handy/setup-alias >>>"
    "# >>> https://jeongph.dev/handy/setup-aliases.sh >>>"
)
LEGACY_MARKER_END=(
    "# <<< https://jeongph.dev/handy/setup-alias <<<"
    "# <<< https://jeongph.dev/handy/setup-aliases.sh <<<"
)

# 항상 포함되는 alias (이름|값)
ALWAYS_ALIASES=(
    "alias-fetch|source <(curl -fsSL https://handy.jeongph.dev/setup-alias)"
    'alias-list|sed -n "/^# >>>/,/^# <<</{ /^alias /p; }" "$HOME/.$(basename $SHELL)rc" 2>/dev/null'
)

# ss는 Linux에만 있다
if [ "$(uname -s)" = "Darwin" ]; then
    PORTS_COMMAND="lsof -nP -i"
else
    PORTS_COMMAND="ss -tulanp"
fi

# 카테고리|이름|값
ALIAS_ENTRIES=(
    "Claude Code|c|claude"
    "Claude Code|ca|claude --allow-dangerously-skip-permissions"
    "Claude Code|cx|claude --dangerously-skip-permissions --model opus --effort max"
    "Claude Code|cy|claude --dangerously-skip-permissions"
    "Claude Code|cs|claude --model sonnet --effort xhigh --allow-dangerously-skip-permissions"
    "Claude Code|co|claude --model opus --effort xhigh --allow-dangerously-skip-permissions"
    "Claude Code|cf|claude --model fable --effort high --allow-dangerously-skip-permissions"
    "Tmux|t|tmux"
    "Tmux|tn|tmux new -s"
    "Tmux|tls|tmux ls"
    "Tmux|ta|tmux a"
    "Tmux|tat|tmux a -t"
    "Tmux|tkt|tmux kill-session -t"
    "Tmux|tk|tmux kill-session"
    "Kubernetes|k|kubectl"
    "Kubernetes|ktl|kubectl"
    "Docker|d|docker"
    "Docker|dc|docker compose"
    "Docker|dps|docker ps"
    "System|h|history"
    "System|ports|$PORTS_COMMAND"
    "System|myip|curl -s ifconfig.me"
    "Directory|ll|ls -lF"
    "Directory|la|ls -alF"
    "Directory|..|cd .."
    "Directory|...|cd ../.."
)

# ── RC 파일 ──

detect_rc_file() {
    local shell_name
    shell_name=$(basename "$SHELL")
    case "$shell_name" in
        zsh)  echo "$HOME/.zshrc" ;;
        bash) echo "$HOME/.bashrc" ;;
        *)    echo "" ;;
    esac
}

select_rc_file() {
    echo "RC 파일을 선택하세요:" > /dev/tty
    echo "1) ~/.zshrc" > /dev/tty
    echo "2) ~/.bashrc" > /dev/tty
    echo "3) ~/.bash_profile" > /dev/tty
    echo "4) 직접 입력" > /dev/tty
    printf "선택 (1-4): " > /dev/tty
    read choice < /dev/tty
    case "$choice" in
        1) echo "$HOME/.zshrc" ;;
        2) echo "$HOME/.bashrc" ;;
        3) echo "$HOME/.bash_profile" ;;
        4)
            printf "RC 파일 경로 입력: " > /dev/tty
            read custom_path < /dev/tty
            echo "${custom_path/#\~/$HOME}"
            ;;
        *)
            echo -e "${RED}잘못된 선택입니다.${NC}" > /dev/tty
            return 1
            ;;
    esac
}

# ── 마커 블록 관리 ──

block_exists() {
    local rc_file="$1"
    grep -Fq "$MARKER_BEGIN" "$rc_file" 2>/dev/null && return 0
    # 레거시 마커도 "블록 있음"으로 인식 (--remove 시 마이그레이션 정리)
    local b
    for b in "${LEGACY_MARKER_BEGIN[@]}"; do
        grep -Fq "$b" "$rc_file" 2>/dev/null && return 0
    done
    return 1
}

# 단일 마커쌍의 짝이 맞는지 확인
marker_pair_ok() {
    awk -v b="$2" -v e="$3" '
        index($0, b) { if (open) bad = 1; open = 1 }
        index($0, e) { if (!open) bad = 1; open = 0 }
        END { exit (bad || open) }' "$1"
}

# 마커의 짝이 맞지 않으면 블록의 범위를 알 수 없어, 지울 때 블록 밖의 내용까지 사라진다
check_markers() {
    local rc_file="$1" i ok=true
    marker_pair_ok "$rc_file" "$MARKER_BEGIN" "$MARKER_END" || ok=false
    for ((i=0; i<${#LEGACY_MARKER_BEGIN[@]}; i++)); do
        marker_pair_ok "$rc_file" "${LEGACY_MARKER_BEGIN[$i]}" "${LEGACY_MARKER_END[$i]}" || ok=false
    done
    [ "$ok" = true ] && return 0
    echo -e "${RED}${rc_file}의 alias 블록에 시작(>>>)이나 끝(<<<) 마커가 빠져 있어 아무것도 바꾸지 않았습니다.${NC}" >&2
    echo "마커를 되살리거나 블록을 직접 지운 뒤 다시 실행하세요." >&2
    return 1
}

print_marker_block() {
    local rc_file="$1" begin="$2" end="$3"
    local start_line end_line
    start_line=$(grep -Fn "$begin" "$rc_file" 2>/dev/null | head -1 | cut -d: -f1)
    [ -z "$start_line" ] && return 0
    end_line=$(grep -Fn "$end" "$rc_file" 2>/dev/null | head -1 | cut -d: -f1)
    [ -z "$end_line" ] && return 0
    sed -n "${start_line},${end_line}p" "$rc_file"
}

get_block_content() {
    local rc_file="$1" i
    print_marker_block "$rc_file" "$MARKER_BEGIN" "$MARKER_END"
    for ((i=0; i<${#LEGACY_MARKER_BEGIN[@]}; i++)); do
        print_marker_block "$rc_file" "${LEGACY_MARKER_BEGIN[$i]}" "${LEGACY_MARKER_END[$i]}"
    done
}

# 단일 마커쌍 블록 제거 (마커 앞 빈 줄 포함)
remove_marker_block() {
    local rc_file="$1" begin="$2" end="$3"
    local start_line end_line
    start_line=$(grep -Fn "$begin" "$rc_file" 2>/dev/null | head -1 | cut -d: -f1)
    [ -z "$start_line" ] && return 0
    end_line=$(grep -Fn "$end" "$rc_file" 2>/dev/null | head -1 | cut -d: -f1)
    [ -z "$end_line" ] && return 0
    # 마커 앞 빈 줄도 함께 제거
    if [ "$start_line" -gt 1 ]; then
        local prev_line
        prev_line=$(sed -n "$((start_line - 1))p" "$rc_file")
        [ -z "$prev_line" ] && start_line=$((start_line - 1))
    fi
    # mv로 바꾸면 심볼릭 링크와 파일 권한이 사라지므로 내용만 다시 쓴다
    local tmp
    tmp=$(mktemp) || return 1
    sed "${start_line},${end_line}d" "$rc_file" >| "$tmp" && cat "$tmp" >| "$rc_file" || return 1
    rm -f "$tmp"
}

remove_block() {
    local rc_file="$1"
    # 신 마커 블록 제거
    remove_marker_block "$rc_file" "$MARKER_BEGIN" "$MARKER_END" || return 1
    # 레거시 마커 블록도 제거 (구 URL → 신 URL 자동 마이그레이션)
    # 인덱스 순회는 C-style로 한다. zsh는 bash의 ${!arr[@]}를 지원하지 않아 bad substitution이 난다
    local i
    for ((i=0; i<${#LEGACY_MARKER_BEGIN[@]}; i++)); do
        remove_marker_block "$rc_file" "${LEGACY_MARKER_BEGIN[$i]}" "${LEGACY_MARKER_END[$i]}" || return 1
    done
}

write_failed() {
    echo -e "${RED}$1 파일에 쓰지 못했습니다. 권한을 확인하세요.${NC}" >&2
}

# 블록 캐시에서 특정 alias 값 추출
block_alias_value() {
    local alias_name="$1"
    [ -z "$block_cache" ] && return
    local line
    line=$(echo "$block_cache" | grep -F "alias ${alias_name}=" | head -1)
    [ -z "$line" ] && return
    local value="${line#alias ${alias_name}=}"
    if [[ "$value" == \'*\' ]]; then
        value="${value#\'}"
        value="${value%\'}"
    elif [[ "$value" == \"*\" ]]; then
        value="${value#\"}"
        value="${value%\"}"
    fi
    echo "$value"
}

# ── 키 입력 (bash/zsh 호환) ──

read_key() {
    local key
    if [ -n "$ZSH_VERSION" ]; then
        read -rsk1 key < /dev/tty
    else
        IFS= read -rsn1 key < /dev/tty
    fi
    if [[ "$key" == $'\x1b' ]]; then
        if [ -n "$ZSH_VERSION" ]; then
            read -rsk2 -t 0.1 key < /dev/tty 2>/dev/null || key=""
        else
            # bash 3.2(macOS 기본)는 1초보다 짧은 대기 시간을 받지 않는다
            local wait=0.1
            [ "${BASH_VERSINFO[0]}" -lt 4 ] && wait=1
            read -rsn2 -t "$wait" key < /dev/tty 2>/dev/null || key=""
        fi
        case "$key" in
            '[A') echo "UP" ;;
            '[B') echo "DOWN" ;;
            '')   echo "QUIT" ;;
            *)    echo "OTHER" ;;
        esac
    elif [[ "$key" == " " ]]; then
        echo "SPACE"
    elif [[ "$key" == "" || "$key" == $'\n' ]]; then
        echo "ENTER"
    elif [[ "$key" == "a" || "$key" == "A" ]]; then
        echo "ALL"
    elif [[ "$key" == "n" || "$key" == "N" ]]; then
        echo "NONE"
    elif [[ "$key" == "q" || "$key" == "Q" ]]; then
        echo "QUIT"
    else
        echo "OTHER"
    fi
}

# ── 메뉴 UI ──

# 헤더 + 메뉴 전체 그리기 (alternate screen용)
draw_screen() {
    printf '\033[H\033[J' > /dev/tty
    printf '\n' > /dev/tty
    printf "  \033[1m적용할 alias를 선택하세요\033[0m\n" > /dev/tty
    printf "  \033[2m↑↓ 이동 │ Space 선택 │ a 전체선택 │ n 전체해제 │ Enter 확인 │ ESC/q 취소\033[0m\n" > /dev/tty
    printf '\n' > /dev/tty
    draw_menu
}

draw_menu() {
    local prev_cat="_required_"
    local idx=0
    local sel_count=0
    local total_count=${#ALIAS_ENTRIES[@]}

    # 고정 alias
    printf "  \033[1;36m── Required ──\033[0m\033[K\n" > /dev/tty
    for ((j=0; j<${#ALWAYS_ALIASES[@]}; j++)); do
        local aentry="${ALWAYS_ALIASES[$j]}"
        local aname="${aentry%%|*}"
        local avalue="${aentry#*|}"
        if [[ "${always_status[$j]}" == "changed" ]]; then
            printf "  [\033[0;32m✓\033[0m] %-12s \033[0;31m%s\033[0m \033[2m=>\033[0m \033[0;32m%s\033[0m\033[K\n" \
                "$aname" "${always_current[$j]}" "$avalue" > /dev/tty
        elif [[ "${always_status[$j]}" == "installed" ]]; then
            printf "  \033[2m[✓] %-12s → %s\033[0m\033[K\n" "$aname" "$avalue" > /dev/tty
        else
            printf "  [\033[0;32m✓\033[0m] %-12s \033[2m→\033[0m %s\033[K\n" "$aname" "$avalue" > /dev/tty
        fi
    done

    for entry in "${ALIAS_ENTRIES[@]}"; do
        local cat="${entry%%|*}"
        local rest="${entry#*|}"
        local name="${rest%%|*}"
        local value="${rest#*|}"
        local astate="${alias_status[$idx]}"
        local is_cursor=false
        [[ $idx -eq $cursor ]] && is_cursor=true

        # 카테고리 헤더
        if [[ "$cat" != "$prev_cat" ]]; then
            printf '\033[K\n' > /dev/tty
            printf "  \033[1;36m── %s ──\033[0m\033[K\n" "$cat" > /dev/tty
            prev_cat="$cat"
        fi

        local check=" "
        if [[ "${selected[$idx]}" == "1" ]]; then
            check="\033[0;32m✓\033[0m"
            sel_count=$((sel_count + 1))
        elif [[ "$astate" == "installed" || "$astate" == "changed" ]]; then
            check="\033[0;31m✗\033[0m"
        fi

        if [[ "$astate" == "installed" ]]; then
            if [[ "${selected[$idx]}" != "1" ]]; then
                # 제거 예정 - 빨간 취소선 느낌
                if [ "$is_cursor" = true ]; then
                    printf "\033[1m▸ \033[0m[${check}] \033[0;31m%-10s → %s\033[0m\033[K\n" "$name" "$value" > /dev/tty
                else
                    printf "  [${check}] \033[0;31m%-10s → %s\033[0m\033[K\n" "$name" "$value" > /dev/tty
                fi
            elif [ "$is_cursor" = true ]; then
                printf "\033[1m▸ \033[0m\033[2m[${check}\033[2m] %-10s → %s\033[0m\033[K\n" "$name" "$value" > /dev/tty
            else
                printf "  \033[2m[${check}\033[2m] %-10s → %s\033[0m\033[K\n" "$name" "$value" > /dev/tty
            fi
        elif [[ "$astate" == "changed" ]]; then
            local current="${alias_current[$idx]}"
            if [ "$is_cursor" = true ]; then
                printf "\033[1m▸ \033[0m[${check}] \033[1m%-10s\033[0m \033[0;31m%s\033[0m \033[2m=>\033[0m \033[0;32m%s\033[0m\033[K\n" \
                    "$name" "$current" "$value" > /dev/tty
            else
                printf "  [${check}] %-10s \033[0;31m%s\033[0m \033[2m=>\033[0m \033[0;32m%s\033[0m\033[K\n" \
                    "$name" "$current" "$value" > /dev/tty
            fi
        else
            if [ "$is_cursor" = true ]; then
                printf "\033[1m▸ \033[0m[${check}] \033[1m%-10s\033[0m \033[2m→\033[0m %s\033[K\n" "$name" "$value" > /dev/tty
            else
                printf "  [${check}] %-10s \033[2m→\033[0m %s\033[K\n" "$name" "$value" > /dev/tty
            fi
        fi

        idx=$((idx + 1))
    done

    printf '\033[K\n' > /dev/tty
    printf "  \033[2m%d/%d 선택됨  │  \033[0;32m✓\033[2m 추가/유지  \033[0;31m✗\033[2m 제거\033[0m\033[K" "$sel_count" "$total_count" > /dev/tty
}

select_aliases() {
    local count=${#ALIAS_ENTRIES[@]}
    cursor=0

    # 기존 블록이 있으면 설치된 alias만 선택, 첫 설치면 전체 선택
    if [ -n "$block_cache" ]; then
        for ((i=0; i<count; i++)); do
            if [[ "${alias_status[$i]}" == "installed" || "${alias_status[$i]}" == "changed" ]]; then
                selected[$i]=1
            else
                selected[$i]=0
            fi
        done
    else
        for ((i=0; i<count; i++)); do
            selected[$i]=1
        done
    fi

    # 대체 화면 진입 + 커서 숨기기
    printf '\033[?1049h\033[?25l' > /dev/tty
    # bash 3.2는 trap 안의 return 값을 호출한 쪽에 전하지 않으므로, 표시만 남기고 반복문에서 끝낸다
    local cancelled=0
    trap 'cancelled=1' INT

    draw_screen

    while true; do
        local key
        key=$(read_key)
        [ "$cancelled" = 1 ] && key="QUIT"

        case "$key" in
            UP)    [[ $cursor -gt 0 ]] && cursor=$((cursor - 1)) ;;
            DOWN)  [[ $cursor -lt $((count - 1)) ]] && cursor=$((cursor + 1)) ;;
            SPACE) selected[$cursor]=$(( 1 - ${selected[$cursor]} )) ;;
            ALL)   for ((i=0; i<count; i++)); do selected[$i]=1; done ;;
            NONE)  for ((i=0; i<count; i++)); do selected[$i]=0; done ;;
            ENTER) break ;;
            QUIT)
                trap - INT
                printf '\033[?25h\033[?1049l' > /dev/tty
                echo -e "${YELLOW}취소되었습니다.${NC}" > /dev/tty
                return 1
                ;;
        esac

        draw_screen
    done

    trap - INT
    printf '\033[?25h\033[?1049l' > /dev/tty
    return 0
}

# ── 상태 분석 ──

analyze_aliases() {
    local rc_file="$1"

    block_cache=""
    if block_exists "$rc_file"; then
        block_cache=$(get_block_content "$rc_file")
    fi

    # 고정 alias
    for ((j=0; j<${#ALWAYS_ALIASES[@]}; j++)); do
        local aentry="${ALWAYS_ALIASES[$j]}"
        local aname="${aentry%%|*}"
        local avalue="${aentry#*|}"
        local current
        current=$(block_alias_value "$aname")
        if [ -n "$current" ]; then
            if [[ "$current" == "$avalue" ]]; then
                always_status[$j]="installed"
            else
                always_status[$j]="changed"
                always_current[$j]="$current"
            fi
        else
            always_status[$j]="new"
            always_current[$j]=""
        fi
    done

    # 선택 alias
    for ((i=0; i<${#ALIAS_ENTRIES[@]}; i++)); do
        local entry="${ALIAS_ENTRIES[$i]}"
        local rest="${entry#*|}"
        local name="${rest%%|*}"
        local new_value="${rest#*|}"

        current=$(block_alias_value "$name")
        if [ -n "$current" ]; then
            if [[ "$current" == "$new_value" ]]; then
                alias_status[$i]="installed"
            else
                alias_status[$i]="changed"
                alias_current[$i]="$current"
            fi
        else
            alias_status[$i]="new"
        fi
    done
}

# ── 메인 ──

main() {
    [ -n "$ZSH_VERSION" ] && setopt LOCAL_OPTIONS KSH_ARRAYS

    local interactive=false
    local select_all=false
    local remove_mode=false
    typeset -a selected
    typeset -a alias_status
    typeset -a alias_current
    typeset -a always_status
    typeset -a always_current
    local block_cache=""

    while [[ $# -gt 0 ]]; do
        case "$1" in
            -i|--interactive) interactive=true; shift ;;
            -a|--all) select_all=true; shift ;;
            --remove) remove_mode=true; shift ;;
            -h|--help)
                echo "사용법: $0 [옵션]"
                echo ""
                echo "옵션:"
                echo "  -i, --interactive  대화형 모드로 RC 파일 선택"
                echo "  -a, --all          전체 alias 추가/업데이트 (선택 UI 생략)"
                echo "  --remove           설치된 모든 alias 제거"
                echo "  -h, --help         도움말 출력"
                return 0
                ;;
            *) echo -e "${RED}알 수 없는 옵션: $1${NC}" >&2; return 1 ;;
        esac
    done

    if [ "$select_all" = false ] && [ "$remove_mode" = false ] && ! (: < /dev/tty) 2>/dev/null; then
        echo -e "${YELLOW}대화형 터미널이 아닙니다. 전체 alias를 추가합니다.${NC}"
        select_all=true
    fi

    # RC 파일 결정
    local rc_file=""
    if [ "$interactive" = true ]; then
        rc_file=$(select_rc_file) || return 1
    else
        rc_file=$(detect_rc_file)
        if [ -z "$rc_file" ]; then
            echo -e "${YELLOW}셸을 자동 감지할 수 없습니다. 대화형 모드로 전환합니다.${NC}"
            rc_file=$(select_rc_file) || return 1
        fi
    fi

    if [ ! -f "$rc_file" ]; then
        if [ "$remove_mode" = true ]; then
            echo -e "${YELLOW}$rc_file 파일이 없습니다.${NC}"
            return 0
        fi
        echo -e "${YELLOW}$rc_file 파일이 없습니다. 새로 생성합니다.${NC}"
        touch "$rc_file" || return 1
    fi

    check_markers "$rc_file" || return 1

    # ── 제거 모드 ──
    if [ "$remove_mode" = true ]; then
        if ! block_exists "$rc_file"; then
            echo -e "${YELLOW}설치된 alias 블록이 없습니다.${NC}"
            return 0
        fi

        echo ""
        echo "대상 RC 파일: $rc_file"
        echo "================================"
        echo ""
        echo "제거될 alias:"

        get_block_content "$rc_file" | grep "^alias " | while read -r line; do
            local name_eq="${line#alias }"
            local aname="${name_eq%%=*}"
            echo -e "  ${RED}[-]${NC} ${aname}"
        done

        echo ""
        echo "================================"
        echo ""
        if ! (: < /dev/tty) 2>/dev/null; then
            echo "터미널이 없어 확인받을 수 없으므로 제거하지 않았습니다." >&2
            return 1
        fi
        printf "제거하시겠습니까? (y/N): " > /dev/tty
        read confirm < /dev/tty

        if [[ "$confirm" != "y" && "$confirm" != "Y" ]]; then
            echo -e "${YELLOW}취소되었습니다.${NC}"
            return 0
        fi

        remove_block "$rc_file" || { write_failed "$rc_file"; return 1; }

        # 현재 셸에서 alias 해제 (source 실행 시)
        if [[ "${BASH_SOURCE[0]}" != "${0}" ]] 2>/dev/null || [ -n "$ZSH_EVAL_CONTEXT" ]; then
            for aentry in "${ALWAYS_ALIASES[@]}"; do
                local aname="${aentry%%|*}"
                unalias "$aname" 2>/dev/null
            done
            for entry in "${ALIAS_ENTRIES[@]}"; do
                local rest="${entry#*|}"
                local name="${rest%%|*}"
                unalias "$name" 2>/dev/null
            done
            echo -e "${GREEN}alias 블록이 제거되고 현재 셸에서 해제되었습니다.${NC}"
        else
            echo -e "${GREEN}alias 블록이 제거되었습니다.${NC}"
            echo -e "${YELLOW}현재 셸에 반영하려면 새 터미널을 열어주세요.${NC}"
        fi
        return 0
    fi

    # ── 설치/업데이트 모드 ──
    analyze_aliases "$rc_file"

    if [ "$select_all" = true ]; then
        for ((i=0; i<${#ALIAS_ENTRIES[@]}; i++)); do
            selected[$i]=1
        done
    else
        if ! select_aliases; then
            return 1
        fi
    fi

    echo ""
    echo "대상 RC 파일: $rc_file"
    echo "================================"
    echo ""

    local added=0
    local updated=0
    local removed=0
    local unchanged=0

    # 고정 alias 상태
    for ((j=0; j<${#ALWAYS_ALIASES[@]}; j++)); do
        local aentry="${ALWAYS_ALIASES[$j]}"
        local aname="${aentry%%|*}"
        local avalue="${aentry#*|}"
        if [[ "${always_status[$j]}" == "installed" ]]; then
            echo -e "${DIM}[=]${NC} alias '$aname' 변경 없음"
            unchanged=$((unchanged + 1))
        elif [[ "${always_status[$j]}" == "changed" ]]; then
            echo -e "${CYAN}[UPDATE]${NC} alias ${aname}='${avalue}'"
            updated=$((updated + 1))
        else
            echo -e "${GREEN}[ADD]${NC} alias ${aname}='${avalue}'"
            added=$((added + 1))
        fi
    done

    # 선택 alias 상태
    for ((i=0; i<${#ALIAS_ENTRIES[@]}; i++)); do
        local entry="${ALIAS_ENTRIES[$i]}"
        local rest="${entry#*|}"
        local alias_name="${rest%%|*}"
        local alias_value="${rest#*|}"
        local astate="${alias_status[$i]}"

        if [[ "${selected[$i]}" == "1" ]]; then
            if [[ "$astate" == "installed" ]]; then
                echo -e "${DIM}[=]${NC} alias '$alias_name' 변경 없음"
                unchanged=$((unchanged + 1))
            elif [[ "$astate" == "changed" ]]; then
                echo -e "${CYAN}[UPDATE]${NC} alias ${alias_name}='${alias_value}'"
                updated=$((updated + 1))
            else
                echo -e "${GREEN}[ADD]${NC} alias ${alias_name}='${alias_value}'"
                added=$((added + 1))
            fi
        elif [[ "$astate" == "installed" || "$astate" == "changed" ]]; then
            echo -e "${RED}[REMOVE]${NC} alias '${alias_name}'"
            removed=$((removed + 1))
        fi
    done

    # 블록 교체: 기존 제거 → 새로 작성
    remove_block "$rc_file" || { write_failed "$rc_file"; return 1; }
    {
        echo ""
        echo "$MARKER_BEGIN"
        for aentry in "${ALWAYS_ALIASES[@]}"; do
            local aname="${aentry%%|*}"
            local avalue="${aentry#*|}"
            echo "alias ${aname}='${avalue}'"
        done
        for ((i=0; i<${#ALIAS_ENTRIES[@]}; i++)); do
            [[ "${selected[$i]}" != "1" ]] && continue
            local entry="${ALIAS_ENTRIES[$i]}"
            local rest="${entry#*|}"
            local alias_name="${rest%%|*}"
            local alias_value="${rest#*|}"
            echo "alias ${alias_name}='${alias_value}'"
        done
        echo "$MARKER_END"
    } >> "$rc_file" || { write_failed "$rc_file"; return 1; }

    # 제거된 alias는 현재 셸에서 해제
    if [ "$removed" -gt 0 ]; then
        if [[ "${BASH_SOURCE[0]}" != "${0}" ]] 2>/dev/null || [ -n "$ZSH_EVAL_CONTEXT" ]; then
            for ((i=0; i<${#ALIAS_ENTRIES[@]}; i++)); do
                if [[ "${selected[$i]}" != "1" && ("${alias_status[$i]}" == "installed" || "${alias_status[$i]}" == "changed") ]]; then
                    local entry="${ALIAS_ENTRIES[$i]}"
                    local rest="${entry#*|}"
                    local alias_name="${rest%%|*}"
                    unalias "$alias_name" 2>/dev/null
                fi
            done
        fi
    fi

    echo ""
    echo "================================"
    local summary="완료:"
    [ "$added" -gt 0 ] && summary+=" ${GREEN}${added}개 추가${NC},"
    [ "$updated" -gt 0 ] && summary+=" ${CYAN}${updated}개 업데이트${NC},"
    [ "$removed" -gt 0 ] && summary+=" ${RED}${removed}개 제거${NC},"
    [ "$unchanged" -gt 0 ] && summary+=" ${DIM}${unchanged}개 동일${NC},"
    summary="${summary%,}"
    echo -e "$summary"

    if [ "$added" -gt 0 ] || [ "$updated" -gt 0 ] || [ "$removed" -gt 0 ]; then
        echo ""
        if [[ "${BASH_SOURCE[0]}" != "${0}" ]] 2>/dev/null || [ -n "$ZSH_EVAL_CONTEXT" ]; then
            source "$rc_file"
            echo -e "${GREEN}alias가 현재 셸에 적용되었습니다.${NC}"
        else
            echo -e "${YELLOW}현재 셸에 바로 적용하려면:${NC}"
            echo -e "  ${GREEN}source $rc_file${NC}"
        fi
    fi
}

main "$@"
