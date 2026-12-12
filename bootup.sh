#!/usr/bin/env bash
# bootup.sh —— 简化版引导脚本（纯 Shell）
#
# 职责划分：
#   包的获取与版本管理 —— Linux 用 mise，macOS 用 Homebrew（可用 BOOTUP_PKG 覆盖）
#   软件配置           —— 本脚本负责（默认 shell、shell 初始化配置、字体、LazyVim）
#
# 用法：
#   bash bootup.sh                          # 全流程（交互式选择默认 shell）
#   bash bootup.sh --shell fish|zsh|bash    # 跳过交互，直接指定
#   bash bootup.sh --dry-run                # 只打印将要执行的动作
#   bash bootup.sh --config-only            # 跳过工具安装，只做配置
#   bash bootup.sh --skip-font              # 不安装 Nerd Font
#   bash bootup.sh --skip-shell             # 不改默认 shell，也不写 shell 配置
#   bash bootup.sh --doctor                 # 只读自检，报告环境状态
#   bash bootup.sh --completion fish|zsh|bash  # 输出 shell 补全脚本
#   bash bootup.sh --version | --about      # 版本与项目信息
#
# 也可用环境变量 BOOTUP_SHELL 指定 shell（优先级低于 --shell）。
# 兼容 macOS 自带 bash 3.2：不用关联数组 / ${v^^} / mapfile。
set -euo pipefail

BOOTUP_VERSION="0.2.0"
# 发行版内置默认源；管道执行时用它，可用 BOOTUP_REPO 覆盖（不依赖 git）
BOOTUP_REPO_DEFAULT="https://github.com/Tao31415/bootup"
BOOTUP_REPO="${BOOTUP_REPO:-}"
BOOTUP_ISSUES=""
BOOTUP_ARCHIVE_URL=""
BOOTUP_RESOURCES_URL=""

# 默认工具清单，格式: spec|验证用二进制名
TOOLS='
neovim@latest|nvim
starship@latest|starship
gh@latest|gh
btop@latest|btop
zoxide@latest|zoxide
tree-sitter@latest|tree-sitter
lazygit@latest|lazygit
ripgrep@latest|rg
fd@latest|fd
fastfetch@latest|fastfetch
aqua:fish-shell/fish-shell@latest|fish
github:anomalyco/opencode@latest|opencode
'

# macOS/Homebrew 工具清单，格式: formula|验证用二进制名
# opencode 需要官方 tap，brew install 会自动添加
TOOLS_BREW='
neovim|nvim
starship|starship
gh|gh
btop|btop
zoxide|zoxide
tree-sitter-cli|tree-sitter
lazygit|lazygit
ripgrep|rg
fd|fd
fastfetch|fastfetch
fish|fish
anomalyco/tap/opencode-v2|opencode
'

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
RESOURCES="$SCRIPT_DIR/resources"
STATE_DIR="$HOME/.local/state/bootup"

DRY_RUN=0
CONFIG_ONLY=0
SKIP_FONT=0
SKIP_SHELL=0
INSTALL_BREW=0
TOOLS_SKIP=0
PKG_OPT=""
BREW_BIN=""
SHELL_OPT=""
MODE="run"        # run | doctor
COMPLETION_SHELL=""
EASTER_EGG=0

while [ "$#" -gt 0 ]; do
    case "$1" in
        --dry-run)     DRY_RUN=1 ;;
        --config-only) CONFIG_ONLY=1 ;;
        --skip-font)   SKIP_FONT=1 ;;
        --skip-shell)  SKIP_SHELL=1 ;;
        --install-brew) INSTALL_BREW=1 ;;
        --package-manager)
            shift
            PKG_OPT="${1:-}"
            ;;
        --package-manager=*) PKG_OPT="${1#--package-manager=}" ;;
        --shell)
            shift
            SHELL_OPT="${1:-}"
            ;;
        --shell=*)     SHELL_OPT="${1#--shell=}" ;;
        --doctor)      MODE="doctor" ;;
        --completion)
            shift
            COMPLETION_SHELL="${1:-}"
            ;;
        --completion=*) COMPLETION_SHELL="${1#--completion=}" ;;
        --version|--about) MODE="version" ;;
        --easter-egg)  EASTER_EGG=1 ;;
        -h|--help)     MODE="help" ;;
        *)
            echo "bootup.sh: 未知参数: $1" >&2
            exit 2
            ;;
    esac
    shift
done

# ── 输出 ────────────────────────────────────────────────────────
log()  { printf '\033[1;36m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[!]\033[0m %s\n' "$*" >&2; }
ok()   { printf '\033[1;32m[ok]\033[0m %s\n' "$*"; }
fail() { printf '\033[1;31m[x]\033[0m %s\n' "$*"; }

