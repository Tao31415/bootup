# bootup 设计文档

> 状态：v8 · 2026-12-12
> 目标设备：macOS ARM / Ubuntu 桌面 / Ubuntu WSL2 / Fedora 桌面 / Fedora WSL2
> 使用说明见 [README](../README.md)，工具安装细节见 [install.md](install.md)。

## 0. 目标设备矩阵

| # | 设备 | OS | 版本 | 架构 | 包管理器 | 特殊约束 |
|---|------|-----|------|------|-----------|---------|
| M1 | MacBook | macOS | 12+ | aarch64 | Homebrew `/opt/homebrew` | 唯一有 GUI/Apple 生态的平台 |
| U1 | Ubuntu 桌面 | Ubuntu | 24.04 – 26.04 | x86_64 | apt (deb822) | 代号 `noble` → `resolute` |
| U2 | Ubuntu WSL2 | Ubuntu | 24.04 – 26.04 | x86_64 | apt (deb822) | 无 GUI、无 KVM、`/run` 是 tmpfs |
| F1 | Fedora 桌面 | Fedora | 44 – 45 | x86_64 | dnf5 | 45 的 repo 路径已变更（见 §4.3） |
| F2 | Fedora WSL2 | Fedora | 44 / 45 | x86_64 | dnf5 | 需要 systemd 跑 server |

> Ubuntu 24.04（noble）为最低基线。

平台识别：

```bash
uname -s          # Darwin | Linux
. /etc/os-release # ID / VERSION_ID / VERSION_CODENAME
grep -qi microsoft /proc/version && echo wsl
uname -m          # x86_64 | aarch64
```

## 1. 设计原则

- **一条命令**：`curl … | bash` 从裸机到可用开发环境。默认分支 `shell-only` 为纯 Shell 实现；`main` 分支保留为未来 Go CLI 的备份。
- **包管理交给 mise，系统工具链交给系统**：mise 只管 `CATALOG` 里的自包含工具；编译器、libc 头文件、git/curl 这类与系统库/证书链耦合的工具必须由 apt/dnf 或 Xcode CLT 提供，不用 mise 假装管理。
- **最小系统工具链必选**：curl/unzip/tar/git/make + 任一 C 编译器；Linux 缺失时补装（Ubuntu `build-essential`，Fedora `@c-development`），macOS 只检测 CLT 并提示。
- **可选镜像加速**：`--use-ustc-mirror` 默认关闭；Ubuntu 不替换 security 源，Fedora 用 dnf 覆写文件而非 config-manager。
- **不依赖 git**：resources 自举走 Release 资源包或仓库 archive tarball；LazyVim starter 也走 tarball。
- **脚本负责配置**：Nerd Font、所选 shell 的初始化配置、默认 shell（chsh）、LazyVim starter。
- **幂等 + 可预览**：`--dry-run` 打印全部动作，`--doctor` 只读自检；配置文件写入前自动备份。
- **兼容 bash 3.2**（macOS 自带）：不用关联数组 / `${v^^}` / `mapfile`。

职责划分：

| 组件 | 职责 |
|---|---|
| mise | 工具二进制的获取、版本解析（`mise use -g <spec>`）与 PATH 管理 |
| bootup.sh | 系统工具链前置、可选镜像切换、mise/brew 安装、字体、shell 初始化配置、默认 shell、LazyVim starter |
| resources/ | fish / starship 配置文件、FiraCode Nerd Font（随 Release 分发） |

## 2. 为什么全量走 mise

### 2.1 发行版仓库的实测现状（2026-12-05）

| 工具 | Ubuntu 24.04 | Fedora 44/45 | macOS | 结论 |
|---|---|---|---|---|
| neovim | `0.9.5-6ubuntu2`（低于 LazyVim 要求的 0.11.2） | 0.12.6 | brew 0.12.7 | 24.04 必须走 tarball |
| starship | 无此包 | 主仓库无包（需 COPR） | brew 1.27.0 | 三平台三种分支 |
| lazygit | 无此包 | 有 | brew 0.67.0 | 24.04 必须走 Release |
| gh | universe `2.45.0`（落后约 2 年） | 2.104.0 | brew 2.106.1 | 建议官方 repo / binary |

