# bootup

一条命令把新的 Linux / macOS 设备带到可用的开发环境。**纯 Shell，无 Go 依赖。**

> 仓库默认分支为 `shell-only`（Gitee / GitHub 一致）；`main` 保留为后续 Go CLI 的备份分支。

- 包管理：Linux 用 [mise](https://mise.jdx.dev)，macOS 用 [Homebrew](https://brew.sh)
- 脚本负责：Nerd Font、shell 初始化配置、默认 shell、LazyVim starter

## 快速开始

GitHub（默认源）：

```bash
curl -fsSL https://github.com/Tao31415/bootup/raw/shell-only/bootup.sh | bash
```

Gitee（国内加速，显式指定资源源）：

```bash
curl -fsSL https://gitee.com/tao2333/bootup/raw/shell-only/bootup.sh | BOOTUP_REPO=https://gitee.com/tao2333/bootup bash
```

> 必须用 `bash`（`curl ... | sh` 在 Linux 上会因 dash 不支持 `pipefail` 而失败）。
> Gitee 版脚本是从 GitHub 镜像过来的，默认资源源仍是 GitHub；要国内下载需加 `BOOTUP_REPO`。
> macOS 上同样的命令即可，包管理器会自动选 Homebrew（不安装 mise）。

管道执行时脚本身旁没有 `resources/`，会自动自举到 `~/.local/share/bootup`（可用 `BOOTUP_HOME` 覆盖），下载顺序：

1. 对应源 Release 里的 `resources.tar.gz`（体积最小）
2. 仓库 archive tarball

**全程不依赖 git** —— 不需要假设新机器已安装 git；LazyVim starter 也走 tarball 而非 `git clone`。
已有资源时直接复用，不会重复下载。

## 工具选择

启动后会先展示一张 **已安装 ✓ / 待安装** 清单（按当前 PATH 与 brew 只读判定），再弹出推荐软件多选（在默认 shell 选择之前）：

- 有 `fzf` 且是交互终端：用 `fzf --multi`，`Tab` 切换、`Enter` 确认；默认核心工具已预勾选，`Ctrl-X` 可清空
- 无 `fzf`：打印编号列表，输入空格/逗号分隔的编号（支持 `1-3` 范围）、`all`、`none`；回车采用默认选择
- 非交互（`curl ... | bash` / CI / `--dry-run`）：不弹窗，采用默认选择；`--no-tools` 可显式跳过

预选的默认工具为 12 项（见下表）。完整目录、mise/brew 映射与中文简述见 [`docs/install.md`](docs/install.md) §1。

## 默认 shell

运行时会询问选择（非交互环境默认 fish）：

```
1) fish   （由当前包管理器提供：Linux = mise，macOS = Homebrew）
2) zsh    （仅系统已安装时显示）
3) bash   （仅系统已安装时显示）
```

本工具**不安装 zsh / bash**。不同选择会写不同配置：

| 选择 | 写入内容 |
|---|---|
| fish | `~/.config/fish/config.fish` + `conf.d/{00-mise,00-brew,starship,zoxide}.fish` |
| zsh | `~/.config/bootup/init.zsh`，并在 `~/.zshrc` 追加 `source` 行 |
| bash | `~/.config/bootup/init.bash`，并在 `~/.bashrc` 追加 `source` 行 |

zsh/bash 配置按包管理器生成：mise 写 `mise activate`，Homebrew 写 `brew shellenv`。
fish 在 Linux 上还会创建 `/usr/local/bin/fish` 软链；两个平台都会写入 `/etc/shells` 并执行 `chsh`。

## 常用参数

```bash
bash bootup.sh --dry-run                  # 预览全部变更
bash bootup.sh --doctor                   # 只读自检
bash bootup.sh --shell fish|zsh|bash      # 跳过交互
bash bootup.sh --config-only              # 跳过工具安装
bash bootup.sh --skip-font                # 不装字体
bash bootup.sh --skip-shell               # 不改 shell 配置
bash bootup.sh --install-brew             # macOS: brew 缺失时执行官方安装脚本
bash bootup.sh --package-manager brew|mise # 覆盖自动选择的包管理器
bash bootup.sh --tools neovim,fish,obs   # 指定工具 id（逗号分隔）
bash bootup.sh --all-tools               # 选择全部工具
bash bootup.sh --no-tools                # 不安装任何工具
bash bootup.sh --use-ustc-mirror         # Linux: apt/dnf 源切到 USTC（实验性，默认关闭）
bash bootup.sh --completion fish|zsh|bash # 生成补全脚本
bash bootup.sh --version                  # 版本与项目信息
bash bootup.sh --help                     # 完整帮助
```

环境变量：`BOOTUP_SHELL`（指定 shell）、`BOOTUP_HOME`（自举目录）、`BOOTUP_REPO`（覆盖自举源）、`BOOTUP_PKG`（`brew` / `mise`）、`BOOTUP_TOOLS`（工具 id，逗号分隔）、`BOOTUP_USE_USTC_MIRROR=1`（开启 USTC 镜像切换）。命令行工具参数优先于对应的环境变量。

## 系统工具链与镜像源

- **最小系统工具链是必选前置**：`curl`、`unzip`、`tar`、`git`、`make` 与任一 C 编译器（`cc`/`gcc`/`clang`）。已存在则跳过；Linux 缺失时用系统包管理器补装：Ubuntu 装 `build-essential`，Fedora 用 dnf5 的 `dnf install @c-development`（不是 `groupinstall "Development Tools"`）。
- macOS 只检测 Xcode CLT（`xcode-select -p`）；缺失时提示先运行 `xcode-select --install`，不会自动弹窗或跑 `softwareupdate`。CLT 提供 clang/make/git/旧版 clangd；`cmake`、真 GNU gcc/g++、新版 clangd 不在其中，保持可选。
- `--use-ustc-mirror`（实验性，默认关闭，仅 Linux）：Ubuntu 把 `archive.ubuntu.com` / `ports.ubuntu.com` / `deb.debian.org` 换成 HTTPS USTC，**security 源保持官方**；Fedora 写 `/etc/dnf/repos.override.d/99-ustc.repo`。覆盖前备份 `.bak.<时间戳>`，已有 USTC 源则幂等跳过。`--dry-run` 只打印、不写文件。
- 职责边界：编译器、libc 头文件、git/curl 必须与系统库对齐，**不交给 mise/brew**；mise 只管 `CATALOG` 里那些自包含工具（其中只有 `cmake` 适合 mise）。

## macOS 说明

- 自动探测 `brew`、`/opt/homebrew/bin/brew`（Apple Silicon）、`/usr/local/bin/brew`（Intel）；找到后注入当前 PATH，不改动系统配置文件。
- **brew 缺失时默认只提示并跳过工具安装**，不会自作主张安装 Homebrew；需要时显式加 `--install-brew`（非交互执行官方脚本）。
- 工具映射集中在 `bootup.sh` 的 `CATALOG`，macOS 用 brew 目标安装；GUI cask 仅在 macOS 可选，Linux 上告警跳过；无 mise spec 的工具同样在 Linux 告警跳过。
- **不单独安装 tree-sitter CLI**：Homebrew 的 `tree-sitter` 是库 formula，neovim 会把它作为依赖装上，LazyVim 无需 CLI；`--doctor` 也不检查它。
- 已存在的工具按二进制名（cask 用 `brew list --cask`）检测并跳过，不会重复安装。
- 字体安装到 `~/Library/Fonts`，macOS 无需刷新字体缓存。
- `--doctor` 在 macOS 上检查 brew 与工具、fish 的 `00-brew.fish`、字体目录、登录 shell（用 `dscl` 替代 Linux 的 `getent`）。

## 预选的核心工具

neovim · starship · gh · btop · zoxide · fd · fastfetch · fish · git · fzf · tailscale · mole

其中 `mole` 是 macOS 专用的硬盘清理/卸载工具，Linux 上会告警跳过；其余 11 项两端通用。
`git` 由前置工具链阶段保证（macOS 来自 CLT / brew，Linux 来自 apt/dnf）—— 它也是 LazyVim 的前置依赖。
`lazygit` / `ripgrep` / `opencode` 已移到可选列表。完整目录见 [`docs/install.md`](docs/install.md) §1。

## Release 打包

两个平台都在 push 到 `shell-only` 后维护滚动 release，提供：

- `resources.tar.gz` — 仅配置文件 + Nerd Font，供自举下载
- `bootup-shell.tar.gz` — 脚本 + 资源一起打包

```bash
# GitHub
curl -fsSL https://github.com/Tao31415/bootup/releases/latest/download/resources.tar.gz
# Gitee（tag 形式，Gitee 不支持 latest/download 短链）
curl -fsSL https://gitee.com/tao2333/bootup/releases/download/shell-latest/resources.tar.gz
```

## 文档

- [`docs/install.md`](docs/install.md) — 工具清单、手动安装方式与配置落点
- [`docs/TOOLCHAIN.md`](docs/TOOLCHAIN.md) — 设计取舍与平台实测记录

## 版本

版本号是 `bootup.sh` 顶部的 `BOOTUP_VERSION`（当前 `0.3.0`），用 `--version` 查看。
发布时手动按语义化版本递增：修复用 `0.1.x`，新功能用 `0.x.0`。
脚本每天最多检查一次远端同名分支的版本号并提示更新。

## License

[MIT](LICENSE)