# 源自动识别：BOOTUP_REPO 环境变量 > 发行版内置默认值（不依赖 git）
resolve_repo() {
    [ -z "$BOOTUP_REPO" ] && BOOTUP_REPO="$BOOTUP_REPO_DEFAULT"
    BOOTUP_ISSUES="$BOOTUP_REPO/issues"
    BOOTUP_RESOURCES_URL=""
    case "$BOOTUP_REPO" in
        *github.com*)
            BOOTUP_ARCHIVE_URL="$BOOTUP_REPO/archive/refs/heads/main.tar.gz"
            BOOTUP_RESOURCES_URL="$BOOTUP_REPO/releases/latest/download/resources.tar.gz"
            ;;
        *)
            # Gitee 不支持 /releases/latest/download/<file>（实测 404），
            # 但带明确 tag 的 /releases/download/<tag>/<file> 可用（实测 200）
            BOOTUP_ARCHIVE_URL="$BOOTUP_REPO/repository/archive/main.tar.gz"
            BOOTUP_RESOURCES_URL="$BOOTUP_REPO/releases/download/shell-latest/resources.tar.gz"
            ;;
    esac
}
resolve_repo

usage() {
    cat <<EOF
bootup.sh —— 简化版引导脚本（纯 Shell）

职责：包管理 Linux 用 mise / macOS 用 Homebrew；脚本负责 shell 配置、Nerd Font、默认 shell、LazyVim

用法:
  bash bootup.sh                             # 全流程（交互式选择默认 shell）
  bash bootup.sh --shell fish|zsh|bash       # 跳过交互，直接指定
  bash bootup.sh --dry-run                   # 只打印将要执行的动作
  bash bootup.sh --config-only               # 跳过工具安装，只做配置
  bash bootup.sh --skip-font                 # 不安装 Nerd Font
  bash bootup.sh --skip-shell                # 不改默认 shell，也不写 shell 配置
  bash bootup.sh --install-brew              # macOS: 未安装 brew 时执行官方安装脚本
  bash bootup.sh --package-manager brew|mise # 覆盖自动选择的包管理器
  bash bootup.sh --doctor                    # 只读自检，报告环境状态
  bash bootup.sh --completion fish|zsh|bash  # 输出 shell 补全脚本
  bash bootup.sh --version | --about         # 版本与项目信息
  bash bootup.sh --easter-egg                # 彩蛋横幅

环境变量:
  BOOTUP_SHELL  指定默认 shell（优先级低于 --shell）
  BOOTUP_HOME   自举时仓库落地目录（默认 ~/.local/share/bootup）
  BOOTUP_PKG    覆盖包管理器（brew|mise，优先级低于 --package-manager）

Repo:    $BOOTUP_REPO
Issues:  $BOOTUP_ISSUES
Docs:    docs/TOOLCHAIN.md / docs/install.md
EOF
}

version_info() {
    printf 'bootup %s (shell-only)\n' "$BOOTUP_VERSION"
    printf 'repo:    %s\n' "$BOOTUP_REPO"
    printf 'issues:  %s\n' "$BOOTUP_ISSUES"
    printf 'shell:   %s\n' "${BASH_VERSION:+bash $BASH_VERSION}"
}

print_completion() {
    case "$COMPLETION_SHELL" in
        fish)
            cat <<'EOF'
complete -c bootup -f
complete -c bootup -l dry-run -d '预览全部变更'
complete -c bootup -l config-only -d '跳过工具安装'
complete -c bootup -l skip-font -d '不安装 Nerd Font'
complete -c bootup -l skip-shell -d '不改默认 shell'
complete -c bootup -l install-brew -d 'macOS: 未安装 brew 时执行官方安装脚本'
complete -c bootup -l package-manager -r -a 'brew mise' -d '覆盖包管理器'
complete -c bootup -l doctor -d '只读自检'
complete -c bootup -l version -d '显示版本'
complete -c bootup -l completion -r -a 'fish zsh bash' -d '生成补全脚本'
complete -c bootup -l shell -r -a 'fish zsh bash' -d '指定默认 shell'
EOF
            ;;
        zsh)
            cat <<'EOF'
#compdef bootup
_arguments \
  '--dry-run[预览全部变更]' \
  '--config-only[跳过工具安装]' \
  '--skip-font[不安装 Nerd Font]' \
  '--skip-shell[不改默认 shell]' \
  '--install-brew[macOS: 未安装 brew 时执行官方安装脚本]' \
  '--package-manager=[覆盖包管理器]:pkg:(brew mise)' \
  '--doctor[只读自检]' \
  '--version[显示版本]' \
  '--completion=[生成补全脚本]:shell:(fish zsh bash)' \
  '--shell=[指定默认 shell]:shell:(fish zsh bash)'
EOF
            ;;
        bash)
            cat <<'EOF'
_bootup_completion() {
  local cur="${COMP_WORDS[COMP_CWORD]}"
  COMPREPLY=( $(compgen -W '--dry-run --config-only --skip-font --skip-shell --install-brew --package-manager --doctor --version --help --completion --shell' -- "$cur") )
}
complete -F _bootup_completion bootup
EOF
            ;;
        *)
            echo "bootup.sh: --completion 需要 fish|zsh|bash" >&2
            exit 2
            ;;
    esac
}

# 彩蛋横幅（默认横幅保持不变，仅 --easter-egg 触发）
easter_egg() {
    printf '\033[1;35m'
    cat <<'EOF'
      ___  ___
     ( o ) ( o )
      \ /   \ /
       |  ^  |
      /|_____|\
     /  bootup  \
    +------------+
EOF
    printf '\033[0m\n'
    echo '  开机第一件事，从裸机到工作台。'
}