若按发行版包管理器逐平台分支，需要维护 tarball / COPR / vendor repo / install.sh 多套特判。改为全部走 mise 后，这些分支整体消失，且所有平台解析到同一上游版本，"全平台同版本"成为不变量。

### 2.2 mise 后端实测（2026-12-06）

环境：Docker `ubuntu:24.04` / `ubuntu:26.04` / `fedora:44` / `fedora:45`，mise 2026.12.3，每容器 22 个 spec；四个平台结果完全一致。宿主机为 Apple Silicon，容器均为 aarch64，x86_64 资产选择需另行验证。

| 工具 | 短名 `mise use <t>@latest` | `github:` 后端 | 实测解析版本 |
|---|---|---|---|
| neovim | 可用 | `github:neovim/neovim` | 0.12.7 |
| starship | 可用 | `github:starship/starship` | 1.27.0 |
| gh | 可用 | `github:cli/cli` | 2.106.1 |
| btop | 可用 | `github:aristocratos/btop` | 1.4.8 |
| zoxide | 可用 | `github:ajeetdsouza/zoxide` | 0.11.0 |
| lazygit | 可用 | `github:jesseduffield/lazygit` | 0.67.0 |
| ripgrep | 可用 | `github:BurntSushi/ripgrep` | 16.0.0 |
| fd | 可用 | `github:sharkdp/fd` | 10.5.2 |
| fish | 无短名 | `github:fish-shell/fish-shell` | 4.9.3 |
| opencode | 短名走 npm，`postinstall` 失败 | `github:anomalyco/opencode` | 2.4.5 |

实测结论：

1. **`github:` 后端通用**：有预编译 release 资产的仓库 11/11 成功，自动按 OS/arch 选资产，依赖仅 curl + 解压工具。脚本因此显式使用 `github:` / `aqua:` 前缀，不依赖短名。
2. **发行版无关**：mise 绕过 apt/dnf，四平台零差异；24.04 的 neovim 0.9.5 等问题不再触发。
3. **短名有两个坑**：opencode 短名映射到 npm（最小容器缺构建环境，postinstall 退出码 127）；fish 无短名，需 `aqua:` 前缀。
4. **边界**：无 release 资产的仓库（如 `git/git`）走不通 `github:` 后端；大体积资产（opencode 约 131 MB）首次下载可能超时，需要放宽超时窗口。
5. **配置步骤仍由 bootup 负责**：mise 只把二进制放进 PATH，`starship init fish | source` 等 conf.d 片段不在其职责内。

## 3. 可移植性约束

### 3.1 bash 3.2（macOS 自带）

macOS 的 `/bin/bash` 是 3.2.57：不支持关联数组、`${v^^}` 大小写转换、`mapfile`。shell 层必须按 3.2 写。`set -euo pipefail` 需要 bash —— `curl … | sh` 在 Ubuntu 会落到 dash 而失败，所以入口命令必须写 `bash`。

### 3.2 macOS BSD 工具链（实测 macOS 27.0.1 / arm64）

| 可用 | 不可用（需规避或走 GNU 前缀） |
|---|---|
| `sort -V` / `sort -h`、`sed -i ''`、`readlink -f`、`realpath`、`sha256sum`、`ls --color`、`stat -f` | `realpath -m`、`date -d`、`grep -P`、`tac`、`timeout`、`find -printf`、`stat -c` |

- `gsort` / `gsed` / `greadlink` 默认不存在，不能假设。
- BSD awk 与 GNU awk 对版本比较的 9 组用例（含 Debian 风格 `0.9.5-6ubuntu2`）结果一致，可作为 `sort -V` 的兜底。
- 版本比较注意：`sort -V` 是版本序，`0.9.5 < 0.11.2`（按段比较，9 < 11）；用默认字符串序会把 0.9.5 误判为更新。

### 3.3 平台差异

