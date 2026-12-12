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
#   bash bootup.sh --tools id,id,...        # 指定要安装的工具（逗号分隔的 id）
#   bash bootup.sh --all-tools              # 安装清单里的全部工具
#   bash bootup.sh --no-tools               # 不安装任何工具
#   bash bootup.sh --use-ustc-mirror        # Linux: apt/dnf 源切到 USTC（实验性，默认关闭）
#   bash bootup.sh --doctor                 # 只读自检，报告环境状态
#   bash bootup.sh --completion fish|zsh|bash  # 输出 shell 补全脚本
#   bash bootup.sh --version | --about      # 版本与项目信息
#
# 也可用环境变量 BOOTUP_SHELL 指定 shell、BOOTUP_TOOLS 指定工具、BOOTUP_USE_USTC_MIRROR=1 开启镜像切换。
# 兼容 macOS 自带 bash 3.2：不用关联数组 / ${v^^} / mapfile。
set -euo pipefail

BOOTUP_VERSION="0.3.0"
# 发行版内置默认源；管道执行时用它，可用 BOOTUP_REPO 覆盖（不依赖 git）
BOOTUP_REPO_DEFAULT="https://github.com/Tao31415/bootup"
BOOTUP_REPO="${BOOTUP_REPO:-}"
BOOTUP_ISSUES=""
BOOTUP_ARCHIVE_URL=""
BOOTUP_RESOURCES_URL=""

# 推荐软件目录（唯一真相源）。格式：
#   id|中文简述|mise_spec|brew_target|验证二进制|平台(cli/mac/cask)|默认(1/0)
# '-' 表示无对应项。mac = 仅 macOS 的 CLI；cask = 仅 macOS 的 GUI；无 mise spec 的 CLI 在 Linux 告警跳过。
CATALOG='
# id|简述|mise spec|brew 目标|二进制|平台|默认
# --- 预选的核心工具（默认=1，doctor 基准）---
neovim|现代重构版 Vim 编辑器（LazyVim 宿主）|neovim@latest|neovim|nvim|cli|1
starship|跨 shell 的极简可定制提示符|starship@latest|starship|starship|cli|1
gh|GitHub 官方命令行工具|gh@latest|gh|gh|cli|1
btop|终端系统资源监视器|btop@latest|btop|btop|cli|1
zoxide|更聪明的 cd（按访问频次跳目录）|zoxide@latest|zoxide|zoxide|cli|1
fd|简单快速的 find 替代品|fd@latest|fd|fd|cli|1
fastfetch|快速的系统信息查询与展示|fastfetch@latest|fastfetch|fastfetch|cli|1
fish|友好易用的交互式 shell|aqua:fish-shell/fish-shell@latest|fish|fish|cli|1
git|分布式版本控制（LazyVim 必需；Linux 走系统包管理器）|-|git|git|cli|1
fzf|通用命令行模糊查找器|fzf@latest|fzf|fzf|cli|1
tailscale|WireGuard 零配置组网 VPN|tailscale@latest|tailscale|tailscale|cli|1
mole|Mac 深度清理/卸载/监测工具|-|mole|mo|mac|1
# --- 可选 CLI（默认=0）---
lazygit|终端 Git 图形化 TUI|lazygit@latest|lazygit|lazygit|cli|0
ripgrep|高速递归文本搜索|ripgrep@latest|ripgrep|rg|cli|0
opencode|终端 AI 编程代理|github:anomalyco/opencode@latest|anomalyco/tap/opencode-v2|opencode|cli|0
bat|带语法高亮和 Git 标记的 cat|bat@latest|bat|bat|cli|0
cmake|跨平台 C/C++ 构建系统生成器|cmake@latest|cmake|cmake|cli|0
ffmpeg|音视频录制转换与流处理套件|ffmpeg@latest|ffmpeg|ffmpeg|cli|0
glow|终端 Markdown 阅读与渲染器|glow@latest|glow|glow|cli|0
hugo|快速静态网站生成器|hugo@latest|hugo|hugo|cli|0
mkcert|本地生成受信任的 HTTPS 开发证书|mkcert@latest|mkcert|mkcert|cli|0
ninja|小巧高速的构建系统|ninja@latest|ninja|ninja|cli|0
revive|Go 代码 linter|revive@latest|revive|revive|cli|0
yazi|极快的终端文件管理器|yazi@latest|yazi|yazi|cli|0
gcc|GNU C/C++ 编译器|-|gcc|gcc|cli|0
qemu|通用机器与虚拟化模拟器|-|qemu|qemu|cli|0
tree|树形列出目录内容|-|tree|tree|cli|0
wget|非交互式网络下载工具|-|wget|wget|cli|0
glowm|终端渲染 Mermaid 的 Markdown 阅读器|-|atani/tap/glowm|-|cli|0
# --- GUI cask：仅 macOS ---
cc-switch|一键切换 AI 编程工具 API 配置|-|cc-switch|-|cask|0
discord|语音视频文字聊天|-|discord|-|cask|0
distroav|OBS 的 NDI 收发插件|-|distroav/tap/distroav|-|cask|0
iina|macOS 原生视频播放器|-|iina|-|cask|0
kiri|轻量 Docker 容器运行时|-|kiri|-|cask|0
libndi|NDI 网络视频运行库|-|libndi|-|cask|0
localsend|局域网跨平台传文件|-|localsend|-|cask|0
obs|开源直播推流与录屏|-|obs|-|cask|0
obsidian|本地 Markdown 双向链接笔记|-|obsidian|-|cask|0
stats|菜单栏系统资源监控|-|stats|-|cask|0
the-unarchiver|多格式解压工具|-|the-unarchiver|-|cask|0
'