banner() {
    printf '\033[1;36m'
    cat <<'BANNER'
 ________  ________  ________  _________  ___  ___  ________   
|\   __  \|\   __  \|\   __  \|\___   ___\\  \|\  \|\   __  \  
\ \  \|\ /\ \  \|\  \ \  \|\  \|___ \  \_\ \  \\\  \ \  \|\  \ 
 \ \   __  \ \  \\\  \ \  \\\  \   \ \  \ \ \  \\\  \ \   ____\
  \ \  \|\  \ \  \\\  \ \  \\\  \   \ \  \ \ \  \\\  \ \  \___|
   \ \_______\ \_______\ \_______\   \ \__\ \ \_______\ \__\   
    \|_______|\|_______|\|_______|    \|__|  \|_______|\|__|
BANNER
    printf '\033[0m\n'
    if [ "$(uname -s)" = "Darwin" ]; then PKG_LABEL=Homebrew; else PKG_LABEL=mise; fi
    cat <<FEATURES
    bootup.sh 将完成：
      · 通过 $PKG_LABEL 安装常用开发工具（nvim / starship / zoxide / lazygit / fastfetch ...）
      · 安装 FiraCode Nerd Font
      · 写入所选 shell 的初始化配置
      · 切换默认 shell
      · 安装 LazyVim starter
FEATURES
    printf '\n'
}

run() {
    if [ "$DRY_RUN" -eq 1 ]; then
        printf '[dry-run]'; printf ' %q' "$@"; printf '\n'
    else
        "$@"
    fi
}

# 需要 sudo 的命令：root / sudo -n 可用时直接用 sudo，否则交给用户输入密码
SUDO=""
if [ "$(id -u)" -ne 0 ] && sudo -n true 2>/dev/null; then
    SUDO="sudo"
fi

sudo_run() {
    if [ "$DRY_RUN" -eq 1 ]; then
        printf '[dry-run]'; printf ' %q' "$@"; printf '\n'
    elif [ -n "$SUDO" ]; then
        "$SUDO" "$@"
    elif [ "$(id -u)" -eq 0 ]; then
        "$@"
    else
        sudo "$@"
    fi
}

# 安全落盘：目标不存在直接复制；内容不同则先备份
install_file() {
    src=$1 dst=$2
    if [ ! -f "$src" ]; then warn "缺少配置文件: $src"; return 1; fi
    if [ "$DRY_RUN" -eq 1 ]; then
        printf '[dry-run] cp %s %s\n' "$src" "$dst"
        return 0
    fi
    mkdir -p "$(dirname "$dst")"
    if [ -f "$dst" ]; then
        if cmp -s "$src" "$dst"; then
            ok "已是最新: $dst"
            return 0
        fi
        cp -f "$dst" "$dst.bak.$(date +%s)"
        warn "已备份原文件: $dst.bak.*"
    fi
    cp -f "$src" "$dst"
    ok "写入: $dst"
}

# 用字符串内容落盘（复用 install_file 的备份逻辑）
write_config_file() {
    content=$1 dst=$2
    tmp=$(mktemp)
    printf '%s\n' "$content" > "$tmp"
    install_file "$tmp" "$dst"
    rc=$?
    rm -f "$tmp"
    return $rc
}

# 向 rc 文件追加一行 source（已存在则跳过）
ensure_source_line() {
    rcfile=$1 line=$2
    if [ -f "$rcfile" ] && grep -qxF "$line" "$rcfile"; then
        ok "已配置: $rcfile"
        return 0
    fi
    if [ "$DRY_RUN" -eq 1 ]; then
        printf '[dry-run] echo %s >> %s\n' "$line" "$rcfile"
        return 0
    fi
    mkdir -p "$(dirname "$rcfile")"
    printf '\n# added by bootup\n%s\n' "$line" >> "$rcfile"
    ok "追加: $rcfile"
}

