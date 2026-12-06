#!/usr/bin/env bash
# bootup.sh —— 简化版引导脚本（纯 Shell）
#
# 职责划分：
#   包的获取与版本管理 —— 全部交给 mise（Linux 不再用 apt/dnf 装工具）
#   软件配置           —— 本脚本负责（默认 shell、fish conf.d、字体、LazyVim）
#
# 用法：
#   bash bootup.sh                 # 全流程
#   bash bootup.sh --dry-run       # 只打印将要执行的动作
#   bash bootup.sh --config-only   # 跳过工具安装，只做配置
#   bash bootup.sh --skip-font     # 不安装 Nerd Font
#   bash bootup.sh --skip-shell    # 不改默认 shell
#
# 兼容 macOS 自带 bash 3.2：不用关联数组 / ${v^^} / mapfile。
set -euo pipefail

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
RESOURCES="$SCRIPT_DIR/resources"

DRY_RUN=0
CONFIG_ONLY=0
SKIP_FONT=0
SKIP_SHELL=0

for arg in "$@"; do
    case "$arg" in
        --dry-run)     DRY_RUN=1 ;;
        --config-only) CONFIG_ONLY=1 ;;
        --skip-font)   SKIP_FONT=1 ;;
        --skip-shell)  SKIP_SHELL=1 ;;
        -h|--help)
            sed -n '2,16p' "$0"
            exit 0
            ;;
        *)
            echo "bootup.sh: 未知参数: $arg" >&2
            exit 2
            ;;
    esac
done

# ── 基础工具函数 ────────────────────────────────────────────────
log()  { printf '\033[1;36m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[!]\033[0m %s\n' "$*" >&2; }
ok()   { printf '\033[1;32m[ok]\033[0m %s\n' "$*"; }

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

# 平台探测
UNAME_S=$(uname -s)
ARCH=$(uname -m)
case "$UNAME_S" in
    Darwin) OS=macos ;;
    Linux)  OS=linux ;;
    *)      OS=unknown ;;
esac
log "平台: $OS / $ARCH"

# ── 1. 前置依赖（只装引导所需，不用包管理器装工具）──────────────
log "检查前置依赖 (curl / git / unzip / chsh / cmp)"
need_apt=0
need_dnf=0
for cmd in curl git unzip chsh cmp; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        case "$OS" in
            linux)
                if command -v apt-get >/dev/null 2>&1; then need_apt=1
                elif command -v dnf >/dev/null 2>&1; then need_dnf=1
                else warn "无法确定包管理器，请手动安装: $cmd"; fi
                ;;
            *) warn "请手动安装: $cmd" ;;
        esac
    fi
done
if [ "$need_apt" -eq 1 ] && [ "$DRY_RUN" -eq 0 ]; then
    sudo_run apt-get update -qq
    sudo_run apt-get install -y -qq curl git unzip ca-certificates passwd diffutils
fi
if [ "$need_dnf" -eq 1 ] && [ "$DRY_RUN" -eq 0 ]; then
    # Fedora: chsh 在 util-linux，cmp 在 diffutils
    sudo_run dnf install -y -q curl git unzip ca-certificates util-linux diffutils
fi

# ── 2. 安装 mise ────────────────────────────────────────────────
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

# mise 非交互
export CI=1
export MISE_YES=1

# ── 3. 用 mise 安装工具 ────────────────────────────────────────
# 格式: spec|验证用二进制名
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

if [ "$CONFIG_ONLY" -eq 0 ]; then
    log "通过 mise 安装工具"
    mise_install_tools
else
    log "跳过工具安装 (--config-only / mise 不可用)"
fi

# ── 4. 安装 Nerd Font ──────────────────────────────────────────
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

# ── 5. 写入 fish 配置 ──────────────────────────────────────────
log "写入 fish 默认配置"
FISH_DIR="$HOME/.config/fish"
install_file "$RESOURCES/fish/config.fish"          "$FISH_DIR/config.fish"
for f in "$RESOURCES"/fish/conf.d/*.fish; do
    [ -f "$f" ] || continue
    install_file "$f" "$FISH_DIR/conf.d/$(basename "$f")"
done
if [ -f "$RESOURCES/starship.toml" ]; then
    install_file "$RESOURCES/starship.toml" "$HOME/.config/starship.toml"
fi

# ── 6. 切换默认 shell 为 fish ──────────────────────────────────
if [ "$SKIP_SHELL" -eq 0 ] && command -v mise >/dev/null 2>&1; then
    FISH_BIN=$(mise which fish 2>/dev/null || true)
    if [ -z "$FISH_BIN" ] || [ ! -x "$FISH_BIN" ]; then
        FISH_BIN=$(command -v fish 2>/dev/null || true)
    fi
    if [ -n "$FISH_BIN" ]; then
        log "默认 shell -> $FISH_BIN"
        if [ "$DRY_RUN" -eq 0 ]; then
            if ! grep -qxF "$FISH_BIN" /etc/shells 2>/dev/null; then
                printf '%s\n' "$FISH_BIN" | sudo_run tee -a /etc/shells >/dev/null
            fi
            # 软链到 /usr/local/bin：让 `fish` 在默认 PATH 中可直接调用
            if [ -d /usr/local/bin ]; then
                sudo_run ln -sf "$FISH_BIN" /usr/local/bin/fish
                ok "软链: /usr/local/bin/fish -> $FISH_BIN"
            else
                warn "/usr/local/bin 不存在，跳过 fish 软链"
            fi
            if [ "${SHELL:-}" != "$FISH_BIN" ]; then
                if command -v chsh >/dev/null 2>&1; then
                    warn "chsh 可能需要输入密码"
                    chsh -s "$FISH_BIN"
                else
                    warn "缺少 chsh，跳过默认 shell 切换（可手动 chsh -s $FISH_BIN）"
                fi
            fi
        else
            printf '[dry-run] 写入 /etc/shells; ln -sf %s /usr/local/bin/fish; chsh -s %s\n' "$FISH_BIN" "$FISH_BIN"
        fi
    else
        warn "找不到 fish 二进制，跳过默认 shell 切换"
    fi
fi

# ── 7. LazyVim ─────────────────────────────────────────────────
NVIM_DIR="$HOME/.config/nvim"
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
    run git clone https://github.com/LazyVim/starter "$NVIM_DIR"
    run rm -rf "$NVIM_DIR/.git"
elif [ "$DRY_RUN" -eq 1 ]; then
    printf '[dry-run] git clone LazyVim/starter %s; rm -rf %s/.git\n' "$NVIM_DIR" "$NVIM_DIR"
else
    run git clone https://github.com/LazyVim/starter "$NVIM_DIR"
    run rm -rf "$NVIM_DIR/.git"
fi

log "完成。重新登录 shell 后生效。"