id_in_selection() {
    case "$2" in *" $1 "*) return 0 ;; *) return 1 ;; esac
}

pad_ids() {
    _out=" "
    for _x in $1; do
        id_in_selection "$_x" "$_out" || _out="$_out$_x "
    done
    printf '%s' "$_out"
}

catalog_gate() {
    case "$3" in
        ALL)     return 0 ;;
        DEFAULT) [ "$2" = 1 ] ;;
        *)       id_in_selection "$1" "$3" ;;
    esac
}

catalog_has_id() {
    while IFS='|' read -r c_id c_label c_mise c_brew c_bin c_plat c_def || [ -n "$c_id" ]; do
        case "$c_id" in ''|\#*) continue ;; esac
        [ "$c_id" = "$1" ] && return 0
    done <<EOF
$CATALOG
EOF
    return 1
}

# $1=mise|brew, $2=gate(ALL/DEFAULT/" id ")；brew 输出第三字段为 cli/cask
catalog_emit() {
    _mode=$1; _gate=$2
    while IFS='|' read -r c_id c_label c_mise c_brew c_bin c_plat c_def || [ -n "$c_id" ]; do
        case "$c_id" in ''|\#*) continue ;; esac
        catalog_gate "$c_id" "$c_def" "$_gate" || continue
        if [ "$_mode" = mise ]; then
            [ "$c_plat" = cli ] && [ "$c_mise" != "-" ] || continue
            printf '%s|%s\n' "$c_mise" "$c_bin"
        else
            [ "$c_brew" != "-" ] || continue
            printf '%s|%s|%s\n' "$c_brew" "$c_bin" "$c_plat"
        fi
    done <<EOF
$CATALOG
EOF
}

catalog_ids() {
    _out=" "
    while IFS='|' read -r c_id c_label c_mise c_brew c_bin c_plat c_def || [ -n "$c_id" ]; do
        case "$c_id" in ''|\#*) continue ;; esac
        catalog_gate "$c_id" "$c_def" "$1" && _out="$_out$c_id "
    done <<EOF
$CATALOG
EOF
    printf '%s' "$_out"
}

# doctor 只检查默认核心工具，避免可选软件造成大量失败噪音
TOOLS=$(catalog_emit mise DEFAULT)
TOOLS_BREW=$(catalog_emit brew DEFAULT)

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
RESOURCES="$SCRIPT_DIR/resources"
STATE_DIR="$HOME/.local/state/bootup"

DRY_RUN=0
CONFIG_ONLY=0
SKIP_FONT=0
SKIP_SHELL=0
INSTALL_BREW=0
TOOLS_SKIP=0
TOOLS_NONE=0
NEED_GIT=0
TOOLS_OPT=""
TOOLS_MODE=""
TOOLS_EXPLICIT=0
SELECTED_IDS=""
SEL_TOOLS=""
SEL_TOOLS_BREW=""
DEFAULT_IDS=""
ALL_IDS=""
PKG_OPT=""
BREW_BIN=""
SHELL_OPT=""
MODE="run"        # run | doctor
COMPLETION_SHELL=""
EASTER_EGG=0
USE_USTC=0
APT_MIRROR_CHANGED=0
if [ "${BOOTUP_USE_USTC_MIRROR:-0}" = 1 ]; then USE_USTC=1; fi
CLT_OK=0
TOOLCHAIN_SKIP=0

