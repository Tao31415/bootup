# 各软件安装方式清单

> 整理日期：2026-12-06 · 安装来源：上游官方文档 / GitHub Releases（asset 名实测核对）
> 结构化数据在 [`tools.toml`](../tools.toml)，执行模型见 `TOOLCHAIN.md` §5.5.8。

## 0. 一键 bootstrap

`bootup.sh` 支持管道执行（**必须用 `bash`**，dash 不支持 `pipefail`）：

```bash
curl -fsSL https://gitee.com/tao2333/bootup/raw/main/bootup.sh | bash
```

脚本发现身旁没有 `resources/` 时会自动拉取仓库到 `~/.local/share/bootup`（`BOOTUP_HOME` 可覆盖）：
全程**不依赖 git**：Gitee 不支持 `releases/latest/download/<file>` 短链（实测 404），
但支持带明确 tag 的 `releases/download/shell-latest/resources.tar.gz`（由 `.workflow/MasterPipeline.yml`
的 Gitee Go 流水线发布）；失败时回退到仓库 archive tarball。拉取完成后继续工具安装与配置。
LazyVim starter 同样走 tarball，不调用 `git clone`。
若资源已存在则直接复用，不重复下载。`--dry-run` 只打印拉取动作，`--doctor` 完全只读。

## 1. 总表

安装方式四类：**install.sh**（curl 执行）、**pkg**（brew / dnf / apt）、**binary**（上游预编译单文件）、**tarball / git**（解压整包 / 克隆仓库）。

| 工具 | 推荐方式 | 其他可用方式 | 装完需要额外配置？ |
|---|---|---|---|
| nvim | tarball | pkg（版本可能过低） | ✅ 写 PATH；LazyVim 另配 |
| lazyvim | tarball | git clone starter | ✅ 一次性动作（备份、删 `.git`） |
| starship | binary / install.sh | pkg | ✅ 写 `conf.d/starship.fish` |
| fish | pkg / binary（Linux） | macOS 只有 `.app.zip` / `.pkg` | ✅ chsh + conf.d |
| zoxide | binary / install.sh | pkg | ✅ 写 `conf.d/zoxide.fish` |
| mise | binary / install.sh | pkg | ✅ 写 `conf.d/mise.fish` |
| gh | binary / 官方 vendor repo | pkg（apt universe 过旧） | ❌ 无 |
| btop | binary（Linux）/ brew（macOS） | pkg | ❌ 无 |
| tree-sitter | binary | pkg（deb 名为 `tree-sitter-cli`） | ❌ 无 |
| lazygit | binary | pkg（Ubuntu 24.04 apt **无此包**） | ❌ 无 |
| opencode | install.sh | npm / mise | ❌ 无 |

> **结论**：`tree-sitter` / `lazygit` / `gh` / `btop` / `opencode` 都是"二进制落到 PATH 即可"的工具，
> 没有 `init | source` 这类持久化配置步骤 —— 它们的能力由调用方（LazyVim）在自身配置里启用，
> bootup 不需要写 shell 片段。需要写 conf.d 的只有 starship / zoxide / mise / fish / neovim(PATH)。

---

# nvim

**tarball（推荐，全平台同版本）**

```bash
curl -LO https://github.com/neovim/neovim/releases/latest/download/nvim-linux-x86_64.tar.gz
sudo rm -rf /opt/nvim-linux-x86_64
sudo tar -C /opt -xzf nvim-linux-x86_64.tar.gz
```

macOS 用 `nvim-macos-arm64.tar.gz`。

装完加到 shell 配置（`~/.config/fish/conf.d/neovim.fish`）：

```fish
fish_add_path --path --prepend --move ~/.local/opt/nvim-{os}-{arch}/bin
```

⚠️ Ubuntu 24.04 的 apt 候选是 **0.9.5**，低于 LazyVim 要求的 0.11.2 → 必须走 tarball（见 `TOOLCHAIN.md` §1.5）。

---

# lazyvim

是 neovim 的配置层，不是二进制工具。流程：备份旧配置 → clone starter → 删 `.git`。