# 自举：管道执行（curl ... | bash）时脚本旁没有 resources，先拉取仓库
ensure_resources() {
    BOOTUP_HOME="${BOOTUP_HOME:-$HOME/.local/share/bootup}"
    if [ -f "$RESOURCES/fish/config.fish" ] && \
       [ -f "$RESOURCES/fish/conf.d/00-mise.fish" ] && \
       [ -f "$RESOURCES/starship.toml" ]; then
        return 0
    fi
    # 管道执行时 $0 是 bash，SCRIPT_DIR 不可靠；优先复用已自举的目录
    if [ -f "$BOOTUP_HOME/resources/fish/config.fish" ] && \
       [ -f "$BOOTUP_HOME/resources/fish/conf.d/00-mise.fish" ] && \
       [ -f "$BOOTUP_HOME/resources/starship.toml" ]; then
        SCRIPT_DIR="$BOOTUP_HOME"
        RESOURCES="$SCRIPT_DIR/resources"
        return 0
    fi

    log "本地资源缺失，拉取 bootup 到 $BOOTUP_HOME"
    if [ "$DRY_RUN" -eq 1 ]; then
        if [ -n "$BOOTUP_RESOURCES_URL" ]; then
            printf '[dry-run] curl -fsSL %s | tar -xz -C %s/resources\n' "$BOOTUP_RESOURCES_URL" "$BOOTUP_HOME"
        else
            printf '[dry-run] curl -fsSL %s | tar -xz（取其中的 resources/）\n' "$BOOTUP_ARCHIVE_URL"
        fi
        SCRIPT_DIR="$BOOTUP_HOME"
        RESOURCES="$SCRIPT_DIR/resources"
        return 0
    fi

    mkdir -p "$BOOTUP_HOME"
    fetched=0

    # 优先下载 Release 中的 resources.tar.gz（不依赖 git，体积最小）
    if [ "$fetched" -eq 0 ] && [ -n "$BOOTUP_RESOURCES_URL" ]; then
        tmp=$(mktemp -d)
        if curl -fsSL --max-time 180 "$BOOTUP_RESOURCES_URL" -o "$tmp/resources.tar.gz" 2>/dev/null; then
            mkdir -p "$BOOTUP_HOME/resources"
            if tar -xzf "$tmp/resources.tar.gz" -C "$BOOTUP_HOME/resources" >/dev/null 2>&1; then
                fetched=1
            fi
        fi
        rm -rf "$tmp"
    fi

    # 最后回退到仓库 archive tarball
    if [ "$fetched" -eq 0 ]; then
        tmp=$(mktemp -d)
        if curl -fsSL --max-time 180 "$BOOTUP_ARCHIVE_URL" -o "$tmp/src.tar.gz" 2>/dev/null; then
            if tar -xzf "$tmp/src.tar.gz" -C "$tmp" >/dev/null 2>&1; then
                extracted=$(find "$tmp" -mindepth 1 -maxdepth 1 -type d -name 'bootup*' | head -1)
                if [ -n "$extracted" ] && [ -d "$extracted/resources" ]; then
                    mkdir -p "$BOOTUP_HOME/resources"
                    cp -R "$extracted/resources/." "$BOOTUP_HOME/resources/" 2>/dev/null && fetched=1
                fi
            fi
        fi
        rm -rf "$tmp"
    fi

    SCRIPT_DIR="$BOOTUP_HOME"
    RESOURCES="$SCRIPT_DIR/resources"
    if [ ! -f "$RESOURCES/fish/config.fish" ]; then
        warn "资源拉取失败：$RESOURCES 不完整；请检查网络，或手动下载 $BOOTUP_RESOURCES_URL"
        return 1
    fi
    ok "资源就绪: $RESOURCES"
}

# 首次运行提示（写标记，之后不再输出）
first_run_tip() {
    marker="$STATE_DIR/first_run"
    if [ -f "$marker" ]; then return 0; fi
    log '提示: --dry-run 可预览全部变更；--doctor 可只读自检环境'
    if [ "$DRY_RUN" -eq 0 ]; then
        mkdir -p "$STATE_DIR"
        : > "$marker"
    fi
}

# 升级提醒：每天最多查一次，离线静默失败
check_update() {
    [ "$DRY_RUN" -eq 1 ] && return 0
    marker="$STATE_DIR/last_update_check"
    now=$(date +%s)
    if [ -f "$marker" ]; then
        last=$(cat "$marker" 2>/dev/null || echo 0)
        case "$last" in ''|*[!0-9]*) last=0 ;; esac
        if [ "$now" -lt "$((last + 86400))" ]; then return 0; fi
    fi
    mkdir -p "$STATE_DIR"
    printf '%s\n' "$now" > "$marker"
    remote=$(curl -fsSL --max-time 8 "$BOOTUP_REPO/raw/shell-only/bootup.sh" 2>/dev/null \
        | sed -n 's/^BOOTUP_VERSION="\([^"]*\)".*/\1/p' | head -1) || true
    if [ -n "$remote" ] && [ "$remote" != "$BOOTUP_VERSION" ]; then
        log "有新版本可用: $BOOTUP_VERSION -> $remote（$BOOTUP_REPO）"
    fi
}