while [ "$#" -gt 0 ]; do
    case "$1" in
        --dry-run)     DRY_RUN=1 ;;
        --config-only) CONFIG_ONLY=1 ;;
        --skip-font)   SKIP_FONT=1 ;;
        --skip-shell)  SKIP_SHELL=1 ;;
        --install-brew) INSTALL_BREW=1 ;;
        --use-ustc-mirror) USE_USTC=1 ;;
        --tools)
            shift
            TOOLS_OPT="${1:-}"
            TOOLS_MODE=list
            TOOLS_EXPLICIT=1
            ;;
        --tools=*)
            TOOLS_OPT="${1#--tools=}"
            TOOLS_MODE=list
            TOOLS_EXPLICIT=1
            ;;
        --all-tools)  TOOLS_MODE=all;  TOOLS_EXPLICIT=1 ;;
        --no-tools)   TOOLS_MODE=none; TOOLS_EXPLICIT=1 ;;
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
  bash bootup.sh --tools id,id,...           # 指定工具 id（逗号分隔）
  bash bootup.sh --all-tools                 # 选择全部工具
  bash bootup.sh --no-tools                  # 不安装任何工具
  bash bootup.sh --use-ustc-mirror           # Linux: apt/dnf 源切到 USTC（实验性，默认关闭）
  bash bootup.sh --doctor                    # 只读自检，报告环境状态
  bash bootup.sh --completion fish|zsh|bash  # 输出 shell 补全脚本
  bash bootup.sh --version | --about         # 版本与项目信息
  bash bootup.sh --easter-egg                # 彩蛋横幅

环境变量:
  BOOTUP_SHELL  指定默认 shell（优先级低于 --shell）
  BOOTUP_HOME   自举时仓库落地目录（默认 ~/.local/share/bootup）
  BOOTUP_PKG    覆盖包管理器（brew|mise，优先级低于 --package-manager）
  BOOTUP_TOOLS  指定工具 id（逗号分隔，优先级低于 --tools/--all-tools/--no-tools）
  BOOTUP_USE_USTC_MIRROR  设为 1 启用 apt/dnf 的 USTC 镜像切换（实验性，仅 Linux）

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
complete -c bootup -l use-ustc-mirror -d 'Linux: apt/dnf 源切到 USTC（实验性）'
complete -c bootup -l package-manager -r -a 'brew mise' -d '覆盖包管理器'
complete -c bootup -l tools -r -d '指定工具 id（逗号分隔）'
complete -c bootup -l all-tools -d '选择全部工具'
complete -c bootup -l no-tools -d '不安装任何工具'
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
  '--use-ustc-mirror[Linux: apt/dnf 源切到 USTC（实验性）]' \
  '--package-manager=[覆盖包管理器]:pkg:(brew mise)' \
  '--tools=[指定工具 id（逗号分隔）]:ids:' \
  '--all-tools[选择全部工具]' \
  '--no-tools[不安装任何工具]' \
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
  COMPREPLY=( $(compgen -W '--dry-run --config-only --skip-font --skip-shell --install-brew --use-ustc-mirror --package-manager --tools --all-tools --no-tools --doctor --version --help --completion --shell' -- "$cur") )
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
      · 选择要安装的工具（fzf 多选，默认预选核心工具）
      · 通过 $PKG_LABEL 安装所选工具（nvim / starship / zoxide / lazygit / fastfetch ...）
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

# ── 系统工具链与可选镜像源 ─────────────────────────────────────
# 纯读取 /etc/os-release，输出 ID|VERSION_ID|VERSION_CODENAME
detect_distro() {
    _osr=${1:-/etc/os-release}
    _id=""; _vid=""; _cod=""
    if [ -f "$_osr" ]; then
        _id=$(sed -n 's/^ID=//p' "$_osr" | head -1 | tr -d '"')
        _vid=$(sed -n 's/^VERSION_ID=//p' "$_osr" | head -1 | tr -d '"')
        _cod=$(sed -n 's/^VERSION_CODENAME=//p' "$_osr" | head -1 | tr -d '"')
    fi
    printf '%s|%s|%s\n' "$_id" "$_vid" "$_cod"
}

# macOS：只检测 Xcode CLT，缺失时提示，不自动弹窗或跑 softwareupdate
check_clt() {
    if [ "$OS" != macos ]; then return 0; fi
    _clt=$(xcode-select -p 2>/dev/null || true)
    if [ -n "$_clt" ] && [ -d "$_clt" ]; then
        CLT_OK=1
        ok "Xcode CLT: $_clt"
        return 0
    fi
    CLT_OK=0
    warn "未检测到 Xcode Command Line Tools，请先运行 xcode-select --install 并在弹窗中完成安装"
    return 1
}