| 能力 | macOS | Linux 桌面 | WSL2 |
|---|---|---|---|
| 文件系统大小写 | 不敏感 | 敏感 | 敏感 |
| 硬件虚拟化 | HVF | KVM | 不可用（除非嵌套虚拟） |
| systemd | launchd | 有 | 需在 `/etc/wsl.conf` 开启 |
| `/run` | 持久 | 持久 | tmpfs，重启清空 |

### 3.4 同名不同包名（手工安装时注意）

| 工具 | apt 包名 | dnf 包名 | brew 包名 | 备注 |
|---|---|---|---|---|
| fd | `fd-find`（二进制 `fdfind`） | `fd-find`（二进制 `fd`） | `fd` | Ubuntu 需 alias / 软链 |
| bat | `batcat` | `bat` | `bat` | 同上 |

## 4. 实测记录

### 4.1 macOS ARM（27.0.1，Homebrew 7.0.19）

- brew 候选：neovim 0.12.7 / starship 1.27.0 / fish 4.9.3 / gh 2.106.1 / btop 1.4.8 / zoxide 0.11.0 / lazygit 0.67.0 / ripgrep 16.0.0 / fd 10.5.2。tree-sitter 库由 neovim 依赖带入，不单独装 CLI。
- 系统**没有** `/usr/bin/fish`（旧版 macOS 曾自带 3.7.1），fish 必须由 brew 或 mise 提供。
- `sort -V` 可用；bash 3.2.57；BSD awk 版本比较 9/9 正确。
- `/etc` 不可写、`sudo -n` 不可用 —— 写 `/etc/shells`、`chsh` 这类步骤会提示输入密码。

### 4.2 Ubuntu 24.04 WSL2（24.04.4，kernel 6.18.33.2-microsoft）

- apt 候选：neovim `0.9.5-6ubuntu2`（不满足 0.11.2）、starship `NOT_FOUND`、lazygit `NOT_FOUND`、fish 3.7.0、gh 2.45.0、ripgrep 14.1.0、fd-find 9.0.0（二进制 `fdfind`）→ 印证 §2.1。
- universe 已启用；`/bin/sh` 指向 dash；bash 5.2。
- `sudo -n` 可用、`/etc` 可写，可非交互 sudo。
- WSL 专项：`systemctl is-system-running` 可能输出 `starting`（启动中，不是 systemd 缺失）；`chsh` 只改 Linux 侧登录 shell。

### 4.3 Fedora 45（kernel 7.2.11，dnf5 5.4.6）

- 发行版仓库迁到 `/usr/share/dnf5/repos.d/`，`/etc/yum.repos.d/` 只剩第三方源；改 `/etc/yum.repos.d/` 的老脚本全部无效。
- `dnf config-manager` 需要 `dnf5-plugins`。
- starship 主仓库确认无包（`dnf5 search` 无匹配），只能 COPR 或 install.sh。
- 这些差异在 mise 方案下全部绕过，仅作为手工安装参考保留。

## 5. 陷阱清单

| # | 陷阱 | 规避 |
|---|---|---|
| 1 | Ubuntu 24.04 的 neovim 0.9.5 低于 LazyVim 要求 0.11.2；starship / lazygit 无 apt 包 | 工具一律走 mise，不用 apt/dnf 装工具 |
| 2 | 用 `sh` 执行 bootup 会因 dash 不支持 `pipefail` 失败 | 入口必须 `curl … \| bash` |
| 3 | bash 3.2 不支持关联数组 / 大小写转换 / mapfile | shell 层只用 bash 3.2 子集 |
| 4 | `sort -V` 是版本序：`0.9.5 < 0.11.2` | 版本比较必须用 `sort -V` 或等价实现，不能用字符串序 |
| 5 | mise 装两个副本（系统 + 自管）会跑到旧版 | `mise doctor` + `command -v mise` 核对 |
| 6 | mise 短名坑：fish 无短名、opencode 短名走 npm 失败 | 显式 `aqua:fish-shell/fish-shell` / `github:anomalyco/opencode` |
| 7 | opencode 资产约 131 MB，首次下载可能超时 | 重试或放宽超时 |
| 8 | macOS 无系统 fish | 由 mise（aqua）提供，不要假设 `/usr/bin/fish` |
| 9 | WSL2 的 `chsh` 只改 Linux 侧 | Windows Terminal / Windows 侧默认 shell 需另配 |
| 10 | macOS 文件系统大小写不敏感 | dotfiles 路径统一小写 |
| 11 | LazyVim 首次启动需要 git ≥ 2.19（lazy.nvim partial clone）与 C 编译器 | 系统工具链阶段已保证；macOS 由 CLT 提供 |
| 12 | Ubuntu 手工安装时 fd 二进制叫 `fdfind`、bat 叫 `batcat` | alias 或软链 |
| 13 | Fedora 的 `Development Tools` 组不含编译器，且 dnf5 已删除 `groupinstall` | 用 `dnf install @c-development`（组 ID，不是显示名） |
| 14 | mise 无 gcc/make/git/curl/zip/clangd 短名；cmake 才有 aqua 后端 | 系统级工具走 apt/dnf/CLT，只有 cmake 交给 mise |
| 15 | 替换 Ubuntu security 源会因镜像同步延迟影响安全更新 | `--use-ustc-mirror` 只替换 archive/ports/debian，security 保持官方 |
| 16 | dnf 覆写文件里 `$releasever`/`$basearch` 若被 shell 展开会失效 | 用单引号写入，测试用 `grep -F` 断言字面量 |