# 只读自检：不安装任何东西
doctor() {
    passed=0 failed=0
    export PATH="$HOME/.local/bin:$PATH"
    case "$(uname -s)" in
        Darwin) DOC_OS=macos; DOC_PKG="${BOOTUP_PKG:-brew}" ;;
        *)      DOC_OS=linux; DOC_PKG="${BOOTUP_PKG:-mise}" ;;
    esac
    [ "$DOC_PKG" = "brew" ] || [ "$DOC_PKG" = "mise" ] || DOC_PKG=brew
    check() {
        label=$1; shift
        if "$@" >/dev/null 2>&1; then
            ok "$label"; passed=$((passed + 1))
        else
            fail "$label"; failed=$((failed + 1))
        fi
    }
    log "bootup doctor —— 只读环境自检"

    for cmd in curl unzip chsh cmp; do
        check "依赖: $cmd" command -v "$cmd"
    done
    if [ "$DOC_PKG" = "brew" ]; then
        if command -v brew >/dev/null 2>&1; then
            ok "brew: $(brew --version 2>/dev/null | head -1)"
            passed=$((passed + 1))
            printf '%s\n' "$TOOLS_BREW" | while IFS='|' read -r formula bin; do
                [ -z "$formula" ] && continue
                if command -v "$bin" >/dev/null 2>&1; then
                    ok "工具: $bin"
                else
                    fail "工具: $bin"
                fi
            done
        else
            fail "brew 未安装"; failed=$((failed + 1))
        fi
    elif command -v mise >/dev/null 2>&1; then
        ok "mise: $(mise --version 2>/dev/null | head -1)"
        passed=$((passed + 1))
        printf '%s\n' "$TOOLS" | while IFS='|' read -r spec bin; do
            [ -z "$spec" ] && continue
            if mise exec -- "$bin" --version >/dev/null 2>&1; then
                ok "工具: $bin"
            else
                fail "工具: $bin"
            fi
        done
    else
        fail "mise 未安装"; failed=$((failed + 1))
    fi

    check "resources 完整" test -f "$RESOURCES/fish/config.fish"
    check "starship.toml" test -f "$HOME/.config/starship.toml"
    check "fish config.fish" test -f "$HOME/.config/fish/config.fish"
    check "fish conf.d/00-mise.fish" test -f "$HOME/.config/fish/conf.d/00-mise.fish"
    if [ "$DOC_OS" = "macos" ]; then
        check "fish conf.d/00-brew.fish" test -f "$HOME/.config/fish/conf.d/00-brew.fish"
        FONT_CHECK_DIR="$HOME/Library/Fonts"
    else
        FONT_CHECK_DIR="$HOME/.local/share/fonts"
    fi
    check "LazyVim starter" test -f "$HOME/.config/nvim/init.lua"
    check "Nerd Font 已安装" test "$(find "$FONT_CHECK_DIR" -name '*.ttf' 2>/dev/null | wc -l | tr -d ' ')" != "0"
    check "sort -V 可用" sh -c "printf '0.9.5\n0.11.2\n' | sort -V >/dev/null 2>&1"

    if command -v getent >/dev/null 2>&1; then
        login_shell=$(getent passwd "$(id -un)" 2>/dev/null | cut -d: -f7 || true)
    else
        login_shell=$(dscl . -read "/Users/$(id -un)" UserShell 2>/dev/null | awk '{print $2}' || true)
    fi
    if [ -n "$login_shell" ]; then
        ok "登录 shell: $login_shell"
        passed=$((passed + 1))
    else
        warn "无法读取登录 shell"; failed=$((failed + 1))
    fi

    printf '\n%d passed, %d failed\n' "$passed" "$failed"
    [ "$failed" -eq 0 ]
}

# ── 早退模式 ────────────────────────────────────────────────────
case "$MODE" in
    help)    usage; exit 0 ;;
    version) version_info; exit 0 ;;
esac
if [ -n "$COMPLETION_SHELL" ]; then
    print_completion
    exit 0
fi

export PATH="$HOME/.local/bin:$PATH"

banner
if [ "$EASTER_EGG" -eq 1 ]; then easter_egg; fi
if [ "$MODE" != "doctor" ]; then first_run_tip; fi

# doctor 在依赖安装之前运行，保证只读
if [ "$MODE" = "doctor" ]; then
    doctor
    exit $?
fi

# 拉取 resources（管道执行时必需）
ensure_resources

# 平台探测
UNAME_S=$(uname -s)
ARCH=$(uname -m)
case "$UNAME_S" in
    Darwin) OS=macos ;;
    Linux)  OS=linux ;;
    *)      OS=unknown ;;
esac
# 包管理器选择：macOS 默认 brew，其余默认 mise；环境变量 / 命令行可覆盖
case "$OS" in
    macos) PKG_DEFAULT=brew ;;
    *)     PKG_DEFAULT=mise ;;
esac
PKG="${PKG_OPT:-${BOOTUP_PKG:-$PKG_DEFAULT}}"
case "$PKG" in
    brew|mise) ;;
    *) warn "未知包管理器: $PKG，回退到 $PKG_DEFAULT"; PKG="$PKG_DEFAULT" ;;
esac
if [ "$OS" = "macos" ]; then
    export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
fi
log "平台: $OS / $ARCH / shell=${SHELL:-unknown}"
log "环境: bash=$BASH_VERSION pkg=$PKG proxy=$( [ -n "${http_proxy:-}${https_proxy:-}" ] && echo yes || echo no)"

# 系统中已有的 zsh / bash（fish 始终可选，由 mise 提供）
ZSH_BIN=$(command -v zsh 2>/dev/null || true)
BASH_BIN=$(command -v bash 2>/dev/null || true)

# ── 0. 交互式选择默认 shell ────────────────────────────────────
select_shell() {
    case "$SHELL_OPT" in
        fish|zsh|bash) printf '%s' "$SHELL_OPT"; return 0 ;;
    esac
    case "${BOOTUP_SHELL:-}" in
        fish|zsh|bash) printf '%s' "$BOOTUP_SHELL"; return 0 ;;
    esac
    if [ "$DRY_RUN" -eq 1 ] || [ ! -t 0 ]; then
        printf 'fish'   # 非交互环境默认 fish
        return 0
    fi
    log "选择默认 shell（zsh / bash 仅列出系统中已安装的，本脚本不负责安装它们）" >&2
    printf '  1) fish   （由 %s 提供，安装后可选）\n' "$PKG" >&2
    [ -n "$ZSH_BIN" ]  && printf '  2) zsh    （%s）\n' "$ZSH_BIN" >&2
    [ -n "$BASH_BIN" ] && printf '  3) bash   （%s）\n' "$BASH_BIN" >&2
    printf '请输入选项 [1]: ' >&2
    IFS= read -r choice || choice=""
    choice=${choice%$'\r'}   # 兼容 CRLF 终端
    case "$choice" in
        1|"")   printf 'fish' ;;
        2)      [ -n "$ZSH_BIN" ]  && printf 'zsh'  || printf 'fish' ;;
        3)      [ -n "$BASH_BIN" ] && printf 'bash' || printf 'fish' ;;
        fish|zsh|bash) printf '%s' "$choice" ;;
        *)      printf 'fish' ;;
    esac
}