# Linux 最小系统工具链：curl/unzip/tar/git/make + 任意 C 编译器
ensure_toolchain() {
    if [ "$DRY_RUN" -eq 1 ]; then
        printf '[dry-run] 检查系统工具链 (curl/unzip/tar/git/make/C 编译器)\n'
        return 0
    fi
    if [ "$OS" = macos ]; then
        check_clt || true
        return 0
    fi
    _missing=""
    for b in curl unzip tar git make; do
        command -v "$b" >/dev/null 2>&1 || _missing="$_missing $b"
    done
    _cc=0
    for c in cc gcc clang; do command -v "$c" >/dev/null 2>&1 && _cc=1; done
    if [ "$_cc" -eq 0 ]; then _missing="$_missing c-compiler"; fi
    if [ -z "$_missing" ]; then
        ok "系统工具链已就绪"
        return 0
    fi
    log "安装系统工具链:$_missing"
    _distro=$(detect_distro)
    IFS='|' read -r _id _vid _cod <<EOF
$_distro
EOF
    case "$_id" in
        ubuntu|debian)
            sudo_run apt-get update -qq
            sudo_run apt-get install -y -qq build-essential git curl unzip ca-certificates ;;
        fedora)
            sudo_run dnf install -y -q @c-development git curl unzip ca-certificates ;;
        *)
            warn "未知发行版 ${_id}，无法自动安装工具链，请手动安装:$_missing" ;;
    esac
}