```bash
# 备份（required）
mv ~/.config/nvim{,.bak}

# 可选但推荐
mv ~/.local/share/nvim{,.bak}
mv ~/.local/state/nvim{,.bak}
mv ~/.cache/nvim{,.bak}

# 安装 starter（bootup.sh 用 tarball；手动也可 clone）
curl -fsSL https://github.com/LazyVim/starter/archive/refs/heads/main.tar.gz | tar -xz
mkdir -p ~/.config/nvim
cp -R starter-main/. ~/.config/nvim/

# 若用 git clone，则删 .git 方便以后纳入自己的 repo
# rm -rf ~/.config/nvim/.git

# 启动
nvim
```

---

# starship

**install.sh（官方推荐）** — Linux / macOS 同一条命令：

```bash
curl -sS https://starship.rs/install.sh | sh
```

**binary（新增）** — 免脚本、可审计：

```bash
# Linux x86_64
curl -LO https://github.com/starship/starship/releases/latest/download/starship-x86_64-unknown-linux-gnu.tar.gz
tar -xzf starship-x86_64-unknown-linux-gnu.tar.gz -C ~/.local/bin starship
```

**pkg**：`brew install starship`；Ubuntu 24.04 / Fedora 主仓库无包，需 install.sh 或 binary。

装完写 `~/.config/fish/config.fish`（或 `conf.d/starship.fish`）：

```fish
starship init fish | source
```

Zsh：`eval "$(starship init zsh)"` → `~/.zshrc`
Bash：`eval "$(starship init bash)"` → `~/.bashrc`
PowerShell：`Invoke-Expression (&starship init powershell)` → `$PROFILE`

---

# fish

**pkg**：

```bash
# Ubuntu / Debian
sudo apt install fish
# Fedora
sudo dnf install fish
# macOS
brew install fish
```

**binary（Linux，4.9.3 起官方提供独立二进制）**：

```bash
curl -LO https://github.com/fish-shell/fish-shell/releases/download/4.9.3/fish-4.9.3-linux-x86_64.tar.xz
tar -xJf fish-4.9.3-linux-x86_64.tar.xz -C ~/.local/bin fish
```

也可用 `mise use github:fish-shell/fish-shell@latest`（4 个容器实测均成功）。macOS 上游只有 `.app.zip` / `.pkg`，走 brew 或 pkg。

装完：`chsh -s <fish 路径>`（路径需在 `/etc/shells` 中）；macOS 系统自带 3.7.1 偏旧，建议用 brew 的 4.x（`TOOLCHAIN.md` §6.1 #6）。
fish 自身是 starship / zoxide / mise 片段的载体，conf.d 由各工具的配置步骤写入。

---

# zoxide

**install.sh（官方推荐）** — Linux / WSL：

```bash
curl -sSfL https://raw.githubusercontent.com/ajeetdsouza/zoxide/main/install.sh | sh
```

**binary（新增）** — 上游预编译 musl 包：

```bash
curl -LO https://github.com/ajeetdsouza/zoxide/releases/download/0.11.0/zoxide-0.11.0-x86_64-unknown-linux-musl.tar.gz
tar -xzf zoxide-0.11.0-x86_64-unknown-linux-musl.tar.gz -C ~/.local/bin zoxide
```

**pkg**：`brew install zoxide` / `sudo apt install zoxide` / `sudo dnf install zoxide`。

装完写 `~/.config/fish/config.fish`（或 `conf.d/zoxide.fish`）：

```fish
zoxide init fish | source
```

Zsh：`eval "$(zoxide init zsh)"` → `~/.zshrc`

---

# mise

官方安装文档：https://mise.jdx.dev/installing-mise.html

**install.sh**：

```bash
curl -fsSL https://mise.run | sh
```

**binary（新增）** — 上游预编译包：

```bash
curl -LO https://github.com/jdx/mise/releases/download/v2026.12.3/mise-v2026.12.3-linux-x64-musl.tar.gz
tar -xzf mise-v2026.12.3-linux-x64-musl.tar.gz -C ~/.local/bin mise
```

装完写 `~/.config/fish/conf.d/mise.fish`：

```fish
mise activate fish | source
```

> ⚠️ 别装两个副本（系统 + mise 自管），否则会跑到旧版；`mise doctor` + `command -v mise` 核对（§6.2 #13）。

---

# gh

官方 Linux 安装文档：https://github.com/cli/cli/blob/trunk/docs/install_linux.md