if [ "$SKIP_SHELL" -eq 1 ]; then
    SELECTED_SHELL=""
else
    SELECTED_SHELL=$(select_shell)
    # 显式指定的 zsh/bash 若系统中不存在，回退到 fish（本脚本不负责安装它们）
    case "$SELECTED_SHELL" in
        zsh)  if [ -z "$ZSH_BIN" ]; then warn "系统未安装 zsh，回退到 fish"; SELECTED_SHELL=fish; fi ;;
        bash) if [ -z "$BASH_BIN" ]; then warn "系统未安装 bash，回退到 fish"; SELECTED_SHELL=fish; fi ;;
    esac
    log "默认 shell: $SELECTED_SHELL"
fi

# ── 1. 前置依赖（只装引导所需，不用包管理器装工具）──────────────
log "检查前置依赖 (curl / unzip / chsh / cmp)"
need_apt=0
need_dnf=0
for cmd in curl unzip chsh cmp; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        case "$OS" in
            linux)
                if command -v apt-get >/dev/null 2>&1; then need_apt=1
                elif command -v dnf >/dev/null 2>&1; then need_dnf=1
                else warn "无法确定包管理器，请手动安装: $cmd"; fi
                ;;
            macos) warn "缺少 $cmd，请用 brew install 安装" ;;
            *) warn "请手动安装: $cmd" ;;
        esac
    fi
done
if [ "$need_apt" -eq 1 ] && [ "$DRY_RUN" -eq 0 ]; then
    sudo_run apt-get update -qq
    sudo_run apt-get install -y -qq curl unzip ca-certificates passwd diffutils
fi
if [ "$need_dnf" -eq 1 ] && [ "$DRY_RUN" -eq 0 ]; then
    # Fedora: chsh 在 util-linux，cmp 在 diffutils
    sudo_run dnf install -y -q curl unzip ca-certificates util-linux diffutils
fi

# ── 2. 准备包管理器 ────────────────────────────────────────────
ensure_brew() {
    BREW_BIN=$(command -v brew 2>/dev/null || true)
    if [ -z "$BREW_BIN" ]; then
        for candidate in /opt/homebrew/bin/brew /usr/local/bin/brew; do
            if [ -x "$candidate" ]; then BREW_BIN=$candidate; break; fi
        done
    fi
    if [ -n "$BREW_BIN" ]; then
        BREW_DIR=$(dirname "$BREW_BIN")
        case ":$PATH:" in
            *":$BREW_DIR:"*) ;;
            *) export PATH="$BREW_DIR:$PATH" ;;
        esac
        ok "brew: $("$BREW_BIN" --version 2>/dev/null | head -1) ($BREW_BIN)"
        return 0
    fi
    if [ "$DRY_RUN" -eq 1 ]; then
        printf '[dry-run] NONINTERACTIVE=1 /bin/bash <(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)\n'
        TOOLS_SKIP=1
        return 0
    fi
    if [ "$INSTALL_BREW" -eq 1 ]; then
        log "安装 Homebrew"
        tmp=$(mktemp -d)
        if curl -fsSL --max-time 120 https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh -o "$tmp/install.sh" 2>/dev/null; then
            NONINTERACTIVE=1 /bin/bash "$tmp/install.sh"
        else
            warn "Homebrew 安装脚本下载失败"
        fi
        rm -rf "$tmp"
        BREW_BIN=$(command -v brew 2>/dev/null || true)
        [ -z "$BREW_BIN" ] && [ -x /opt/homebrew/bin/brew ] && BREW_BIN=/opt/homebrew/bin/brew
        [ -z "$BREW_BIN" ] && [ -x /usr/local/bin/brew ] && BREW_BIN=/usr/local/bin/brew
        if [ -n "$BREW_BIN" ]; then
            export PATH="$(dirname "$BREW_BIN"):$PATH"
            ok "brew: $("$BREW_BIN" --version 2>/dev/null | head -1) ($BREW_BIN)"
            return 0
        fi
    fi
    warn "未找到 brew，跳过工具安装；可执行官方安装脚本，或加 --install-brew"
    TOOLS_SKIP=1
}

if [ "$PKG" = "brew" ]; then
    ensure_brew
else
    if ! command -v mise >/dev/null 2>&1; then
        log "安装 mise"
        if [ "$DRY_RUN" -eq 1 ]; then
            echo '[dry-run] curl -fsSL https://mise.run | sh'
        else
            curl -fsSL https://mise.run | sh
        fi
    fi
    export PATH="$HOME/.local/bin:$PATH"
    if command -v mise >/dev/null 2>&1; then
        ok "mise: $(mise --version 2>/dev/null | head -1)"
    else
        warn "mise 不可用，跳过工具安装"
        CONFIG_ONLY=1
    fi
