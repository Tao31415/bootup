# 工具安装参考

> 更新：2026-12-12
> `bootup.sh` 在 Linux 用 mise、macOS 用 Homebrew 安装所选工具；本文记录完整目录、两种映射与手动安装方式（离线 / 排障时使用）。
> 一键安装、多选交互与参数说明见 [README](../README.md)；设计取舍与实测数据见 [TOOLCHAIN.md](TOOLCHAIN.md)。

## 1. 工具目录（CATALOG）

唯一真相源是 `bootup.sh` 的 `CATALOG`，每行 7 字段：`id|简述|mise spec|brew 目标|二进制|平台|默认`。
`-` 表示无对应项；`mac` 为仅 macOS 的 CLI，`cask` 为仅 macOS 的 GUI；两者及无 mise spec 的 CLI 在 Linux 告警跳过。
"默认"列为 1 的 12 项是启动时预选的核心工具（其中 mole 仅 macOS，Linux 实际预选 11 项；git 在 Linux 由系统包管理器安装）。

| id | 简述 | mise spec | brew 目标 | 二进制 | 平台 | 默认 |
|---|---|---|---|---|---|---|
| neovim | 现代重构版 Vim 编辑器（LazyVim 宿主） | `neovim@latest` | `neovim` | nvim | cli | 1 |
| starship | 跨 shell 的极简可定制提示符 | `starship@latest` | `starship` | starship | cli | 1 |
| gh | GitHub 官方命令行工具 | `gh@latest` | `gh` | gh | cli | 1 |
| btop | 终端系统资源监视器 | `btop@latest` | `btop` | btop | cli | 1 |
| zoxide | 更聪明的 cd（按访问频次跳目录） | `zoxide@latest` | `zoxide` | zoxide | cli | 1 |
| fd | 简单快速的 find 替代品 | `fd@latest` | `fd` | fd | cli | 1 |
| fastfetch | 快速的系统信息查询与展示 | `fastfetch@latest` | `fastfetch` | fastfetch | cli | 1 |
| fish | 友好易用的交互式 shell | `aqua:fish-shell/fish-shell@latest` | `fish` | fish | cli | 1 |
| git | 分布式版本控制（LazyVim 必需） | - | `git` | git | cli | 1 |
| fzf | 通用命令行模糊查找器 | `fzf@latest` | `fzf` | fzf | cli | 1 |
| tailscale | WireGuard 零配置组网 VPN | `tailscale@latest` | `tailscale` | tailscale | cli | 1 |
| mole | Mac 深度清理/卸载/监测工具 | - | `mole` | mo | mac | 1 |
| lazygit | 终端 Git 图形化 TUI | `lazygit@latest` | `lazygit` | lazygit | cli | 0 |
| ripgrep | 高速递归文本搜索 | `ripgrep@latest` | `ripgrep` | rg | cli | 0 |
| opencode | 终端 AI 编程代理 | `github:anomalyco/opencode@latest` | `anomalyco/tap/opencode-v2` | opencode | cli | 0 |
| bat | 带语法高亮和 Git 标记的 cat | `bat@latest` | `bat` | bat | cli | 0 |
| cmake | 跨平台 C/C++ 构建系统生成器 | `cmake@latest` | `cmake` | cmake | cli | 0 |
| ffmpeg | 音视频录制转换与流处理套件 | `ffmpeg@latest` | `ffmpeg` | ffmpeg | cli | 0 |
| glow | 终端 Markdown 阅读与渲染器 | `glow@latest` | `glow` | glow | cli | 0 |
| hugo | 快速静态网站生成器 | `hugo@latest` | `hugo` | hugo | cli | 0 |
| mkcert | 本地生成受信任的 HTTPS 开发证书 | `mkcert@latest` | `mkcert` | mkcert | cli | 0 |
| ninja | 小巧高速的构建系统 | `ninja@latest` | `ninja` | ninja | cli | 0 |
| revive | Go 代码 linter | `revive@latest` | `revive` | revive | cli | 0 |
| yazi | 极快的终端文件管理器 | `yazi@latest` | `yazi` | yazi | cli | 0 |
| gcc | GNU C/C++ 编译器 | - | `gcc` | gcc | cli | 0 |
| qemu | 通用机器与虚拟化模拟器 | - | `qemu` | qemu | cli | 0 |
| tree | 树形列出目录内容 | - | `tree` | tree | cli | 0 |
| wget | 非交互式网络下载工具 | - | `wget` | wget | cli | 0 |
| glowm | 终端渲染 Mermaid 的 Markdown 阅读器 | - | `atani/tap/glowm` | - | cli | 0 |
| cc-switch | 一键切换 AI 编程工具 API 配置 | - | `cc-switch` (cask) | - | cask | 0 |
| discord | 语音视频文字聊天 | - | `discord` (cask) | - | cask | 0 |
| distroav | OBS 的 NDI 收发插件 | - | `distroav/tap/distroav` (cask) | - | cask | 0 |
| iina | macOS 原生视频播放器 | - | `iina` (cask) | - | cask | 0 |
| kiri | 轻量 Docker 容器运行时 | - | `kiri` (cask) | - | cask | 0 |
| libndi | NDI 网络视频运行库 | - | `libndi` (cask) | - | cask | 0 |
| localsend | 局域网跨平台传文件 | - | `localsend` (cask) | - | cask | 0 |
| obs | 开源直播推流与录屏 | - | `obs` (cask) | - | cask | 0 |
| obsidian | 本地 Markdown 双向链接笔记 | - | `obsidian` (cask) | - | cask | 0 |
| stats | 菜单栏系统资源监控 | - | `stats` (cask) | - | cask | 0 |
| the-unarchiver | 多格式解压工具 | - | `the-unarchiver` (cask) | - | cask | 0 |