**binary（推荐，避开 apt universe 2.45 的旧版本）**：

```bash
curl -LO https://github.com/cli/cli/releases/download/v2.106.1/gh_2.106.1_linux_amd64.tar.gz
tar -xzf gh_2.106.1_linux_amd64.tar.gz
sudo install -m 755 gh_2.106.1_linux_amd64/bin/gh /usr/local/bin/gh
```

macOS：`gh_2.106.1_macOS_arm64.zip`（zip 格式，需 `unzip`）。
**pkg**：`brew install gh`；Linux 可用 GitHub 官方 apt/dnf repo（`VENDOR_REPO`）。

**无需额外配置步骤** —— 二进制落到 PATH 即可；`gh auth login` 是用户交互动作，不属于 bootup 自动配置。

---

# btop

**binary（Linux）** — musl 静态包，单文件：

```bash
curl -LO https://github.com/aristocratos/btop/releases/latest/download/btop-x86_64-unknown-linux-musl.tar.gz
tar -xzf btop-x86_64-unknown-linux-musl.tar.gz
sudo install -m 755 bin/btop /usr/local/bin/btop
```

**pkg**：

```bash
sudo apt install btop        # Ubuntu / Debian
sudo dnf install btop        # Fedora
brew install btop            # macOS（上游无 macOS 预编译包）
```

**无需额外配置步骤。**

---

# tree-sitter

LazyVim 需要 tree-sitter CLI（解析语法树），但**它本身没有额外配置步骤** —— 只要二进制在 PATH 上，LazyVim 自己会调用。

**binary（推荐）** — 上游发布的是单文件 `.gz`：

```bash
curl -LO https://github.com/tree-sitter/tree-sitter/releases/latest/download/tree-sitter-linux-x64.gz
gunzip -c tree-sitter-linux-x64.gz > ~/.local/bin/tree-sitter
chmod +x ~/.local/bin/tree-sitter
```

macOS 用 `tree-sitter-macos-arm64.gz`。

**pkg**：`sudo apt install tree-sitter-cli` / `sudo dnf install tree-sitter-cli` / `brew install tree-sitter`
（注意 apt/dnf 包名是 `tree-sitter-cli`，brew 是 `tree-sitter`；Ubuntu 24.04 候选 0.20.8 偏旧，建议 binary）。

**无需写 conf.d / init 片段。**

---

# lazygit

LazyVim 可在 nvim 内嵌终端调用 lazygit，但**lazygit 本身没有额外配置步骤** —— 二进制在 PATH 即可。

**binary（推荐）**：

```bash
curl -LO https://github.com/jesseduffield/lazygit/releases/download/v0.67.0/lazygit_0.67.0_linux_x86_64.tar.gz
tar -xzf lazygit_0.67.0_linux_x86_64.tar.gz lazygit
sudo install -m 755 lazygit /usr/local/bin/lazygit
```

macOS 用 `lazygit_0.67.0_darwin_arm64.tar.gz`。

**pkg**：`brew install lazygit` / `sudo dnf install lazygit`。
⚠️ Ubuntu 24.04 apt **实测无此包**（§1.5），不要用包管理器。

**无需写 conf.d / init 片段。**

---

# opencode

官方安装脚本：

```bash
curl -fsSL https://opencode.ai/v2/install | bash
```

也可用 npm / mise 安装。官方无 apt/dnf 包。
**无需额外配置步骤**（凭证类配置走 `internal/secret` 交互式输入，不进代码库）。

---

## 附：配置片段应该写在哪里

持久化配置**不是执行一次**，而是写进 fish 的 `conf.d/` 目录，由 fish 每次启动时 source：

| 工具 | 文件路径 | 内容 |
|---|---|---|
| starship | `~/.config/fish/conf.d/starship.fish` | `starship init fish \| source` |
| zoxide | `~/.config/fish/conf.d/zoxide.fish` | `zoxide init fish \| source` |
| mise | `~/.config/fish/conf.d/mise.fish` | `mise activate fish \| source` |
| neovim | `~/.config/fish/conf.d/neovim.fish` | `fish_add_path --path --prepend --move .../bin` |

这些在 `tools.toml` 里用 `[[tool.config]] action = "write" | "append_line"` 声明。