fi

export CI=1
export MISE_YES=1

# ── 3. 用 mise 安装工具 ────────────────────────────────────────
mise_install_tools() {
    printf '%s\n' "$TOOLS" | while IFS='|' read -r spec bin; do
        [ -z "$spec" ] && continue
        if [ -n "$bin" ] && mise exec -- "$bin" --version >/dev/null 2>&1; then
            ok "已安装，跳过: $spec"
            continue
        fi
        log "mise use -g $spec"
        run mise use -g "$spec"
    done
}

brew_install_tools() {
    printf '%s\n' "$TOOLS_BREW" | while IFS='|' read -r formula bin; do
        [ -z "$formula" ] && continue
        if command -v "$bin" >/dev/null 2>&1; then
            ok "已安装，跳过: $bin"
            continue
        fi
        log "brew install $formula"
        run "$BREW_BIN" install "$formula"
    done
}

if [ "$CONFIG_ONLY" -eq 0 ] && [ "$TOOLS_SKIP" -eq 0 ]; then
    case "$PKG" in
        brew) log "通过 Homebrew 安装工具"; brew_install_tools ;;
        mise) log "通过 mise 安装工具"; mise_install_tools ;;
    esac
else
    log "跳过工具安装 (--config-only / 包管理器不可用)"
fi

# ── 4. 安装 Nerd Font（starship 需要，与 shell 无关）───────────
if [ "$SKIP_FONT" -eq 0 ]; then
    FONT_ZIP="$RESOURCES/FiraCode.zip"
    if [ -f "$FONT_ZIP" ]; then
        case "$OS" in
            linux) FONT_DIR="$HOME/.local/share/fonts" ;;
            macos) FONT_DIR="$HOME/Library/Fonts" ;;
            *)     FONT_DIR="$HOME/.local/share/fonts" ;;
        esac
        log "安装 FiraCode Nerd Font -> $FONT_DIR"
        if [ "$DRY_RUN" -eq 0 ]; then mkdir -p "$FONT_DIR"; fi
        run unzip -o -q "$FONT_ZIP" -d "$FONT_DIR"
        if command -v fc-cache >/dev/null 2>&1; then
            run fc-cache -f "$FONT_DIR"
        fi
    else
        warn "未找到字体包: $FONT_ZIP"
    fi
fi

# 按包管理器生成初始化片段：mise 需要 activate，brew 需要 shellenv
zsh_init_content() {
    cat <<'EOF'
# bootup 管理的 zsh 配置（由 ~/.zshrc 引入）
export PATH="$HOME/.local/bin:$PATH"
EOF
    if [ "$PKG" = "brew" ]; then
        if [ -n "${BREW_BIN:-}" ]; then
            printf 'eval "$(%s shellenv)"\n' "$BREW_BIN"
        fi
    else
        cat <<'EOF'
# mise 必须最先加载，后续 starship / zoxide 依赖其 shims
eval "$(mise activate zsh)"
EOF
    fi
    cat <<'EOF'
eval "$(starship init zsh)"
eval "$(zoxide init zsh)"
EOF
}

bash_init_content() {
    cat <<'EOF'
# bootup 管理的 bash 配置（由 ~/.bashrc 引入）
export PATH="$HOME/.local/bin:$PATH"
EOF
    if [ "$PKG" = "brew" ]; then
        if [ -n "${BREW_BIN:-}" ]; then
            printf 'eval "$(%s shellenv)"\n' "$BREW_BIN"
        fi
    else
        cat <<'EOF'
# mise 必须最先加载，后续 starship / zoxide 依赖其 shims
eval "$(mise activate bash)"
EOF
    fi
    cat <<'EOF'
eval "$(starship init bash)"
eval "$(zoxide init bash)"
EOF
}

# ── 5. 写入 shell 初始化配置（按所选 shell 分支）───────────────
if [ "$SKIP_SHELL" -eq 1 ]; then
    log "跳过 shell 配置 (--skip-shell)"
else
log "写入 $SELECTED_SHELL 初始化配置"

