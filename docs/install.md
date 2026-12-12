# 工具安装参考

> 更新：2026-12-06
> `bootup.sh` 在 Linux 用 mise、macOS 用 Homebrew 自动安装下列工具；本文记录两种映射与手动安装方式（离线 / 排障时使用）。
> 一键安装与参数说明见 [README](../README.md)；设计取舍与实测数据见 [TOOLCHAIN.md](TOOLCHAIN.md)。

## 1. 工具清单

`bootup.sh` 的 `TOOLS`（Linux，统一 `@latest`）与 `TOOLS_BREW`（macOS）列表：

| 工具 | mise spec | brew formula | 验证二进制 | 用途 |
|---|---|---|---|---|
| neovim | `neovim@latest` | `neovim` | nvim | 编辑器（LazyVim 宿主） |
| starship | `starship@latest` | `starship` | starship | 提示符 |
| gh | `gh@latest` | `gh` | gh | GitHub CLI |
| btop | `btop@latest` | `btop` | btop | 资源监控 |
| zoxide | `zoxide@latest` | `zoxide` | zoxide | 智能目录跳转 |
| tree-sitter | `tree-sitter@latest` | `tree-sitter-cli` | tree-sitter | LazyVim 解析器 |
| lazygit | `lazygit@latest` | `lazygit` | lazygit | nvim 内嵌 git 客户端 |
| ripgrep | `ripgrep@latest` | `ripgrep` | rg | 搜索 |
| fd | `fd@latest` | `fd` | fd | 搜索 |
| fastfetch | `fastfetch@latest` | `fastfetch` | fastfetch | 系统信息 |
| fish | `aqua:fish-shell/fish-shell@latest` | `fish` | fish | 默认 shell（无 mise 短名） |
| opencode | `github:anomalyco/opencode@latest` | `anomalyco/tap/opencode-v2` | opencode | AI 编码 Agent（短名走 npm 会失败） |

手动等价：Linux `mise use -g <spec>`，macOS `brew install <formula>`。
脚本先用 `mise exec -- <bin> --version`（Linux）或 `command -v <bin>`（macOS）判断是否已装，已装则跳过。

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

### tree-sitter

- brew 包名 `tree-sitter-cli`（`tree-sitter` 是无 CLI 的库）；apt/dnf 包名 `tree-sitter-cli`（Ubuntu 24.04 为 0.20.8，偏旧）
- 上游单文件：`tree-sitter-linux-x64.gz` / `tree-sitter-macos-arm64.gz`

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

**无需额外配置步骤**（二进制落到 PATH 即可）：gh / btop / tree-sitter / lazygit / opencode / ripgrep / fd / fastfetch。
**需要写 shell 配置**：starship / zoxide / mise / fish / neovim。

## 3. 脚本写入的配置

| 组件 | 写入位置 | 内容 |
|---|---|---|
| fish | `~/.config/fish/config.fish` + `conf.d/00-mise.fish` / `starship.fish` / `zoxide.fish` | PATH、EDITOR、mise 激活、提示符、目录跳转；另执行 chsh 并创建 `/usr/local/bin/fish` 软链 |
| zsh | `~/.config/bootup/init.zsh`，并在 `~/.zshrc` 追加 source 行 | `mise activate zsh` / `starship init zsh` / `zoxide init zsh` |
| bash | `~/.config/bootup/init.bash`，并在 `~/.bashrc` 追加 source 行 | `mise activate bash` / `starship init bash` / `zoxide init bash` |
| starship | `~/.config/starship.toml` | 与 shell 无关，任何选择都写入 |
| 字体 | Linux `~/.local/share/fonts`；macOS `~/Library/Fonts` | FiraCode Nerd Font（resources/FiraCode.zip），装后 `fc-cache` |
| LazyVim | `~/.config/nvim` | starter tarball 解压；已有配置先备份为 `nvim.bak.<时间戳>` |
| 状态 | `~/.local/state/bootup/` | 首次运行标记、每日更新检查时间戳 |

所有写入经 `install_file`：内容相同则跳过，不同则先备份为 `.bak.<时间戳>`。

## 4. LazyVim 前置

- neovim ≥ 0.11.2（mise 保证）
- git ≥ 2.19：lazy.nvim 用 partial clone 拉取插件；**bootup 不安装 git**，新机器首次启动 nvim 前需自备
- C 编译器：编译 treesitter parser
- tree-sitter / ripgrep / fd / curl / unzip：脚本已通过 mise 与前置依赖提供
- lazygit：可选，脚本已安装