# 只读报告镜像状态：apt|ustc|default|none 与 dnf|ustc|none
mirror_status() {
    _root=${1:-}
    _apt=none; _dnf=none
    for _f in "$_root"/etc/apt/sources.list "$_root"/etc/apt/sources.list.d/*.list "$_root"/etc/apt/sources.list.d/*.sources; do
        [ -f "$_f" ] || continue
        _apt=default
        if grep -q 'mirrors\.ustc\.edu\.cn' "$_f"; then _apt=ustc; fi
    done
    if [ -f "$_root/etc/dnf/repos.override.d/99-ustc.repo" ]; then _dnf=ustc; fi
    printf 'apt|%s\ndnf|%s\n' "$_apt" "$_dnf"
}

ustc_apt_rewrite() {
    _root=${1:-}
    for _f in "$_root"/etc/apt/sources.list "$_root"/etc/apt/sources.list.d/*.list "$_root"/etc/apt/sources.list.d/*.sources; do
        [ -f "$_f" ] || continue
        if [ "$DRY_RUN" -eq 1 ]; then
            printf '[dry-run] 重写 apt 源为 USTC: %s\n' "$_f"
            continue
        fi
        _tmp=$(mktemp) || return 1
        # stanza-aware：security 源（含 ubuntu-ports 上的 security suite）保持官方
        awk '
            function rw(s) {
                gsub(/https?:\/\/archive\.ubuntu\.com\/ubuntu/, "https://mirrors.ustc.edu.cn/ubuntu", s)
                gsub(/https?:\/\/ports\.ubuntu\.com\/ubuntu-ports/, "https://mirrors.ustc.edu.cn/ubuntu-ports", s)
                gsub(/https?:\/\/deb\.debian\.org\/debian/, "https://mirrors.ustc.edu.cn/debian", s)
                return s
            }
            /^[[:space:]]*$/ {
                if (stanza != "") { printf "%s", (security ? stanza : rw(stanza)); stanza=""; security=0 }
                print; next
            }
            /^deb(-src)?[ \t]/ {
                if ($0 ~ /-security/) print; else print rw($0)
                next
            }
            /^Suites:.*-security/ { security=1 }
            { stanza = stanza $0 "\n" }
            END { if (stanza != "") printf "%s", (security ? stanza : rw(stanza)) }
        ' "$_f" > "$_tmp"
        if cmp -s "$_tmp" "$_f"; then
            rm -f "$_tmp"
            ok "USTC 源已是最新: $_f"
            continue
        fi
        sudo_run cp -f "$_f" "$_f.bak.$(date +%s)"
        sudo_run cp -f "$_tmp" "$_f"
        rm -f "$_tmp"
        ok "USTC 源已写入: $_f"
        APT_MIRROR_CHANGED=1
    done
}

ustc_dnf_override() {
    _root=${1:-}
    _dst="$_root/etc/dnf/repos.override.d/99-ustc.repo"
    # 单引号保证 $releasever / $basearch 原样落盘
    _content='[fedora]
baseurl=https://mirrors.ustc.edu.cn/fedora/releases/$releasever/Everything/$basearch/os/
metalink=

[updates]
baseurl=https://mirrors.ustc.edu.cn/fedora/updates/$releasever/Everything/$basearch/
metalink='
    if [ "$DRY_RUN" -eq 1 ]; then
        printf '[dry-run] mkdir -p %s\n' "$(dirname "$_dst")"
        printf '[dry-run] cp <99-ustc.repo> %s\n' "$_dst"
        return 0
    fi
    _tmp=$(mktemp) || return 1
    printf '%s\n' "$_content" > "$_tmp"
    sudo_run mkdir -p "$(dirname "$_dst")"
    if [ -f "$_dst" ]; then
        if cmp -s "$_tmp" "$_dst"; then
            rm -f "$_tmp"
            ok "USTC override 已是最新"
            return 0
        fi
        sudo_run cp -f "$_dst" "$_dst.bak.$(date +%s)"
    fi
    sudo_run cp -f "$_tmp" "$_dst"
    rm -f "$_tmp"
    ok "USTC override 已写入: $_dst"
}

use_ustc_mirror() {
    _root=${1:-}
    _distro=$(detect_distro)
    IFS='|' read -r _id _vid _cod <<EOF
$_distro
EOF
    log "USTC 镜像（实验性）: ID=$_id VER=$_vid CODENAME=$_cod"
    if command -v apt-get >/dev/null 2>&1; then
        # HTTPS 源需要 CA 证书；切换前先用官方 HTTP 源装好 ca-certificates
        if [ "$DRY_RUN" -eq 0 ] && ! dpkg-query -W -f='${Status}' ca-certificates 2>/dev/null | grep -q 'install ok installed'; then
            sudo_run apt-get update -qq
            sudo_run apt-get install -y -qq ca-certificates
        fi
        ustc_apt_rewrite "$_root"
    elif command -v dnf >/dev/null 2>&1; then
        ustc_dnf_override "$_root"
    else
        warn "未发现 apt-get/dnf，跳过 USTC 镜像"
    fi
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
    check "依赖: git" command -v git
    check "依赖: make" command -v make
    if command -v cc >/dev/null 2>&1 || command -v gcc >/dev/null 2>&1 || command -v clang >/dev/null 2>&1; then
        ok "C 编译器: 已找到"
        passed=$((passed + 1))
    else
        fail "C 编译器: 未找到"; failed=$((failed + 1))
    fi
    if [ "$DOC_OS" = macos ]; then
        if [ -n "$(xcode-select -p 2>/dev/null)" ]; then
            ok "Xcode CLT: $(xcode-select -p)"
            passed=$((passed + 1))
        else
            fail "Xcode CLT: 未安装"; failed=$((failed + 1))
        fi
    fi
    if [ "$USE_USTC" -eq 1 ] && [ "$DOC_OS" = "linux" ]; then
        log "USTC 镜像只读状态: $(mirror_status | tr '\n' ' ')"
    fi
    if [ "$DOC_PKG" = "brew" ]; then
        if command -v brew >/dev/null 2>&1; then
            ok "brew: $(brew --version 2>/dev/null | head -1)"
            passed=$((passed + 1))
            printf '%s\n' "$TOOLS_BREW" | while IFS='|' read -r formula bin kind; do
                [ -z "$formula" ] && continue
                if [ "$kind" = cask ]; then
                    if brew list --cask "$formula" >/dev/null 2>&1; then
                        ok "工具: $formula"
                    else
                        fail "工具: $formula"
                    fi
                elif [ "$bin" = "-" ]; then
                    if brew list --formula "$formula" >/dev/null 2>&1; then
                        ok "工具: $formula"
                    else
                        fail "工具: $formula"
                    fi
                elif command -v "$bin" >/dev/null 2>&1; then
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
    *) warn "未知包管理器: ${PKG}，回退到 ${PKG_DEFAULT}"; PKG="$PKG_DEFAULT" ;;
esac
if [ "$OS" = "macos" ]; then
    export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
fi
log "平台: $OS / $ARCH / shell=${SHELL:-unknown}"
log "环境: bash=$BASH_VERSION pkg=$PKG proxy=$( [ -n "${http_proxy:-}${https_proxy:-}" ] && echo yes || echo no)"

# 系统中已有的 zsh / bash（fish 始终可选，由包管理器提供）
ZSH_BIN=$(command -v zsh 2>/dev/null || true)
BASH_BIN=$(command -v bash 2>/dev/null || true)

# ── 工具多选（fzf 优先，编号回退）──────────────────────────────
# 只读判定是否已安装：CLI 看 PATH，cask 看 brew list --cask，无二进制的 formula 看 brew list --formula
tool_installed() {
    _formula=$1; _bin=$2; _plat=$3
    if [ "$_plat" = cask ]; then
        if command -v brew >/dev/null 2>&1 && brew list --cask "$_formula" >/dev/null 2>&1; then return 0; fi
        return 1
    fi
    if [ "$_bin" != "-" ] && command -v "$_bin" >/dev/null 2>&1; then return 0; fi
    if [ "$_bin" = "-" ] && command -v brew >/dev/null 2>&1 && brew list --formula "$_formula" >/dev/null 2>&1; then
        return 0
    fi
    return 1
}

add_index_to_selection() {
    if [ "$1" -lt 1 ] || [ "$1" -gt "$CAT_N" ]; then
        warn "忽略无效编号: $1"
        return 0
    fi
    _tid=${CAT_ID[$1]}
    id_in_selection "$_tid" "$_tmp_sel" || _tmp_sel="$_tmp_sel$_tid "
}

select_tools() {
    CAT_N=0
    declare -a CAT_ID CAT_LABEL CAT_PLAT CAT_DEF CAT_STAT
    _items=""
    _bind=""
    _def_count=0
    while IFS='|' read -r c_id c_label c_mise c_brew c_bin c_plat c_def || [ -n "$c_id" ]; do
        case "$c_id" in ''|\#*) continue ;; esac
        CAT_N=$((CAT_N + 1))
        CAT_ID[$CAT_N]=$c_id
        CAT_LABEL[$CAT_N]=$c_label
        CAT_PLAT[$CAT_N]=$c_plat
        CAT_DEF[$CAT_N]=$c_def
        _mark=""
        if [ "$c_def" = 1 ]; then _mark="[*]"; _def_count=$((_def_count + 1)); fi
        _plat=""
        if [ "$c_plat" = cask ] || [ "$c_plat" = mac ]; then _plat=" [仅 macOS]"; fi
        if tool_installed "$c_brew" "$c_bin" "$c_plat"; then
            CAT_STAT[$CAT_N]=1
            _stat="[已装]"
        else
            CAT_STAT[$CAT_N]=0
            _stat="[待装]"
        fi
        _items="$_items$c_id"$'\t'"$_mark $_stat $c_label$_plat"$'\n'
        if [ "$c_def" = 1 ]; then
            [ -n "$_bind" ] && _bind="$_bind,"
            _bind="$_bind$CAT_N,toggle"
        fi
    done <<EOF
$CATALOG
EOF

    # 非交互不展示状态清单、不弹选择
    if [ ! -t 0 ]; then printf '%s' "$DEFAULT_IDS"; return 0; fi

    # 多选弹窗前先展示已安装 / 待安装清单（只读判定）
    printf '\n已安装 ✓ / 待安装 · （按当前 PATH 与 brew 判定）：\n' >&2
    _i=1
    while [ "$_i" -le "$CAT_N" ]; do
        _stat="·"; if [ "${CAT_STAT[$_i]}" = 1 ]; then _stat="✓"; fi
        _plat=""; if [ "${CAT_PLAT[$_i]}" = cask ] || [ "${CAT_PLAT[$_i]}" = mac ]; then _plat=" [仅 macOS]"; fi
        printf '  %s %-18s %s%s\n' "$_stat" "${CAT_ID[$_i]}" "${CAT_LABEL[$_i]}" "$_plat" >&2
        _i=$((_i + 1))
    done
    printf '\n' >&2

    # fzf 多选：start 绑定逐条 toggle 实现真实预勾选；输出原行，第一列是 id
    if command -v fzf >/dev/null 2>&1 && [ -t 0 ]; then
        _fzf_out=$(printf '%s' "$_items" | fzf --multi --delimiter=$'\t' --with-nth=2.. \
            --bind "start:$_bind" --bind 'ctrl-x:clear-selection' \
            --header='Tab 切换 | Enter 确认 | Ctrl-A 全选 | Ctrl-X 清空' \
            --prompt='选择工具> ' 2>/dev/null) || _fzf_out=""
        _res=$(printf '%s\n' "$_fzf_out" | while IFS=$'\t' read -r _id _rest; do
            [ -n "$_id" ] && printf '%s ' "$_id"
        done)
        printf '%s' "${_res:- }"
        return 0
    fi

    # 无 fzf：编号输入
    printf '可选择的工具（默认预选 %s 项）：\n' "$_def_count" >&2
    _i=1
    while [ "$_i" -le "$CAT_N" ]; do
        _mark=""; if [ "${CAT_DEF[$_i]}" = 1 ]; then _mark="[*]"; fi
        _stat="·"; if [ "${CAT_STAT[$_i]}" = 1 ]; then _stat="✓"; fi
        _plat=""; if [ "${CAT_PLAT[$_i]}" = cask ] || [ "${CAT_PLAT[$_i]}" = mac ]; then _plat=" [仅 macOS]"; fi
        printf '  %2d) %-4s %s %-18s — %s%s\n' "$_i" "$_mark" "$_stat" "${CAT_ID[$_i]}" "${CAT_LABEL[$_i]}" "$_plat" >&2
        _i=$((_i + 1))
    done
    printf '输入编号（空格/逗号分隔，支持 1-3，all/none，回车=默认）: ' >&2
    IFS= read -r choice || choice=""
    choice=${choice%$'\r'}
    case "$choice" in
        "")          printf '%s' "$DEFAULT_IDS"; return 0 ;;
        all|ALL)     printf '%s' "$ALL_IDS"; return 0 ;;
        none|NONE)   printf '%s' " "; return 0 ;;
    esac
    choice=$(printf '%s' "$choice" | tr ',' ' ')
    _tmp_sel=" "
    for tok in $choice; do
        case "$tok" in
            *-*)
                _from=${tok%-*}; _to=${tok#*-}
                case "$_from$_to" in ''|*[!0-9]*) warn "忽略无效输入: $tok"; continue ;; esac
                _j=$_from
                while [ "$_j" -le "$_to" ]; do add_index_to_selection "$_j"; _j=$((_j + 1)); done
                ;;
            *)
                case "$tok" in ''|*[!0-9]*) warn "忽略无效输入: $tok"; continue ;; esac
                add_index_to_selection "$tok"
                ;;
        esac
    done
    printf '%s' "$_tmp_sel"
}

# 解析来源（命令行 > 环境变量 > 交互 > 默认），过滤平台不支持的项，生成安装清单
resolve_tool_selection() {
    DEFAULT_IDS=$(catalog_ids DEFAULT)
    ALL_IDS=$(catalog_ids ALL)
    _src=""
    if [ "$TOOLS_EXPLICIT" -eq 1 ]; then
        case "$TOOLS_MODE" in
            list) _src=$(printf '%s' "$TOOLS_OPT" | tr ',' ' ') ;;
            all)  _src="$ALL_IDS" ;;
            none) _src="" ;;
        esac
    elif [ -n "${BOOTUP_TOOLS+x}" ]; then
        _src=$(printf '%s' "$BOOTUP_TOOLS" | tr ',' ' ')
    elif [ "$DRY_RUN" -eq 0 ] && [ "$CONFIG_ONLY" -eq 0 ] && [ -t 0 ]; then
        _src=$(select_tools)
    else
        _src="$DEFAULT_IDS"
    fi
    if [ "$CONFIG_ONLY" -eq 1 ]; then _src=""; fi

    _chosen=" "
    for id in $_src; do
        if catalog_has_id "$id"; then
            _chosen=$(pad_ids "$_chosen$id ")
        else
            warn "未知工具 id: $id"
        fi
    done

    _filtered=" "
    while IFS='|' read -r c_id c_label c_mise c_brew c_bin c_plat c_def || [ -n "$c_id" ]; do
        case "$c_id" in ''|\#*) continue ;; esac
        id_in_selection "$c_id" "$_chosen" || continue
        if { [ "$c_plat" = cask ] || [ "$c_plat" = mac ]; } && [ "$OS" != macos ]; then
            warn "跳过 ${c_id}：仅 macOS 可用"
            continue
        fi
        if [ "$PKG" = mise ] && [ "$c_plat" = cli ] && [ "$c_mise" = "-" ] && [ "$c_id" != git ]; then
            warn "跳过 ${c_id}：无 mise spec"
            continue
        fi
        if [ "$PKG" = brew ] && [ "$c_brew" = "-" ]; then
            warn "跳过 ${c_id}：无 brew 目标"
            continue
        fi
        if [ "$c_id" = git ]; then NEED_GIT=1; fi
        _filtered="$_filtered$c_id "
    done <<EOF
$CATALOG
EOF

    SELECTED_IDS=$_filtered
    SEL_TOOLS=$(catalog_emit mise "$_filtered")
    SEL_TOOLS_BREW=$(catalog_emit brew "$_filtered")
    if [ -z "$(printf '%s' "$_filtered" | tr -d ' ')" ]; then TOOLS_NONE=1; else TOOLS_NONE=0; fi
    log "已选工具: $(printf '%s' "$_filtered" | sed 's/^ *//;s/ *$//')"
}