case "$SELECTED_SHELL" in
    fish)
        install_file "$RESOURCES/fish/config.fish" "$HOME/.config/fish/config.fish"
        for f in "$RESOURCES"/fish/conf.d/*.fish; do
            [ -f "$f" ] || continue
            install_file "$f" "$HOME/.config/fish/conf.d/$(basename "$f")"
        done
        ;;
    zsh)
        ZSH_CONFIG="$HOME/.config/bootup/init.zsh"
        ZSH_CONTENT=$(zsh_init_content)
        write_config_file "$ZSH_CONTENT" "$ZSH_CONFIG"
        ensure_source_line "$HOME/.zshrc" "source $ZSH_CONFIG"
        ;;
    bash)
        BASH_CONFIG="$HOME/.config/bootup/init.bash"
        BASH_CONTENT=$(bash_init_content)
        write_config_file "$BASH_CONTENT" "$BASH_CONFIG"
        ensure_source_line "$HOME/.bashrc" "source $BASH_CONFIG"
        ;;
esac
fi

# starship.toml 是 shell 无关的，任何选择都写入
if [ -f "$RESOURCES/starship.toml" ]; then
    install_file "$RESOURCES/starship.toml" "$HOME/.config/starship.toml"
fi

# ── 6. 切换默认 shell 为所选 shell ─────────────────────────────
if [ "$SKIP_SHELL" -eq 0 ]; then
    case "$SELECTED_SHELL" in
        fish)
            if [ "$PKG" = "brew" ]; then
                TARGET_SHELL_BIN=$(command -v fish 2>/dev/null || true)
                if [ -z "$TARGET_SHELL_BIN" ] && [ -x /opt/homebrew/bin/fish ]; then
                    TARGET_SHELL_BIN=/opt/homebrew/bin/fish
                fi
                if [ -z "$TARGET_SHELL_BIN" ] && [ -x /usr/local/bin/fish ]; then
                    TARGET_SHELL_BIN=/usr/local/bin/fish
                fi
            else
                TARGET_SHELL_BIN=$(mise which fish 2>/dev/null || true)
                if [ -z "$TARGET_SHELL_BIN" ] || [ ! -x "$TARGET_SHELL_BIN" ]; then
                    TARGET_SHELL_BIN=$(command -v fish 2>/dev/null || true)
                fi
            fi
            ;;
        zsh)  TARGET_SHELL_BIN="$ZSH_BIN" ;;
        bash) TARGET_SHELL_BIN="$BASH_BIN" ;;
    esac

    if [ -n "${TARGET_SHELL_BIN:-}" ] && [ -x "$TARGET_SHELL_BIN" ]; then
        log "默认 shell -> $TARGET_SHELL_BIN"
        if [ "$DRY_RUN" -eq 0 ]; then
            if ! grep -qxF "$TARGET_SHELL_BIN" /etc/shells 2>/dev/null; then
                printf '%s\n' "$TARGET_SHELL_BIN" | sudo_run tee -a /etc/shells >/dev/null
            fi
            if [ "$SELECTED_SHELL" = "fish" ] && [ "$OS" != "macos" ] && [ -d /usr/local/bin ]; then
                sudo_run ln -sf "$TARGET_SHELL_BIN" /usr/local/bin/fish
                ok "软链: /usr/local/bin/fish -> $TARGET_SHELL_BIN"
            fi
            if [ "${SHELL:-}" != "$TARGET_SHELL_BIN" ]; then
                if command -v chsh >/dev/null 2>&1; then
                    warn "chsh 可能需要输入密码"
                    chsh -s "$TARGET_SHELL_BIN"
                else
                    warn "缺少 chsh，跳过默认 shell 切换（可手动 chsh -s $TARGET_SHELL_BIN）"
                fi
            fi
        else
            printf '[dry-run] 写入 /etc/shells 并 chsh -s %s\n' "$TARGET_SHELL_BIN"
        fi
    else
        warn "找不到 $SELECTED_SHELL 的可执行文件，跳过默认 shell 切换"
    fi
fi

# ── 7. LazyVim ─────────────────────────────────────────────────
NVIM_DIR="$HOME/.config/nvim"

# 用 tarball 安装 starter（archive 本身不含 .git，无需 git）
install_lazyvim_starter() {
    url="https://github.com/LazyVim/starter/archive/refs/heads/main.tar.gz"
    tmp=$(mktemp -d)
    if ! curl -fsSL --max-time 60 "$url" -o "$tmp/starter.tar.gz" 2>/dev/null; then
        rm -rf "$tmp"
        warn "LazyVim starter 下载失败，跳过"
        return 1
    fi
    if ! tar -xzf "$tmp/starter.tar.gz" -C "$tmp" >/dev/null 2>&1; then
        rm -rf "$tmp"
        warn "LazyVim starter 解压失败，跳过"
        return 1
    fi
    extracted=$(find "$tmp" -mindepth 1 -maxdepth 1 -type d -name 'starter-*' | head -1)
    if [ -z "$extracted" ]; then
        rm -rf "$tmp"
        warn "LazyVim starter 目录结构异常，跳过"
        return 1
    fi
    mkdir -p "$NVIM_DIR"
    cp -R "$extracted/." "$NVIM_DIR/"
    rm -rf "$tmp"
    ok "LazyVim starter 已安装（tarball，无 .git）"
}

# starter 的 .git 会被删掉，所以用 init.lua + lua/config/lazy.lua 判断"已安装"
if [ -f "$NVIM_DIR/init.lua" ] && [ -f "$NVIM_DIR/lua/config/lazy.lua" ]; then
    ok "LazyVim starter 已存在，跳过"
elif [ -d "$NVIM_DIR/.git" ]; then
    ok "LazyVim starter 已存在，跳过"
elif [ -d "$NVIM_DIR" ]; then
    log "备份已有 nvim 配置 -> $NVIM_DIR.bak.*"
    if [ "$DRY_RUN" -eq 0 ]; then
        mv "$NVIM_DIR" "$NVIM_DIR.bak.$(date +%s)"
    fi
    if [ "$DRY_RUN" -eq 0 ]; then install_lazyvim_starter; fi
elif [ "$DRY_RUN" -eq 1 ]; then
    printf '[dry-run] 下载 LazyVim starter tarball -> %s\n' "$NVIM_DIR"
else
    install_lazyvim_starter
fi

check_update
log "完成。重新登录 shell 后生效。"