手动等价：Linux `mise use -g <spec>`，macOS `brew install <target>`（cask 用 `brew install --cask <target>`）。
判重：有二进制时 Linux 用 `mise exec -- <bin> --version`、macOS 用 `command -v <bin>`；无二进制的 CLI 用 `brew list --formula`，cask 用 `brew list --cask`。

**不单独安装 tree-sitter CLI**：Homebrew 的 `tree-sitter` 是无 CLI 的库 formula，由 neovim 作为依赖带入；LazyVim 不需要 CLI，`--doctor` 也不检查它。

## 2. 手动安装方式

### neovim

- macOS：`brew install neovim`
- Linux tarball（推荐，全平台同版本）：

  ```bash
  curl -LO https://github.com/neovim/neovim/releases/latest/download/nvim-linux-x86_64.tar.gz   # arm64 用 nvim-linux-arm64.tar.gz
  sudo rm -rf /opt/nvim-linux-x86_64
  sudo tar -C /opt -xzf nvim-linux-x86_64.tar.gz
  ```

- macOS tarball：`nvim-macos-arm64.tar.gz`
- Ubuntu 24.04 apt 候选为 0.9.5，低于 LazyVim 要求的 0.11.2，不可用。

### starship

- macOS：`brew install starship`；Linux：`curl -sS https://starship.rs/install.sh | sh`（Fedora 主仓库无包）
- 激活写入 `~/.config/fish/conf.d/starship.fish`：`starship init fish | source`（脚本已处理）。

### fish

- macOS 无系统自带 fish → brew（4.9.3）或 `mise use -g aqua:fish-shell/fish-shell`
- Linux 独立二进制（4.9.3 起）：`fish-4.9.3-linux-x86_64.tar.xz`；也可用 apt/dnf 包（Ubuntu 24.04 为 3.7.0）
- 设为默认 shell：路径加入 `/etc/shells` 后 `chsh -s <path>`。

### zoxide

- 包管理器：brew / apt / dnf 均有；install.sh：`curl -sSfL https://raw.githubusercontent.com/ajeetdsouza/zoxide/main/install.sh | sh`
- 预编译二进制：`zoxide-0.11.0-x86_64-unknown-linux-musl.tar.gz`
- 激活写入 `~/.config/fish/conf.d/zoxide.fish`：`zoxide init fish | source`（脚本已处理）。

### gh

- macOS：`brew install gh`；Linux：官方 apt repo（Ubuntu universe 的 2.45 落后约 2 年）
- 预编译二进制：`gh_2.106.1_linux_amd64.tar.gz` → `/usr/local/bin/gh`

### btop

- brew / apt / dnf 均有
- Linux 预编译为 musl 静态二进制：`btop-x86_64-unknown-linux-musl.tar.gz`

### lazygit