# 先选工具，再选 shell（管道 / dry-run 不弹交互，直接用默认值）
resolve_tool_selection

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
            macos) warn "缺少 ${cmd}，请用 brew install 安装" ;;
            *) warn "请手动安装: $cmd" ;;
        esac
    fi
done

# 先检测 macOS 编译工具链（只提示，不自动安装），再按开关切镜像，最后补齐 Linux 最小工具链
if [ "$OS" = "macos" ]; then check_clt || true; fi
if [ "$USE_USTC" -eq 1 ] && [ "$OS" = "linux" ]; then use_ustc_mirror; fi
ensure_toolchain

if [ "$need_apt" -eq 1 ] && [ "$DRY_RUN" -eq 0 ]; then
    sudo_run apt-get update -qq
    sudo_run apt-get install -y -qq curl unzip ca-certificates passwd diffutils
elif [ "$APT_MIRROR_CHANGED" -eq 1 ] && [ "$DRY_RUN" -eq 0 ]; then
    sudo_run apt-get update -qq
fi
if [ "$need_dnf" -eq 1 ] && [ "$DRY_RUN" -eq 0 ]; then
    # Fedora: chsh 在 util-linux，cmp 在 diffutils
    sudo_run dnf install -y -q curl unzip ca-certificates util-linux diffutils
