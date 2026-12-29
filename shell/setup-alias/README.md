# Setup Aliases

자주 사용하는 alias들을 셸 RC 파일에 선택적으로 추가하는 스크립트

## 실행

```bash
source <(curl -fsSL https://handy.jeongph.dev/setup-alias)
```

> macOS 기본 bash(3.2)에서는 `source <(...)`가 아무 일도 하지 않는다. zsh나 bash 4 이상에서 실행한다. bash 3.2라면 파일로 받아 실행한다:
> `curl -fsSL https://handy.jeongph.dev/setup-alias -o setup-alias.sh && bash setup-alias.sh`

체크박스 UI에서 원하는 alias를 선택한 뒤 Enter로 적용

이후 업데이트는 `alias-fetch`로 실행

## 제거

```bash
source <(curl -fsSL https://handy.jeongph.dev/setup-alias) --remove
```

스크립트가 설치한 모든 alias를 RC 파일에서 제거하고 현재 셸에서 해제

## 옵션

```bash
# 전체 alias 추가 (선택 UI 생략)
source <(curl -fsSL https://handy.jeongph.dev/setup-alias) --all

# 제거
source <(curl -fsSL https://handy.jeongph.dev/setup-alias) --remove

# 대화형 모드 (RC 파일 직접 선택)
./setup-alias.sh -i

# 도움말
./setup-alias.sh -h
```

## 체크박스 조작법

| 키 | 동작 |
|----|------|
| `↑` `↓` | 항목 이동 |
| `Space` | 선택/해제 토글 |
| `a` | 전체 선택 |
| `n` | 전체 해제 |
| `Enter` | 확인 |
| `q` | 취소 |

## 상태 표시

| 표시 | 의미 |
|------|------|
| `[✓] name → value` | 신규 추가 예정 |
| `[✓] name → value` (흐리게) | 이미 설치됨 (동일 값) |
| `[✓] name old => new` | 값 변경 (빨간=현재, 초록=신규) |

## RC 파일 관리 방식

스크립트는 마커 블록으로 alias를 관리합니다:

```bash
# >>> https://handy.jeongph.dev/setup-alias >>>
alias alias-fetch='source <(curl -fsSL https://handy.jeongph.dev/setup-alias)'
alias c='claude'
...
# <<< https://handy.jeongph.dev/setup-alias <<<
```

- 설치/업데이트 시 블록 전체를 교체
- `--remove` 시 블록 전체를 삭제
- 블록 밖의 사용자 alias에는 영향 없음
- 구 URL(`jeongph.dev/handy/...`)로 설치됐던 레거시 블록은 **재설치/제거 시 자동 정리**

## 포함된 Alias

### 필수 (항상 포함)
| Alias | 명령어 |
|-------|--------|
| `alias-fetch` | `source <(curl -fsSL https://handy.jeongph.dev/setup-alias)` |
| `alias-list` | `sed -n "/^# >>>/,/^# <<</{ /^alias /p; }" "$HOME/.$(basename $SHELL)rc" 2>/dev/null` |

### Claude Code
| Alias | 명령어 |
|-------|--------|
| `c` | `claude` |
| `ca` | `claude --allow-dangerously-skip-permissions` |
| `cx` | `claude --dangerously-skip-permissions --model opus --effort max` |
| `cy` | `claude --dangerously-skip-permissions` |
| `cs` | `claude --model sonnet --effort xhigh --allow-dangerously-skip-permissions` |
| `co` | `claude --model opus --effort xhigh --allow-dangerously-skip-permissions` |
| `cf` | `claude --model fable --effort high --allow-dangerously-skip-permissions` |

### Tmux
| Alias | 명령어 |
|-------|--------|
| `t` | `tmux` |
| `tn` | `tmux new -s` |
| `tls` | `tmux ls` |
| `ta` | `tmux a` |
| `tat` | `tmux a -t` |
| `tkt` | `tmux kill-session -t` |
| `tk` | `tmux kill-session` |

### Kubernetes
| Alias | 명령어 |
|-------|--------|
| `k` | `kubectl` |
| `ktl` | `kubectl` |

### Docker
| Alias | 명령어 |
|-------|--------|
| `d` | `docker` |
| `dc` | `docker compose` |
| `dps` | `docker ps` |

### System
| Alias | 명령어 |
|-------|--------|
| `h` | `history` |
| `ports` | `ss -tulanp` (macOS는 `lsof -nP -i`) |
| `myip` | `curl -s ifconfig.me` |

### Directory
| Alias | 명령어 |
|-------|--------|
| `ll` | `ls -lF` |
| `la` | `ls -alF` |
| `..` | `cd ..` |
| `...` | `cd ../..` |

## 특징

- 체크박스 UI로 alias 선택 설치
- 마커 블록 방식으로 안전한 설치/업데이트/제거
- 기존 alias와 값 비교하여 상태 표시 (신규/동일/변경)
- bash/zsh 모두 호환 (`/dev/tty` 사용)
- `source <(curl ...)` 파이프 실행에서도 정상 동작
- 비대화형 환경을 자동 감지해 `--all` 모드로 전환
- source 방식 실행 시 alias 자동 적용/해제