## 6. 扩展约定

新增工具：

1. 在 `bootup.sh` 的 `CATALOG` 追加一行 `id|简述|mise spec|brew 目标|bin|平台|默认`（唯一真相源；`-` 表示无对应项）。
2. 验证：`mise use -g <spec>` 与 `brew install <target>` 均成功；无对应后端时填 `-`，该平台会告警跳过。
3. 需要激活片段 → 在 `resources/fish/conf.d/` 增加 `<tool>.fish`，并同步更新 zsh / bash 分支。
4. 同步更新 `docs/install.md` §1 目录表（简述需联网查证官方来源）。

工具选择约定：

- 启动时先多选工具再选 shell；预选 `默认=1` 的 12 项（其中 `mole` 平台为 `mac`，Linux 实际预选 11 项；`git` 无 mise 后端，Linux 走系统包管理器补装）。
- `fzf --multi` 可用时用 `start:` 绑定真实预勾选；否则退回编号输入（空格/逗号、`1-3` 范围、`all` / `none`、空回车=默认）。
- 非交互（`curl | bash`、CI、`--dry-run`）不弹窗，用默认集；`--tools` / `--all-tools` / `--no-tools` 与 `BOOTUP_TOOLS` 可显式控制，命令行优先。
- 平台值 `mac`（仅 macOS 的 CLI）与 `cask`（仅 macOS 的 GUI）在 Linux 告警跳过；无 mise spec 的 CLI 同样跳过，均不造成硬失败。
- `--doctor` 只检查各平台的默认项与系统工具链（C 编译器/make/git、macOS CLT），保持只读；不检查 tree-sitter CLI（由 neovim 依赖提供库）。
- 执行顺序：平台探测 →（可选 USTC 镜像）→ 系统工具链前置 → 依赖安装 / git → mise/brew → 工具安装 → 字体 / shell 配置 → LazyVim。`--use-ustc-mirror` 与 `BOOTUP_USE_USTC_MIRROR=1` 默认关闭、仅 Linux，dry-run 零写入。

新增默认 shell：在 `select_shell` 加分支、配置写入 `case` 加分支、`--completion` 输出补全，并更新 README。

## 7. 参考链接

- LazyVim 要求：<https://github.com/LazyVim/LazyVim#requirements>
- Neovim 官方安装：<https://neovim.io/doc/install/>
- Starship 安装：<https://starship.rs/guide/>
- mise 安装：<https://mise.jdx.dev/installing-mise.html>
- opencode：<https://github.com/anomalyco/opencode>
- fish 官方文档：<https://fishshell.com/docs/current/>
- GitHub CLI Linux 安装：<https://github.com/cli/cli/blob/HEAD/docs/install_linux.md>
- btop：<https://github.com/aristocratos/btop>
- zoxide：<https://github.com/ajeetdsouza/zoxide>
- LazyVim starter：<https://github.com/LazyVim/starter>