fi

# git 没有 mise 后端：Linux 上用系统包管理器补装；macOS 由 brew 处理
ensure_git() {
    if command -v git >/dev/null 2>&1; then
        ok "git: $(git --version 2>/dev/null | head -1)"
        return 0
    fi
    [ "$NEED_GIT" -eq 1 ] || return 0
    if [ "$DRY_RUN" -eq 1 ]; then
        printf '[dry-run] 通过系统包管理器安装 git\n'
        return 0
    fi
    if command -v apt-get >/dev/null 2>&1; then
        sudo_run apt-get install -y -qq git
    elif command -v dnf >/dev/null 2>&1; then
        sudo_run dnf install -y -q git
    else
        warn "无法自动安装 git，请手动安装（LazyVim 需要 git ≥ 2.19）"
    fi
}
if [ "$OS" = "linux" ]; then ensure_git; fi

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
    if [ "$TOOLS_NONE" -eq 0 ]; then
        warn "未找到 brew，跳过工具安装；可执行官方安装脚本，或加 --install-brew"
    fi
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

# ── 3. 安装所选工具 ────────────────────────────────────────────
mise_install_tools() {
    printf '%s\n' "$SEL_TOOLS" | while IFS='|' read -r spec bin; do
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
    printf '%s\n' "$SEL_TOOLS_BREW" | while IFS='|' read -r formula bin kind; do
        [ -z "$formula" ] && continue
        if [ "$kind" = cask ]; then
            if "$BREW_BIN" list --cask "$formula" >/dev/null 2>&1; then
                ok "已安装 cask，跳过: $formula"
                continue
            fi
            log "brew install --cask $formula"
            run "$BREW_BIN" install --cask "$formula"
        else
            if [ "$bin" != "-" ] && command -v "$bin" >/dev/null 2>&1; then
                ok "已安装，跳过: $bin"
                continue
            fi
            if [ "$bin" = "-" ] && "$BREW_BIN" list --formula "$formula" >/dev/null 2>&1; then
                ok "已安装，跳过: $formula"
                continue
            fi
            log "brew install $formula"
            run "$BREW_BIN" install "$formula"
        fi
    done
}

if [ "$CONFIG_ONLY" -eq 0 ] && [ "$TOOLS_SKIP" -eq 0 ] && [ "$TOOLS_NONE" -eq 0 ]; then
    case "$PKG" in
        brew) log "通过 Homebrew 安装工具"; brew_install_tools ;;
        mise) log "通过 mise 安装工具"; mise_install_tools ;;
    esac
else
    log "跳过工具安装 (--config-only / 未选择 / 包管理器不可用)"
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