- macOS：brew；Fedora：dnf；Ubuntu 24.04 apt 无此包 → 用 Release 二进制
- 预编译二进制：`lazygit_0.67.0_linux_x86_64.tar.gz` / `lazygit_0.67.0_darwin_arm64.tar.gz`

### ripgrep / fd

- brew / apt / dnf 均有
- Ubuntu 的 fd 包名是 `fd-find`，二进制为 `fdfind`，需 alias 或软链为 `fd`

### opencode

- `curl -fsSL https://opencode.ai/v2/install | bash`；brew `anomalyco/tap/opencode-v2`；npm
- 官方无 apt/dnf 包

### fastfetch

- 优先 `mise use -g fastfetch`；本文不展开手动渠道

**无需额外配置步骤**（二进制落到 PATH 即可）：git / gh / btop / lazygit / opencode / ripgrep / fd / fastfetch。git 由系统工具链阶段保证（Linux 用 apt/dnf，macOS 用 CLT/brew），不走 mise。
**需要写 shell 配置**：starship / zoxide / mise / fish / neovim。

## 3. 脚本写入的配置

| 组件 | 写入位置 | 内容 |
|---|---|---|
| fish | `~/.config/fish/config.fish` + `conf.d/00-mise.fish` / `00-brew.fish` / `starship.fish` / `zoxide.fish` | PATH、EDITOR、mise/brew 激活、提示符、目录跳转；Linux 上另创建 `/usr/local/bin/fish` 软链，两端都执行 chsh |
| zsh | `~/.config/bootup/init.zsh`，并在 `~/.zshrc` 追加 source 行 | `mise activate zsh` 或 `brew shellenv` + `starship init zsh` / `zoxide init zsh` |
| bash | `~/.config/bootup/init.bash`，并在 `~/.bashrc` 追加 source 行 | `mise activate bash` 或 `brew shellenv` + `starship init bash` / `zoxide init bash` |
| starship | `~/.config/starship.toml` | 与 shell 无关，任何选择都写入 |
| 字体 | Linux `~/.local/share/fonts`；macOS `~/Library/Fonts` | FiraCode Nerd Font（resources/FiraCode.zip），装后 `fc-cache` |
| LazyVim | `~/.config/nvim` | starter tarball 解压；已有配置先备份为 `nvim.bak.<时间戳>` |
| 状态 | `~/.local/state/bootup/` | 首次运行标记、每日更新检查时间戳 |
| apt 镜像源（可选） | `/etc/apt/sources.list`、`/etc/apt/sources.list.d/*.list` / `*.sources` | `--use-ustc-mirror` 时把 archive/ports/debian 主机换成 HTTPS USTC；security 源保持官方；备份 `.bak.<时间戳>` |
| dnf 镜像源（可选） | `/etc/dnf/repos.override.d/99-ustc.repo` | `--use-ustc-mirror` 时写 fedora/updates 的 USTC baseurl 并清空 metalink，`$releasever`/`$basearch` 保持字面量 |

所有写入经 `install_file`（镜像源因需 sudo 改用 `sudo_run cp`）：内容相同则跳过，不同则先备份为 `.bak.<时间戳>`。

## 3.1 系统工具链前置

最小必选前置：`curl` / `unzip` / `tar` / `git` / `make` + 任一 C 编译器。Linux 缺失时 Ubuntu 安装 `build-essential`，Fedora 用 dnf5 安装 `@c-development`；macOS 只检测 Xcode CLT，缺失时提示手动运行 `xcode-select --install`。CLT 自带 clang/make/git/旧版 clangd，cmake 与真 GNU gcc/g++ 需 brew 可选安装。

## 4. LazyVim 前置

- neovim ≥ 0.11.2（mise 保证）
- git ≥ 2.19：lazy.nvim 用 partial clone 拉取插件；bootup 的系统工具链阶段已保证
- C 编译器：编译 treesitter parser；macOS 由 Xcode CLT 的 clang 提供，Linux 由 build-essential/@c-development 提供
- clangd：C/C++ 的 LSP（不是编译器），使用系统/CLT 自带版本；编译 parser 靠 C 编译器，不依赖 clangd
- tree-sitter 库：由 neovim 的 brew / mise 依赖带入，无需单独安装 CLI
- ripgrep / fd / curl / unzip：脚本已通过包管理器与前置依赖提供
- lazygit：可选，默认不选
