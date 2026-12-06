# 跨平台开发环境工具链规划

> 状态：调研稿 **v6** · 2026-12-05
> 目标设备：macOS ARM / Ubuntu 桌面 / Ubuntu WSL2 / Fedora 桌面 / Fedora WSL2
> 项目仓库：**`git@gitee.com:tao2333/bootup.git`**
> 规划中的 CLI 工具：**`bootup`**（Shell 编排 + Go 交互）
>
> **v6 变更**：
> - **代码仓库确定**：`git@gitee.com:tao2333/bootup.git`（Gitee 为主）→ §3.5 目录结构已补 `exporter/` `secret/` 两个包，并新增"仓库信息"表
> - **SSH 密钥已生成**：`~/.ssh/id_ed25519_gitee`（ED25519），`~/.ssh/config` 已配 `Host gitee.com` + `IdentitiesOnly yes`
> - **不需要命名冲突复核** → §7.1 标记 ❌
>
> **v5 变更**：
> - **定名 `bootup`**（语义"启动开始"）。§5.5.0 更新为已定名，并补充"包名 ≠ 二进制名"的规避策略（`bootup-cli` / `bootup-dev`）
> - **不需要 MCP server / Agent skill 集成** → §7.1 标记 ❌
>
> **v4 变更**：
> - **Fedora WSL2 = 44/45** 已确认
> - **`init.sh` 废弃**，重新创建 CLI 工具的 `shell/` 层；**API Key 改为交互式输入**，永不进代码库（§4.9 的 7 条安全硬性规则）
> - **WSL systemd + sshd 保留** → `shell/wsl-systemd.sh`，仅 WSL 生效
> - **WSL2 mirrored network** → 代理直接指 `127.0.0.1:<port>`，无需 host IP
> - **导出器** → §5.5.7 新增设计（`bootup export mise|brewfile|shell|all` + 6 条导出规则）
>
> **v3 变更**：
> - **镜像源**：USTC 为默认，可选 TUNA / NJU → §3.4 镜像站清单表 + 自研 `mirror` 子命令接口
> - **代理**：迁移到 fish，端口可选默认 7897 → §3.6（已在 fish 4.9.3 实测通过）
> - **工具清单**：自研 `tools.toml` → §5.5.3 数据模型，含 `[providers]` / `[proxy]` 段
>
> **v2 变更**：
> - 新增 §1.5 版本闸门表（Version Gate）——以 Ubuntu 24.04 为基线，运行时动态检测并分支
> - §4.8 rex 确认为 **superlogical.com/rex**
> - §4.9 Pi Agent 降级为**可选**，**不安装插件**
> - 新增 §5.5 未来 CLI 工具架构（Shell 编排 + Go 交互）设计章节
>
> **v1**：初版调研

---

## 0. 目标设备矩阵

| # | 设备 | OS | 版本 | 架构 | 包管理器 | 特殊约束 |
|---|------|-----|------|------|-----------|---------|
| M1 | MacBook | macOS | 12+ | aarch64 | Homebrew `/opt/homebrew` | 唯一有 GUI/Apple 生态的平台 |
| U1 | Ubuntu 桌面 | Ubuntu | 24.04 – 26.04 | x86_64 | apt (deb822) | 代号 `noble` → `resolute` |
| U2 | Ubuntu WSL2 | Ubuntu | 24.04 – 26.04 | x86_64 | apt (deb822) | 无 GUI、无 KVM、`/run` 是 tmpfs |
| F1 | Fedora 桌面 | Fedora | 44 – 45 | x86_64 | dnf5 | 45 的 repo 路径已变更（见 §5.2） |
| F2 | Fedora WSL2 | Fedora | **44 / 45**（已确认） | x86_64 | dnf5 | 需要 systemd 跑 server |

> **基线定义**：Ubuntu **24.04 (noble)** 为最低基线，所有安装路径按 `VERSION_ID` **动态检测 + 运行时分支**（见 §1.5 版本闸门），不硬编码。
> Ubuntu 版本代号：24.04=`noble`，26.04=`resolute`。

> **WSL2 网络**：Windows 与 WSL2 处于 **mirrored network** 状态，WSL2 内 `127.0.0.1` 直接可达 Windows 主机 → 代理直接指向 `127.0.0.1:<port>`，**无需获取 host IP**。

### 平台统一标识（脚本内判定）

```bash
# OS 家族
uname -s          # Darwin | Linux
# 发行版
. /etc/os-release # ID=ubuntu|fedora, VERSION_ID=24.04|26.04|44|45, VERSION_CODENAME
# WSL 检测
grep -qi microsoft /proc/version && echo wsl
# 架构
uname -m          # x86_64 | aarch64
```

---

## 1. 平台归类

### 1.1 macOS 独有（Linux 无对应物）

| 工具/能力 | 说明 |
|---|---|
| **Homebrew** | macOS 上必须最先装。Linux 侧可装 Linuxbrew（`/home/linuxbrew/.linuxbrew`），但**不推荐**做统一包管理器，见 §6.3 |
| `mas` (Mac App Store CLI) | Linux 无 App Store，无对应物 |
| `brew cask` (GUI App) | Linux 仅部分支持（字体 / AppImage），GUI 应用应走 flatpak/snap |
| `defaults write` | macOS 系统设置；Linux 对应 `gsettings` / `~/.config/dconf` |
| launchd | Linux 对应 systemd |
| Xcode CLT | `xcode-select --install`；Linux 对应 build-essential/gcc |
| HVF 硬件加速 | macOS QEMU 用 HVF；Linux 用 KVM；**WSL2 两者都不可用** |

### 1.2 全平台公有（一份配置通吃）

| 工具 | 跨平台共享的东西 |
|---|---|
| **starship** | `~/.config/starship.toml` 完全通用 |
| **fish** | `~/.config/fish/config.fish` + `~/.config/fish/conf.d/*.fish` |
| **LazyVim** | `~/.config/nvim/` 目录结构一致 |
| **zoxide** | `zoxide init fish` |
| **gh / btop / mise / opencode** | 二进制，配置路径 `~/.config/<tool>/` |

### 1.3 同名不同包名（跨平台脚本最容易翻车处）

| 工具 | apt 包名 | dnf 包名 | brew 包名 | 备注 |
|---|---|---|---|---|
| fd | `fd-find`（二进制名 `fdfind`） | `fd-find`（二进制名 `fd`） | `fd` | **Ubuntu 需做 alias/软链** |
| bat | `batcat` | `bat` | `bat` | 同上 |
| ripgrep | `ripgrep` | `ripgrep` | `ripgrep` | 一致 |
| qemu | `qemu-system-x86` / `qemu-system-arm` / `qemu-system-misc` | `qemu-kvm` / `qemu-system-x86` | `qemu`（含全部模拟器） | 包名差异最大 |
| tree-sitter | `tree-sitter-cli` | `tree-sitter-cli` | `tree-sitter` | LazyVim 需要 |

### 1.4 平台差异（同名工具，行为不同）

| 能力 | macOS | Linux 桌面 | WSL2 |
|---|---|---|---|
| 文件系统大小写 | **不敏感** | 敏感 | 敏感 |
| 硬件虚拟化 | HVF | KVM | ❌ 不可用（除非嵌套虚拟） |
| systemd | launchd | ✅ | 需在 `/etc/wsl.conf` 开启 |
| `/run` | 持久 | 持久 | **tmpfs，重启清空** |
| 图形加速 | 原生 | 原生 | 无（GUI 应用建议放 Windows 侧） |

### 1.5 版本闸门表（Version Gate）

**核心思路：不硬编码"哪个系统用哪个包"，而是在运行时查询仓库候选版本，与工具的最低要求比对，自动决定走哪条安装路径。**

#### 最低版本要求

| 工具 | 最低要求 | 要求来源 |
|---|---|---|
| neovim | **≥ 0.11.2** | LazyVim 硬性要求（低于直接 health check 报错） |
| fish | **≥ 3.4.0** | starship 支持下限 |
| LazyVim / lazy.nvim | git **≥ 2.19.0** | partial clone (`--filter=blob:none`) 需要 |
| neovim | 必须 LuaJIT 构建 | treesitter parser 编译 |
| 其余工具 | 无硬性下限 | — |

#### 各平台仓库实测版本（2026-12-05 核对）

| 工具 | Ubuntu 24.04 (noble) | Ubuntu 26.04 (resolute) | Fedora 44 | Fedora 45 | macOS ARM | 上游最新 |
|---|---|---|---|---|---|---|
| **fish** | **3.7.0-1** ⚠️偏旧（实测） | 4.2.1 ✅ | 4.x ✅ | 4.x ✅ | **系统无** / brew 4.9.3 ✅ | 4.9.3 |
| **starship** | **无此包 ❌**（实测） | 1.22.1 ✅ | ❌ **主仓库无包**<br>需 COPR | ❌ **主仓库无包**<br>需 COPR | brew **1.27.0** ✅ | 1.27.0 |
| **neovim** | **0.9.5-6ubuntu2 ❌**（实测） | 0.11.6 ✅ | 0.12.6 ✅ | 0.12.6 ✅ | brew **0.12.7** ✅ | 0.12.7 |
| gh | universe **2.45.0** ⚠️（实测） | universe 2.46.0 ⚠️ | 2.97.0 ✅ | 2.104.0 ✅ | brew **2.106.1** ✅ | 2.106.1 |
| mise | ✅ extrepo | ✅ PPA | ✅ COPR | ✅ COPR | **2026.12.0** ✅ (已装) | — |
| btop | ✅ 1.3.0-1 | ✅ | ✅ | ✅ | brew **1.4.8** ✅ | — |
| zoxide | ✅ 0.9.3-1 | ✅ | ✅ | ✅ | brew **0.11.0** ✅ | — |
| opencode | ❌ | ❌ | ❌ | ❌ | **v2.0.32** ✅ (`~/.opencode/bin`) | — |
| qemu | ✅ | ✅ | ✅ | ✅ | brew ✅（本轮未测） | 11.1.4 |
| tree-sitter | ⚠️ 0.20.8-5（偏旧） | ✅ | ✅ | ✅ | brew **0.27.2** ✅ | — |
| lazygit | **无此包 ❌**（实测） | ✅ | ✅ | ✅ | brew **0.67.0** ✅ | — |
| ripgrep / fd | ✅ rg 14.1.0-1 / **fd-find 9.0.0-1**（需 alias `fdfind`） | ✅ | ✅ | ✅ | brew rg **16.0.0** / fd **10.5.2** ✅ | — |
| Nerd Font | ❌ 需手动 | ❌ | ❌ | ❌ | brew cask | — |

#### 运行时版本探测命令（不硬编码版本号）

```bash
# Ubuntu / Debian —— 读 apt 的候选版本
apt-cache policy neovim | awk '/Candidate:/{print $2}'

# Fedora —— 查仓库最新可用版本
dnf repoquery --latest-limit 1 --qf '%{version}' neovim 2>/dev/null

# Homebrew
brew info --json=v2 neovim | jq -r '.formulae[0].versions.stable'

# 版本号比较（shell 内可用 sort -V）
# 注意：sort -V 是"版本序"，0.9.5 < 0.11.2（按段比较，9 < 11），不是字符串序
printf '%s\n%s\n' 0.11.2 0.9.5 | sort -V     # → 0.9.5 \n 0.11.2

# 封装成"a >= b ?"判定函数（取两者中较小者，与 b 比较）
ver_ge() { [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | head -1)" = "$2" ]; }

ver_ge 0.9.5  0.11.2 && echo OK || echo "版本过低"   # → 版本过低
ver_ge 0.11.6 0.11.2 && echo OK || echo "版本过低"   # → OK
ver_ge 0.11.2 0.11.2 && echo OK || echo "版本过低"   # → OK
ver_ge 1.22.1 0.11.2 && echo OK || echo "版本过低"   # → OK
```

#### 决策算法

```
resolve(tool):
    required  = version_gate[tool].min          # 例：neovim → 0.11.2
    candidate = query_repo_version(tool)        # apt-cache / dnf repoquery / brew info
    if candidate 存在 and candidate >= required:
        return PKG_MANAGER          # → apt / dnf / brew
    elif tool 有 upstream tarball:
        return UPSTREAM_TARBALL     # → GitHub Release（按 uname -m 选资产）
    elif tool 有 install.sh:
        return INSTALL_SCRIPT        # → 官方 install.sh
    else:
        return FAIL
```

#### 以 Ubuntu 24.04 为基线的实际分支

| 工具 | 24.04 (noble) 分支 | 26.04 (resolute) 分支 | 说明 |
|---|---|---|---|
| **neovim** | `UPSTREAM_TARBALL`<br>`nvim-linux-x86_64.tar.gz` / `nvim-linux-arm64.tar.gz` | `PKG_MANAGER` (apt 0.11.6) | 24.04 必须走 tarball；26.04 虽够但建议仍用 tarball 保持全平台版本一致 |
| **starship** | `INSTALL_SCRIPT`<br>`curl -sS https://starship.rs/install.sh \| sh` | `PKG_MANAGER` (apt 1.22.1) | 24.04 无 apt 包，只能走脚本 |
| **fish** | `PKG_MANAGER` (**3.7.0-1**，实测) | `PKG_MANAGER` (4.2.1) | 两者均 ≥ 3.4.0，可用；4.x 生态兼容性更好 |
| **gh** | `VENDOR_REPO`<br>GitHub 官方 apt repo | `VENDOR_REPO`（同上） | universe 实测仅 2.45.0，落后约 2 年，一律走官方 repo |
| btop / zoxide / tree-sitter | `PKG_MANAGER` | `PKG_MANAGER` | 无版本闸门；24.04 tree-sitter 仅 0.20.8（偏旧，建议 upstream） |
| **lazygit** | ⚠️ **`INSTALL_SCRIPT` / GitHub Release**（实测 24.04 apt **无此包**，原设计写 `PKG_MANAGER` 有误） | `PKG_MANAGER` | 26.04 待实测 |
| mise | `PKG_MANAGER` (extrepo) | `PKG_MANAGER` (PPA) | 也可用 `mise.run` |
| opencode | `INSTALL_SCRIPT` / npm / mise | 同左 | 官方无 apt/dnf 包 |

> **设计建议**：即使某版本满足最低要求，也**优先走统一的 upstream 通道**（tarball / install.sh），保证 5 台设备的工具版本完全一致；仅当 upstream 通道不可用时才回落到包管理器。这样也让"同版本"成为可验证的不变量，而不是运气。

#### Fedora 分支（44 / 45 通用）

| 工具 | Fedora 44/45 分支 | 备注 |
|---|---|---|
| neovim | `PKG_MANAGER` (0.12.6) | 已满足 ≥0.11.2 |
| gh | `PKG_MANAGER` (2.97.0 / 2.104.0) | 已足够新 |
| fish | `PKG_MANAGER` (4.9.3) | 已满足 ≥3.4.0 |
| **starship** | `INSTALL_SCRIPT` 或 `COPR` | ⚠️ **主仓库无此包**（实测确认），必须 COPR 或 install.sh |
| mise | `PKG_MANAGER` (COPR jdxcode/mise) | Fedora 43+ |
| btop / zoxide / tree-sitter / lazygit | `PKG_MANAGER` | 无版本闸门 |
| opencode | `INSTALL_SCRIPT` / npm / mise | 官方无 rpm 包 |

### 1.6 实测记录（Fedora 45，2026-12-05）

在真实 Fedora 45 机器（kernel 7.2.11-300.fc45.x86_64，dnf5 5.4.6.0）上实测：

```bash
$ . /etc/os-release && echo "ID=$ID VERSION_ID=$VERSION_ID"
ID=fedora VERSION_ID=45

# 发行版自带 repo 确实已迁移 —— /etc/yum.repos.d/ 里只剩第三方源
$ ls /etc/yum.repos.d/*.repo
/etc/yum.repos.d/_copr:copr.fedorainfracloud.org:scottames:ghostty.repo
/etc/yum.repos.d/microsoft-edge.repo
$ ls /usr/share/dnf5/repos.d/*.repo
/usr/share/dnf5/repos.d/fedora.repo
/usr/share/dnf5/repos.d/fedora-updates.repo
/usr/share/dnf5/repos.d/fedora-updates-testing.repo
/usr/share/dnf5/repos.d/fedora-cisco-openh264.repo
/usr/share/dnf5/repos.d/google-chrome.repo

$ rpm -q dnf5-plugins
dnf5-plugins-5.4.6.0-3.fc45.x86_64      # ✅ config-manager 可用

# 版本探测命令全部可用
$ for p in neovim starship fish gh zoxide btop; do
    dnf repoquery --latest-limit 1 --qf '%{version}' "$p"; done
neovim   → 0.12.6
starship → <未找到>          # ⚠️ 确认主仓库无 starship
fish     → 4.9.3
gh       → 2.104.0
zoxide   → 0.9.9
btop     → 1.4.7
```

**实测得出的三条结论：**

1. ✅ **Fedora 45 repo 迁移属实**：`/etc/yum.repos.d/` 只剩第三方源，发行版自带源全在 `/usr/share/dnf5/repos.d/`。老脚本改 `/etc/yum.repos.d/` 一定无效。
2. ⚠️ **starship 在 Fedora 主仓库确实没有**（`dnf5 search starship` → No matches found），必须走 COPR 或 install.sh。（本文档初稿此处写错，已修正）
3. ⚠️ 该机器当前的 `/etc/dnf/repos.override.d/99-config_manager.repo` 里只有第三方源的 enable 开关，**没有 fedora/updates 的镜像 override** —— 说明本机仍在用官方 metalink，换源步骤尚未执行。

### 1.7 实测记录（macOS ARM，2026-12-05）

在真实 macOS 机器（macOS 27.0.1 / build 26A434，Darwin 27.0.0，arm64，Homebrew 7.0.19，`/opt/homebrew`）上运行 `scripts/probe.sh` 的结果：

```bash
$ uname -srm
Darwin 27.0.0 arm64

$ sw_vers -productVersion -buildVersion
27.0.1
26A434

$ /bin/bash --version | head -1
GNU bash, version 3.2.57(1)-release (arm64-apple-darwin26)
```

**版本闸门（§1.5）实测结论：全部满足，且 `sort -V` 在 macOS 27 上可用**——此前"BSD sort 可能不支持 -V"的担忧在本机不成立；但 awk 兜底实现同样在 BSD awk（`awk_is_gnu=no`）上 9/9 用例正确，因此**两套实现都保留**。

| 工具 | brew 候选版本 | 已装版本 | 判定 |
|---|---|---|---|
| neovim | 0.12.7 | 0.12.7 | ✅ ≥0.11.2 |
| starship | 1.27.0 | 1.27.0 | ✅ |
| fish | 4.9.3 | 4.9.3 | ✅ ≥3.4.0；**系统无 `/usr/bin/fish`**，必须走 brew |
| gh | 2.106.1 | 2.106.0 | ✅ |
| zoxide | 0.11.0 | 0.10.0 | ✅ 已装版略旧 |
| btop | 1.4.8 | 1.4.8 | ✅ |
| tree-sitter-cli | 0.27.2 | ❌ 未装 | 候选存在，按需装 |
| ripgrep | 16.0.0 | ❌ 未装 | 候选存在 |
| fd | 10.5.2 | 10.5.2 | ✅ brew 包名就是 `fd`（`fd-find` 为 NOT_FOUND，印证 §1.3） |
| lazygit | 0.67.0 | ❌ 未装 | 候选存在 |
| mise | — | 2026.12.0 | ✅ |
| opencode | — | v2.0.32 | ✅ 位于 `~/.opencode/bin/opencode`（非 brew） |

**Shell 原语（决定 shell/ 层写法）实测结论：**

| 原语 | 结果 | 对设计的影响 |
|---|---|---|
| `sort -V` / `sort -h` | ✅ / ✅ | macOS 27 可直接用 `sort -V`；仍保留 awk 兜底以覆盖旧系统 |
| `sed -i ''`（BSD） | ✅ | BSD 写法可用 |
| `sed -i`（GNU 写法） | ✅ | **与预期相反**：本机两种写法都通过 → shell 层仍需按平台分支，不可省略 `''` |
| `readlink -f` / `realpath` | ✅ / ✅ | macOS 27 已支持（旧版不支持，需按版本回退到 `cd && pwd`） |
| `realpath -m` / `date -d` / `grep -P` / `tac` / `timeout` / `find -printf` / `stat -c` | ❌ | 与 BSD 预期一致，必须避免或走 GNU 前缀 |
| `ls --color` / `sha256sum` | ✅ / ✅ | **macOS 27 新增支持**（旧版 `ls --color` 不可用，应用 `ls -G`） |
| `stat -f` | ✅ | BSD 写法 |
| `gsort` / `gsed` / `greadlink` | ❌ | 未装 GNU 前缀工具，不能假设存在 |
| bash 3.2 | ✅ 实测 | `bash_assoc_array` / `bash_case_conversion` / `bash_mapfile` 全为 `no` → shell 层禁止这些特性 |
| BSD awk（`awk_is_gnu=no`） | ✅ 可用 | §5 的 POSIX awk 版本比较 9/9 正确，可作为 `sort -V` 兜底 |

**镜像可达性（全部 200，除一处）：**

| URL | 状态 | 耗时 |
|---|---|---|
| USTC `ubuntu/` / `fedora/` / `homebrew-bottles/api` / `brew.git` | 200 | 0.06–0.41s |
| TUNA `ubuntu/` / `homebrew-bottles/api` | 200 | 0.11–0.12s |
| NJU `ubuntu/` / `homebrew-bottles/api` | 200 | 0.10s |
| **TUNA `git/homebrew/brew.git/`** | **404 ❌** | 0.10s |
| GitHub / Gitee | 200 | 1.32s / 0.15s |

> ⚠️ **需要修正**：TUNA 的 `brew.git` 镜像路径 `https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/brew.git/` 返回 **404**。该 URL 仅用于可选的 `HOMEBREW_BREW_GIT_REMOTE`，默认镜像（USTC 的 `brew.git/`）正常；但工具不应把 TUNA 的这一项列为可选 remote，除非确认新路径。

**其他：**

- `HOMEBREW_*` 默认源 USTC 可达；代理 `127.0.0.1:7897` 在 macOS 上同样生效（§3.6 mirrored network 结论对 macOS 也适用）。
- `/etc/shells` 已包含 `/opt/homebrew/bin/fish`，且 `SHELL=/opt/homebrew/bin/fish` → fish 已是登录 shell，`chsh` 步骤可跳过。
- `sudo -n` 不可用、`/etc` 不可写 → 换源工具必须有非 sudo 路径（Homebrew 走 `~/.config/fish/conf.d/mirror.fish`，与 §3.4 设计一致）。
- `LazyVim` 无二进制（`lazyvim=NOT_INSTALLED`），但 `nvim_config_exists=yes` → 探测脚本检查二进制无意义，应改查 `~/.config/nvim/lua/plugins/` 目录。

### 1.8 实测记录（Ubuntu 24.04 WSL2，2026-12-05）

在真实 Ubuntu 24.04.4 LTS WSL2（kernel `6.18.33.2-microsoft-standard-WSL2`，x86_64，glibc 2.39，bash 5.2.21）上运行 `scripts/probe.sh`：

**版本闸门（§1.5）—— 两条核心预测全部命中：**

| 工具 | apt 候选（实测） | 设计预测 | 判定 |
|---|---|---|---|
| **neovim** | `0.9.5-6ubuntu2` | 0.9.5 ❌ → tarball | ✅ 预测正确，必须 `UPSTREAM_TARBALL` |
| **starship** | `NOT_FOUND` | 无包 → install.sh | ✅ 预测正确，必须 `INSTALL_SCRIPT` |
| fish | `3.7.0-1`（已装） | 3.7.1 | ✅ ≥3.4.0，可用 |
| gh | `2.45.0-1ubuntu0.3` | universe ~2.4x | ✅ 落后约 2 年 → `VENDOR_REPO` |
| tree-sitter-cli | `0.20.8-5` | ✅ 有包 | ⚠️ 偏旧，建议 upstream |
| **lazygit** | `NOT_FOUND` | 原设计写 `PKG_MANAGER` | ❌ **设计错误已修正** → install.sh / Release |
| ripgrep / fd | rg `14.1.0-1` / `fd-find 9.0.0-1` | `fd-find` 需 alias | ✅ 印证 §1.3，二进制名 `fdfind` |
| btop / zoxide | `1.3.0-1` / `0.9.3-1` | ✅ | ✅ |
| make / cmake / gcc / curl / git | 4.3 / 3.28.3 / 13.2.0 / 8.5.0 / 2.43.0 | — | ✅ 基础构建链齐全 |

- `apt_universe_enabled=yes` ✅ —— neovim/starship/fish 均在 universe，已启用。
- 已手工安装的工具不在 apt 候选里：nvim **0.12.6**（`/usr/local/bin/nvim`，印证 tarball 分支）、starship **1.27.0**（`~/.local/bin/starship`，印证 install.sh 分支）、mise 2026.8.1、opencode v2.0.27。
- awk 版本比较 9/9 正确，其中 `0.9.5-6ubuntu2 >= 0.11.2 : FAIL` 正是本机 neovim 候选 → Debian 风格后缀比较被正确处理。

**Shell 原语**：GNU 工具链全部可用（`sort -V`、`readlink -f`、`realpath -m`、`date -d`、`grep -P`、`tac`、`timeout`、`find -printf`、`stat -c` 全 yes），`/bin/sh → dash`（`sh_is_bash=no`），bash 5.2 支持关联数组/大小写转换/`mapfile`。
> ⚠️ 但 shell 层**仍必须按 bash 3.2 约束写**（macOS 实测全 no），不能因本机 bash 5.2 就用新特性。

**WSL 专项：**

- `/etc/wsl.conf`：`systemd=true`、`user.default=tao`、`generateResolvConf=false` —— 与 §3.6 / §5.5 设计一致。
- `systemctl is-system-running` 输出 `starting`（退出码非 0，脚本追加了 `unavailable`）→ **不是 systemd 缺失**，而是探测时仍在启动中。`bootup` 应把 `running|starting|degraded` 都视为 systemd 可用，勿仅认 `running`。
- 网络：默认路由 `192.168.84.1`，`/etc/resolv.conf` nameserver `127.0.0.53`（systemd-resolved stub）。代理 `http(s)_proxy=http://127.0.0.1:7897`、`all_proxy` 未设、`no_proxy` 覆盖内网段。
  > 用户已确认 Windows ↔ WSL2 为 mirrored network，所以代理直指 `127.0.0.1:<port>` 即可，**不需要 host IP**。如需二次确认，可对比 `ip -4 addr show eth0` 与 Windows `ipconfig` 的 IPv4 是否一致；`bootup` 不应硬编码 host IP。
- `sudo -n` 可用、`/etc` 可写 → 换源工具可走 sudo 路径（与 macOS 必须非 sudo 形成对照）。
- fish 已是登录 shell（`SHELL=/usr/bin/fish`、`/etc/shells` 含 fish）→ `chsh` 可跳过。

**换源现状（§3.4）**：`/etc/apt/sources.list.d/ubuntu.sources` 中 `noble`、`noble-updates`、`noble-backports`、`noble-security` **四个 suite 全部已指向 USTC**（即"全替换"），但同时存在传统 `/etc/apt/sources.list` 与第三方 `tailscale.list`。⚠️ bootup 的 `mirror --status` 需能识别这种"多文件 + 混杂源"状态，不能只看 `ubuntu.sources`。

**镜像可达性**：USTC `ubuntu/` 0.05s（最快）、TUNA/NJU 0.08s、USTC `fedora/` 0.32s、GitHub 2.07s、Gitee 0.14s —— 全部 200。

---

## 2. 安装渠道矩阵

图例：✅ 官方支持 · ⚠️ 有坑/版本落后 · ❌ 无

| 工具 | brew | apt | dnf | install.sh | GitHub Release | mise |
|---|---|---|---|---|---|---|
| fish | ✅ 4.9.3 | ✅ 24.04:3.7.1 / 26.04:4.2.1 | ✅ 4.x | ❌ | ✅ | ✅ |
| starship | ✅ | ⚠️ 24.04 无包 → install.sh<br>⚠️ 26.04:1.22.1 | ⚠️ **主仓库无包 → COPR/install.sh** | ✅ | ✅ | ✅ |
| neovim | ✅ 0.12.x | ⚠️ 24.04:0.9.5 ❌ / 26.04:0.11.6 | ✅ 0.12.6 | ❌ | ✅ tar.gz/appimage | ✅ |
| LazyVim | — | — | — | — | ✅ git clone | — |
| mise | ⚠️ 源码编译，慢 | ✅ extrepo / PPA | ✅ COPR | ✅ mise.run | ✅ | — |
| gh | ✅ | ⚠️ universe 落后 2 年 | ✅ 2.97~2.104 | ❌ | ✅ | ✅ |
| btop | ✅ | ✅ | ✅ | ❌ | ✅ .tbz(musl) | ✅ |
| zoxide | ✅ | ✅ | ✅ | ❌ | ✅ | ✅ |
| opencode | ✅ tap | ❌ | ❌ | ✅ | ✅ | ✅ |
| qemu | ✅ 全模拟器 | ✅ 按架构分包 | ✅ | ❌ | ✅ | ✅ |
| homebrew | — | — | — | ✅ install.sh | ✅ | — |
| rex (superlogical) | ❌ 用 GUI App | ✅ .deb / install.sh | ✅ .rpm / install.sh | ✅ install.sh | ✅ | ❌ |
| Pi Agent | ❌ npm | ✅ npm | ✅ npm | ❌ | ✅ | — |
| Nerd Font | ✅ cask | ⚠️ 需手动 | ⚠️ 需手动 | ❌ | ✅ | ✅ |
| tree-sitter | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| lazygit | ✅ | ⚠️ 24.04 **无包**（实测）→ install.sh / Release | ✅ | ❌ | ✅ | ✅ |
| ripgrep | ✅ | ✅ | ✅ | ❌ | ✅ | ✅ |

---

## 3. 基础工具规格（P1 · 所有设备必须有）

### 3.1 fish — 默认 Shell

| 维度 | 内容 |
|---|---|
| macOS | ✅ **实测修正**：本机**没有** `/usr/bin/fish`（`system_fish=NOT_PRESENT`）。必须 `brew install fish` 装 **4.9.3**，路径 `/opt/homebrew/bin/fish`。（旧版 macOS 曾自带 3.7.1，勿再假设一定有） |
| Ubuntu | `apt install fish` → 24.04 实测 **3.7.0-1**，26.04 待实测（预计 4.2.1） |
| Fedora | `dnf install fish` → 4.x |
| 设为默认 | Linux: `chsh -s "$(command -v fish)"`；macOS: 先 `echo /opt/homebrew/bin/fish \| sudo tee -a /etc/shells` 再 `chsh -s /opt/homebrew/bin/fish` |
| WSL2 | `chsh` 改的是 Linux 侧；**Windows 终端默认 shell 还需在 `~/.bashrc` 写 `exec fish`** 或用 Windows Terminal profile 指定 |
| 依赖 | starship 要求 fish ≥ 3.4.0；LazyVim/fzf-lua 等生态对新 fish 兼容性更好 → **统一到 4.x** |
| 坑 | fish 非 POSIX。`curl \| bash` 在 fish 里要 `curl \| source`；`bash` 脚本要显式 `bash script.sh` |

### 3.2 starship — 提示符

| 维度 | 内容 |
|---|---|
| 官方 install.sh | ✅ `curl -sS https://starship.rs/install.sh \| sh`（Linux 默认下 **musl 静态构建**，不依赖 glibc 版本） |
| macOS | `brew install starship` |
| Ubuntu（动态） | 见下方分支表 |
| Fedora 44/45 | ⚠️ **主仓库无 starship 包**（实测 Fedora 45 `dnf5 search starship` → No matches found）<br>必须走 COPR：`sudo dnf copr enable atim/starship && sudo dnf install starship`<br>或用 `starship.rs/install.sh`（推荐，版本与上游一致） |

| 配置文件 | `~/.config/starship.toml` — **全平台完全通用，唯一一份** |
| fish 激活 | `~/.config/fish/conf.d/starship.fish`：`starship init fish \| source` |
| 前置 | **必须装 Nerd Font**（否则图标变豆腐块）。推荐 JetBrainsMono Nerd Font / FiraCode Nerd Font |
| 坑 | install.sh 会拒绝在 zsh/非 POSIX bash 下运行（`verify_shell_is_posix_or_exit`）。用 fish 时执行 `curl ... \| sh` 没问题（sh 是 POSIX），但别 `source` 到当前 fish 会话 |

**Ubuntu 动态分支：**

```bash
# 检测是否已有可用的 apt 候选版本（Ubuntu 25.04+ 才有 starship）
ver=$(apt-cache policy starship 2>/dev/null | awk '/Candidate:/{print $2}')
if [ "$ver" != "(none)" ] && [ -n "$ver" ]; then
    sudo apt-get install -y starship          # 26.04 分支：1.22.1
else
    curl -sS https://starship.rs/install.sh | sh   # 24.04 分支：无 apt 包
fi
```

| Ubuntu 版本 | apt 候选 | 分支 | 结果版本 |
|---|---|---|---|
| 24.04 (noble) | `(none)` | `INSTALL_SCRIPT` | 上游最新 1.27.0 |
| 26.04 (resolute) | `1.22.1` | `PKG_MANAGER` | 1.22.1 |


### 3.3 neovim + LazyVim

**LazyVim 硬性要求（缺一不可）：**

| 依赖 | 最低版本 | 说明 |
|---|---|---|
| Neovim | **≥ 0.11.2** | 必须 LuaJIT 构建；低于直接 health check 报错 |
| Git | ≥ 2.19.0 | `lazy.nvim` 依赖 partial clone (`--filter=blob:none`) |
| C 编译器 | 任意 | `nvim-treesitter` 编译 parser 用 |
| tree-sitter CLI | 任意 | 新版 nvim-treesitter 需要 |
| curl | — | blink.cmp |
| ripgrep / fd | — | fzf-lua 搜索（可选） |

**Neovim 版本矩阵（关键决策依据）：**

| 平台 | apt/dnf/brew 版本 | 是否满足 ≥0.11.2 | 结论 |
|---|---|---|---|
| Ubuntu 24.04 | apt `neovim` = **0.9.5** | ❌ | **必须走 GitHub Release tarball** |
| Ubuntu 26.04 | apt `neovim` = **0.11.6** | ✅ 勉强 | 可用，但建议统一走 tarball |
| Fedora 44 | dnf `neovim` = **0.12.6** | ✅ | 直接 dnf |
| Fedora 45 | dnf `neovim` = **0.12.6** | ✅ | 直接 dnf |
| macOS ARM | brew `neovim` = 0.12.x | ✅ | 直接 brew |
| 上游最新 | 0.12.6 | ✅ | — |

**安装渠道：**

| 方式 | macOS | Linux | 备注 |
|---|---|---|---|
| brew / dnf / apt | ✅ | ✅ | Ubuntu 24.04 版本过低 |
| GitHub Release tarball | ✅ `nvim-macos-arm64.tar.gz` | ✅ `nvim-linux-x86_64.tar.gz` / `nvim-linux-arm64.tar.gz` | **推荐统一走这个**，版本一致 |
| AppImage | ❌ | ✅ `nvim-linux-x86_64.appimage` | 无 FUSE 时用 `--appimage-extract` |
| install.sh | ❌ | ❌ | **Neovim 官方没有 install.sh** |

**Ubuntu 动态分支（版本闸门 ≥ 0.11.2）：**

```bash
# 运行时查询候选版本，不硬编码
MIN_VER="0.11.2"
ver=$(apt-cache policy neovim 2>/dev/null | awk '/Candidate:/{print $2}')

# 版本判定：取两者较小者与门槛比较
ver_ge() { [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | head -1)" = "$2" ]; }

if [ "$ver" != "(none)" ] && [ -n "$ver" ] && ver_ge "$ver" "$MIN_VER"; then
    sudo apt-get install -y neovim          # 26.04 分支：0.11.6
else
    # 24.04 分支：apt 是 0.9.5，走 upstream tarball
    case "$(uname -m)" in
        x86_64)  asset="x86_64" ;;
        aarch64|arm64) asset="arm64" ;;
    esac
    mkdir -p "$HOME/.local/opt"
    curl -fLO "https://github.com/neovim/neovim/releases/latest/download/nvim-linux-${asset}.tar.gz"
    tar -xzf "nvim-linux-${asset}.tar.gz" -C "$HOME/.local/opt"
    echo 'export PATH="$HOME/.local/opt/nvim-linux-'"${asset}"'/bin:$PATH"' >> ~/.config/fish/conf.d/nvim.fish
fi
```

| Ubuntu 版本 | apt 候选 | 是否满足 ≥0.11.2 | 分支 |
|---|---|---|---|
| 24.04 (noble) | 0.9.5 | ❌ | `UPSTREAM_TARBALL` |
| 26.04 (resolute) | 0.11.6 | ✅ | `PKG_MANAGER`（建议仍用 tarball 统一版本） |

> ⚠️ **`sort -V` 的坑**：版本序不是字符串序，`0.9.5 < 0.11.2`（按段比较，9 < 11）。若误用字符串比较（`sort` 默认）会把 0.9.5 判成"大于" 0.11.2，从而错误地放行 24.04 的旧版 neovim。


**LazyVim 本身：**

```bash
# 备份
mv ~/.config/nvim ~/.config/nvim.bak
mv ~/.local/share/nvim ~/.local/share/nvim.bak
# 克隆 starter
git clone https://github.com/LazyVim/starter ~/.config/nvim
rm -rf ~/.config/nvim/.git   # 之后用你自己的 dotfiles 仓库管理
nvim   # 首次启动自动 bootstrap
```

额外推荐（LazyVim 官方建议）：`lazygit` `ripgrep` `fd` `tree-sitter` `curl` `unzip`

### 3.4 镜像源切换工具

**镜像站清单（默认 `ustc`，可选 `tuna` / `nju`）**

| ID | 站点 | Ubuntu (apt) | Fedora (dnf) | Homebrew bottles | Homebrew API | Homebrew git (brew.git) |
|---|---|---|---|---|---|---|
| **`ustc`** ⭐默认 | 中国科学技术大学 | `https://mirrors.ustc.edu.cn/ubuntu` | `https://mirrors.ustc.edu.cn/fedora` | `https://mirrors.ustc.edu.cn/homebrew-bottles` | `.../homebrew-bottles/api` ✅ | `https://mirrors.ustc.edu.cn/brew.git` |
| `tuna` | 清华大学 TUNA | `https://mirrors.tuna.tsinghua.edu.cn/ubuntu` | `https://mirrors.tuna.tsinghua.edu.cn/fedora` | `https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles` | `.../homebrew-bottles/api` ✅ | `https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/brew.git` |
| `nju` | 南京大学 | `https://mirrors.nju.edu.cn/ubuntu` | `https://mirrors.nju.edu.cn/fedora` | `https://mirrors.nju.edu.cn/homebrew-bottles` | ⚠️ **官方文档未提供** → 只设 BOTTLE_DOMAIN，API 直连 | `https://mirror.nju.edu.cn/git/homebrew/brew.git` ⚠️ 路径不一致 |

**各站注意事项：**

| 站点 | 限制 / 坑 |
|---|---|
| USTC | 无明显坑，三项齐全。`linuxbrew-core` 已废弃，Linux 用户也走 `homebrew-core` |
| TUNA | 三项齐全，最规范。`HOMEBREW_CORE_GIT_REMOTE` 路径是 `git/homebrew/homebrew-core.git`（注意多一层 `homebrew/`） |
| NJU | ① **Ubuntu 仅收录 AMD64**，arm64 需用 Ubuntu Ports 源<br>② **Fedora 仅 x86_64**<br>③ **Homebrew 没有 `/api` 端点** → 只设 `HOMEBREW_BOTTLE_DOMAIN`，API 直连（API 元数据体积小，直连可接受）<br>④ 其 brew.git 文档里 `mirror.` / `mirrors.` 两种写法都出现过，路径不一致 |

> 你的 Linux 设备全是 x86_64，NJU 的架构限制不影响。

**各系统原理（这是最需要按平台分支的部分）：**

#### Ubuntu (apt) — deb822 格式

- 24.04+ 配置文件：`/etc/apt/sources.list.d/ubuntu.sources`（**DEB822 格式**）
- 版本代号：24.04=`noble`，26.04=`resolute`
- 传统 `/etc/apt/sources.list` 仅作兼容

一键替换（幂等，推荐写法——按域名正则替换，不依赖原值）：

```bash
# $MIRROR 为镜像站 base URL，默认 https://mirrors.ustc.edu.cn
sudo sed -i -E 's@(https?://[a-z0-9.-]+\.ubuntu\.com|https?://mirrors\.[a-z.]+)@'"$MIRROR"'@g' \
    /etc/apt/sources.list.d/ubuntu.sources
sudo apt update
```

**⚠️ `-security` 源需决定**：镜像站同步有延迟，安全更新可能滞后。上面的正则会**连 `noble-security` 一起替换**。
- 若接受延迟（推荐用于内网/校园网统一）：保持原样即可。
- 若要保留官方 security：把正则收窄为只匹配非 security 的 URIs 行，例如
  `sed -i -E '/Suites:.*-security/! s@https?://[^[:space:]]*ubuntu\.com@'"$MIRROR"'@' ubuntu.sources`（按实际文件结构调整）。
- **实测**：本机 `ubuntu.sources` 里 `noble-security` 也已指向 USTC（见 §1.8），属于"全替换"状态。

#### Fedora (dnf5) — ⚠️ Fedora 45 有 breaking change

| 版本 | 发行版自带 repo 文件位置 | GPG key 位置 |
|---|---|---|
| Fedora 44 | `/etc/yum.repos.d/*.repo` | `/etc/pki/rpm-gpg/` |
| **Fedora 45** | **`/usr/share/dnf5/repos.d/*.repo`**（`/etc/yum.repos.d/` 变空） | `/usr/share/pki/rpm-gpg/` |

**正确改法（唯一推荐，dnf5 覆盖层）：**

```bash
sudo dnf5 config-manager setopt \
    fedora.baseurl="$MIRROR/fedora/releases/\$releasever/Everything/\$basearch/os/" \
    fedora.metalink= \
    updates.baseurl="$MIRROR/fedora/updates/\$releasever/Everything/\$basearch/" \
    updates.metalink=
sudo dnf clean all && sudo dnf makecache
```

三个必须记住的细节：

1. `$releasever` **必须用单引号**（或用双引号 + `\$` 转义），否则会被 shell 展开成空字符串导致 URL 损坏
2. `metalink=` **不能省略**——基础层 `fedora.repo` 的 metalink 是启用的，不置空则 dnf 优先走 metalink，你的 baseurl 形同虚设
3. 写入的是 `/etc/dnf/repos.override.d/99-config_manager.repo`，文件头写着 "Do not modify this file manually"，**手改会被下次 config-manager 覆盖**

**验证是否真的生效**（dnf5 不告诉你连的哪个地址）：

```bash
sudo rm -rf /var/cache/libdnf5/fedora-* /var/cache/libdnf5/updates-*
sudo dnf makecache --repo=fedora --repo=updates
# 国内镜像 5–9 MiB/s；官方 metalink 通常只有几百 KB/s
```

**Fedora 45 需要先装 dnf5-plugins**：`sudo dnf install dnf5-plugins`（config-manager 拆出去了）

#### Homebrew (macOS)

```bash
# USTC / TUNA：两个都设（brew 4.0+ 默认 INSTALL_FROM_API，不用 clone core）
export HOMEBREW_API_DOMAIN="$MIRROR/homebrew-bottles/api"
export HOMEBREW_BOTTLE_DOMAIN="$MIRROR/homebrew-bottles"

# NJU：只设 BOTTLE_DOMAIN（NJU 无 /api 端点）
export HOMEBREW_BOTTLE_DOMAIN="$MIRROR/homebrew-bottles"
```

可选项：

| 变量 | 作用 | 是否需要 |
|---|---|---|
| `HOMEBREW_API_DOMAIN` | JSON API 元数据镜像 | ✅ 强烈建议（NJU 除外） |
| `HOMEBREW_BOTTLE_DOMAIN` | 预编译二进制镜像（legacy flat） | ✅ 强烈建议 |
| `HOMEBREW_ARTIFACT_DOMAIN` | OCI 结构的新方案（4.5+ 测试中） | ⚠️ 二选一，先移除上面的 BOTTLE_DOMAIN |
| `HOMEBREW_BREW_GIT_REMOTE` | brew 本体 git remote | 仅在需要 `brew cat` 等开发命令时 |
| `HOMEBREW_CORE_GIT_REMOTE` | homebrew-core git remote | 同上 |
| `HOMEBREW_PIP_INDEX_URL` | pip 镜像 | 建议 |

**恢复官方源：**

```bash
unset HOMEBREW_API_DOMAIN HOMEBREW_BOTTLE_DOMAIN HOMEBREW_ARTIFACT_DOMAIN
brew tap --custom-remote homebrew/core https://github.com/Homebrew/homebrew-core.git
brew tap --custom-remote homebrew/cask https://github.com/Homebrew/homebrew-cask.git
```

#### 换源工具选型

**决策：自研**（并入 CLI 工具的 `mirror` 子命令），镜像站固定为 `ustc`（默认）/ `tuna` / `nju` 三选一。

| 方案 | 语言 | 覆盖范围 | 评价 |
|---|---|---|---|
| **自研（并入 CLI 工具）** | Go + Bash | 精确可控 | ✅ **采纳**。三套逻辑（deb822 / dnf5 override / brew env）都不复杂，但**必须自己正确处理 Fedora 45 的 repo 迁移** |
| LinuxMirrors (superhumanito/LinuxMirrors) | Bash 单文件 6000+ 行 | Ubuntu/Fedora/Arch/… 全家桶 | ⚠️ 功能全但黑盒，Fedora 45 路径变更后很可能失效 |
| ChangeMirrors (chuzhongyun/ChangeMirrors) | Bash 模块化 | Ubuntu 14–26, Fedora 30–**44** | ❌ 明确不支持 Fedora 45 |
| apt-mirror (self4m/apt-mirror) | Go | 仅 apt，deb822 | ⚠️ 只解决 apt 一半 |

**自研的 CLI 接口设计：**

```bash
bootup mirror --list                 # 列出可选镜像站
bootup mirror --provider ustc        # 切换（默认 ustc）
bootup mirror --provider tuna
bootup mirror --provider nju
bootup mirror --official             # 切回官方源
bootup mirror --restore              # 从备份恢复
bootup mirror --status               # 显示当前生效的源
bootup mirror --dry-run              # 预演（不写盘）
```

**镜像站配置落点：**

| 系统 | 写入位置 | 形式 |
|---|---|---|
| Ubuntu | `/etc/apt/sources.list.d/ubuntu.sources` | deb822，sed 替换 URIs |
| Fedora | `/etc/dnf/repos.override.d/99-config_manager.repo` | `dnf config-manager setopt`（**不要手写此文件**） |
| Homebrew | `~/.config/fish/conf.d/mirror.fish` | `set -gx HOMEBREW_*_DOMAIN`（持久化，不污染 shell rc） |

> **持久化位置的选择**：Homebrew 的镜像变量写进 `~/.config/fish/conf.d/mirror.fish`（fish 的标准 conf.d 目录），而不是 `~/.zshrc`/`~/.bash_profile`——这样切 shell 不用改两处，且 `bootup mirror` 能统一管理。

### 3.5 init.sh — 历史参考（**已决定废弃，不改造**）

> ⚠️ **决策：不需要 `init.sh`。** 将**重新创建** CLI 工具的 shell 脚本层（`shell/` 目录，见 §5.5）。
> 现有 `init.sh` 的定位降级为**事实来源**：从中提取"已被验证可行的安装步骤"，不再直接维护。

**现有 init.sh 的可复用资产（提取进新项目的 shell 层）：**

| 段落 | 内容 | 迁移去向 |
|---|---|---|
| §1 | APT 镜像源切换（USTC，deb822 + 传统格式双分支，自动检测 codename） | `shell/mirrors.sh` 的 apt 分支 |
| §2 | 基础包清单（26 个包：build-essential/gcc/make/cmake/curl/git/...） | `tools.toml` 的 `package` 段（§5.5.3） |
| §3 | 代理函数（proxy/unproxy/proxy-apt-update，端口 7897） | `shell/proxy.sh` → 生成 fish 版（§3.6 已完成并实测） |
| §4 | mise 安装 + bash 激活 | `tools.toml` 的 mise 条目 + `shell/` 的 fish 激活片段 |
| §5 | Node.js via `mise use -g node@latest` | `tools.toml` 的 `[tools]` 段 |
| §6-8 | Pi Agent 安装 + providers + 6 个扩展 | ⬇️ **Pi 降级为可选，插件安装步骤移除**；**凭证改为交互式输入**（见 §4.9） |
| §9 | WSL systemd + sshd + `/run/sshd` tmpfiles 修复 | ✅ **保留**，迁到 `shell/wsl-systemd.sh`，仅在 WSL 检测命中时执行 |

**现有 init.sh 的问题（记录备查，已在新设计中规避）：**

| 问题 | 规避方式 |
|---|---|
| 只支持 WSL Ubuntu | 新工具的 `internal/detect` 覆盖 macOS / Ubuntu / Fedora / WSL |
| Bash + `.bashrc` | 目标 shell 是 fish，配置写在 `~/.config/fish/` |
| **硬编码 API Key** | ❌ **彻底废弃**。新工具只做交互式提问，密钥永不进代码库（§4.9） |
| WSL sshd 逻辑硬编码 | 收敛为 `shell/wsl-systemd.sh`，按 `is_wsl` 条件调用 |
| 9 步线性流程 | 拆成独立子命令 + `--profile` 分层 |

**未来 CLI 工具的目录结构建议（替代 init.sh，Shell + Go 混合）：**


```
bootup/                     # 新 CLI 工具项目（独立于 init.sh）
├── go.mod                  # module git@gitee.com:tao2333/bootup.git
├── cmd/bootup/main.go      # CLI 入口（Cobra 或 urfave/cli）
├── internal/
│   ├── detect/             # OS 家族 / 发行版 / VERSION_ID / codename / arch / WSL / 桌面会话
│   ├── gate/               # 版本闸门：查询仓库候选版本 + 比对 min_version
│   ├── manifest/           # 已安装状态（~/.local/state/bootup/manifest.json）
│   ├── mirror/             # apt(deb822) / dnf5(override) / brew(env) 三套镜像逻辑
│   ├── installer/          # apt / dnf / brew / tarball / install.sh 执行器
│   ├── exporter/           # mise.toml / Brewfile / shell 导出器（§5.5.7）
│   ├── secret/             # 凭证交互输入（不回显、强制 600、日志脱敏）
│   └── tui/                # Bubble Tea 交互层（勾选、进度、闸门可视化）
├── shell/                  # Bash 编排层（可读、可审计）
│   ├── detect.sh
│   ├── mirrors.sh
│   ├── install.sh
│   ├── proxy.sh            # → 生成 fish 版（§3.6）
│   ├── wsl-systemd.sh      # WSL systemd + sshd（§5 P3）
│   └── fish/               # conf.d 片段（starship / mise / proxy / mirror）
├── tools.toml              # 工具清单（见 §5.5.3 数据模型）
└── docs/TOOLCHAIN.md       # 本文档
```

**仓库信息：**

| 项 | 值 |
|---|---|
| 远程地址 | `git@gitee.com:tao2333/bootup.git` |
| 托管 | **Gitee**（先用 Gitee，后续可加 GitHub 镜像 remote） |
| SSH 密钥 | `~/.ssh/id_ed25519_gitee`（ED25519，无 passphrase，供自动化使用） |
| 指纹 | `SHA256:Q9rsSwA6XiFSx5YaS0zdlVn32pHkmF9QOrcHON+EmJ4` |
| SSH 配置 | `~/.ssh/config` 已加 `Host gitee.com` 条目，`IdentitiesOnly yes` |

**建议的 remote 布局（Gitee 为主 + GitHub 镜像）：**

```bash
git remote add origin  git@gitee.com:tao2333/bootup.git
git remote add github git@github.com:tao2333/bootup.git   # 后续需要时再加
```

**包清单建议**（从现有 init.sh 提取 + 补充跨平台部分）：

| 用途 | Debian/Ubuntu | Fedora | macOS (brew) |
|---|---|---|---|
| 编译工具链 | `build-essential gcc g++ make cmake pkg-config` | `gcc gcc-c++ make cmake pkgconf-pkg-config` | CLT + `make cmake pkg-config` |
| 网络 | `curl wget git gnupg ca-certificates` | 同 | `curl wget git gnupg` |
| 解压 | `unzip zip tar xz-utils` | `unzip zip tar xz` | `unzip` |
| 文本/搜索 | `ripgrep fd-find less tree` | `ripgrep fd-find less tree` | `ripgrep fd less tree` |
| 编辑器支持 | `build-essential` (tree-sitter) | `gcc` | CLT |
| 进程/监控 | `htop btop` | `htop btop` | `htop btop` |
| 网络工具 | `net-tools iputils-ping dnsutils iproute2` | `iproute bind-utils` | — |
| 编辑器 | `vim neovim` | `vim neovim` | `neovim` |
| 杂项 | `lsb-release software-properties-common openssh-client` | `file-roller` | `file-roller` |
| **LazyVim 依赖** | `ripgrep fd-find lazygit tree-sitter-cli curl unzip` | `ripgrep fd lazygit tree-sitter-cli curl unzip` | 同左 |

### 3.6 代理配置迁移（bash → fish，端口可配置）

**决策：迁移，端口可选，默认 `7897`。**

#### bash 原版（init.sh §3）→ fish 版的语法映射

| bash | fish | 说明 |
|---|---|---|
| `export VAR=val` | `set -gx VAR val` | `-g` 全局，`-x` 导出到子进程 |
| `unset VAR` | `set -e VAR` | fish 用 `set -e` 擦除变量 |
| `function f() { ... }` | `function f ... end` | fish 用 `end` 收尾 |
| `if [ -n "$X" ]` | `if test -n "$X"` | fish 用 `test` 而非 `[` |
| `echo "✅ ..."` | `echo "✅ ..."` | 相同；fish 原生支持 emoji |

#### fish 实现（`~/.config/fish/conf.d/proxy.fish`）

```fish
# 代理配置 —— 端口可配置，默认 7897
# 优先级：proxy 命令的实参 > 环境变量 DEV_PROXY_PORT > 默认值 7897
if not set -q DEV_PROXY_PORT
    set -gx DEV_PROXY_PORT 7897
end

function proxy --description "启用代理 (proxy [port])"
    set -l port $argv[1]
    if test -z "$port"
        set port $DEV_PROXY_PORT
    end
    set -gx DEV_PROXY_PORT $port
    set -gx http_proxy  "http://127.0.0.1:$port"
    set -gx HTTP_PROXY  "http://127.0.0.1:$port"
    set -gx https_proxy "http://127.0.0.1:$port"
    set -gx HTTPS_PROXY "http://127.0.0.1:$port"
    set -gx all_proxy   "socks5://127.0.0.1:$port"
    set -gx ALL_PROXY   "socks5://127.0.0.1:$port"
    set -gx no_proxy    "localhost,127.0.0.1,::1"
    set -gx NO_PROXY    "localhost,127.0.0.1,::1"
    echo "✅ Proxy ON (HTTP: $port, SOCKS5: $port)"
end

function unproxy --description "关闭代理"
    set -e http_proxy HTTP_PROXY https_proxy HTTPS_PROXY all_proxy ALL_PROXY no_proxy NO_PROXY
    echo "❌ Proxy OFF"
end

function proxy-apt-update --description "apt update 走代理"
    sudo apt -o Acquire::http::Proxy="http://127.0.0.1:$DEV_PROXY_PORT/" \
             -o Acquire::https::Proxy="http://127.0.0.1:$DEV_PROXY_PORT/" update
end

function proxy-dnf-update --description "dnf makecache 走代理"
    sudo dnf --setopt=proxy="http://127.0.0.1:$DEV_PROXY_PORT/" clean all
    sudo dnf --setopt=proxy="http://127.0.0.1:$DEV_PROXY_PORT/" makecache
end
```

用法：

```fish
proxy              # 用默认端口 7897
proxy 7890         # 临时换端口
unproxy            # 关闭
proxy-apt-update   # 仅让 apt update 走代理（不影响全局环境变量）
proxy-dnf-update   # dnf 走代理
```

**✅ 已实测验证（fish 4.9.3，Fedora 45）：**

```console
$ fish --no-execute proxy.fish        # 语法检查
$ fish -c 'source proxy.fish; proxy'
✅ Proxy ON (HTTP: 7897, SOCKS5: 7897)
$ fish -c 'source proxy.fish; proxy 7890; echo $http_proxy'
http://127.0.0.1:7890                  # 换端口生效
$ fish -c 'source proxy.fish; proxy; unproxy; echo "[$http_proxy] [$DEV_PROXY_PORT]"'
[] [7897]                              # 代理变量已清空，DEV_PROXY_PORT 保留 ✅
```

#### 各包管理器的代理配置方式（**没有一个通用开关**）

| 工具 | 是否读 `http_proxy`/`https_proxy` | 额外配置 |
|---|---|---|
| curl / wget / git | ✅ | 无 |
| brew (macOS) | ✅ 读 `http_proxy`/`https_proxy` | ⚠️ **不读 `all_proxy`** |
| apt | ❌ | `Acquire::http::Proxy` / `Acquire::https::Proxy`（见 `proxy-apt-update`） |
| dnf5 | ❌ | `--setopt=proxy=...` 或 `/etc/dnf/dnf.conf` 的 `proxy=` |
| npm | ❌ | `npm config set proxy http://127.0.0.1:7897` + `npm config set https-proxy ...` |
| pip | ❌ | `PIP_PROXY=http://127.0.0.1:7897` 或 `~/.config/pip/pip.conf` |
| cargo | ❌ | `~/.cargo/config.toml` 的 `[source.crates-io] replace-with` |
| go | ❌ | `GOPROXY`（国内用 `https://goproxy.cn,direct`，与 HTTP 代理是两回事） |
| mise | ✅ 读 `https_proxy` | 下载工具时生效 |

#### 关键坑

| # | 坑 | 规避 |
|---|---|---|
| 1 | **`sudo` 默认清空环境变量** | `sudo` 执行的命令（如 `apt install`）**不会走代理**。解决：① 用 `sudo -E`；② 在 `/etc/sudoers.d/` 加 `Defaults env_keep += "http_proxy https_proxy HTTP_PROXY HTTPS_PROXY all_proxy ALL_PROXY no_proxy NO_PROXY"`；③ 用 `proxy-apt-update` 这类显式传参的函数 |
| 2 | **fish 变量作用域**：函数内 `set` 默认是函数局部 | 必须用 `set -gx` 才能影响当前 shell 会话和子进程 |
| 3 | `set -e` 擦除变量后，`$DEV_PROXY_PORT` 为空 | `unproxy` 只擦代理变量，**不要擦 `DEV_PROXY_PORT`** |
| 4 | 部分工具只认 `HTTP_PROXY`（大写）或只认小写 | **大小写都设**（如上） |
| 5 | `all_proxy` 用的是 `socks5://` 而 `http_proxy` 是 `http://` | 保持和 init.sh 一致：HTTP 走 http，SOCKS 走 socks5 |
| 6 | WSL2 的代理指向 Windows 主机 | ✅ **你的环境是 mirrored network**：WSL2 内 `127.0.0.1` 即 Windows 主机，**直接指 7897 或用户指定端口即可，无需 host IP**。⚠️ 若将来切回 NAT 模式，需改用 `$(ip route show default | awk '{print $3}')` 或在 `%UserProfile%\.wslconfig` 开启 `localhostForwarding=true` |

---

## 4. 可选工具规格（P2/P3）

### 4.1 homebrew — macOS 最先安装（**必须**）

| 维度 | 内容 |
|---|---|
| 官方 install.sh | ✅ `/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"` |
| 前置 | `xcode-select --install`（Command Line Tools），脚本也会自动检测并提示 |
| macOS ARM prefix | `/opt/homebrew` |
| Linux prefix | `/home/linuxbrew/.linuxbrew`（**不建议统一用它**，见 §6.3） |
| 镜像安装 | `export HOMEBREW_BREW_GIT_REMOTE="https://mirrors.ustc.edu.cn/brew.git"` 后再跑 install.sh |
| 权限 | macOS ARM 默认免 sudo（`/opt/homebrew` 由用户拥有）；Intel 是 `/usr/local` 需要 sudo |

### 4.2 mise — 运行时管理（**必须**）

| 维度 | 内容 |
|---|---|
| 官方 install.sh | ✅ `curl -fsSL https://mise.run \| sh` → `~/.local/bin/mise` |
| **fish 专用端点** | ✅ `curl -fsSL https://mise.run/fish \| sh` — 直接写入 `~/.config/fish/config.fish` 的激活语句 |
| macOS | `brew install mise`（⚠️ Homebrew 是**源码编译**，二进制更大更慢；官方推荐 mise.run） |
| Ubuntu 22.04+ | `sudo apt install -y extrepo && sudo extrepo enable mise` |
| Ubuntu 26.04+ | `sudo add-apt-repository -y ppa:jdxcode/mise` |
| Fedora 43+ | `sudo dnf copr enable jdxcode/mise && sudo dnf install mise` |
| fish 激活 | `~/.config/fish/conf.d/mise.fish`：`mise activate fish \| source` |
| 价值 | **可以用 `mise use -g opencode` 装 opencode**，也可以统一管 node/python/go/rust 的版本 |
| 坑 | 一台机器只用一个安装方式；两个副本在 PATH 里会导致跑到旧版。安装后跑 `mise doctor` 验证 |

### 4.3 opencode — AI 编码 Agent

| 维度 | 内容 |
|---|---|
| 官方 install.sh | ✅ `curl -fsSL https://opencode.ai/install \| bash` → `$HOME/.opencode/bin`（可用 `OPENCODE_INSTALL_DIR` / `XDG_BIN_DIR` / `$HOME/bin` 覆盖） |
| v2 | `curl -fsSL https://opencode.ai/v2/install \| bash` |
| brew | `brew install anomalyco/tap/opencode-v2`（✅ **推荐**，总是最新）<br>`brew install opencode`（Homebrew 官方 formula，更新频率低） |
| npm | `npm i -g @opencode/cli@latest` |
| mise | `mise use -g opencode` |
| pacman | `sudo pacman -S opencode` / `paru -S opencode-beta` |
| apt/dnf | ❌ 官方无包 |
| 坑 | 仓库已从 `sst/opencode` 迁移到 **`anomalyco/opencode`**，tap 名有 `opencode` 和 `opencode-v2` 两种，脚本里要写对 |

### 4.4 gh — GitHub CLI

| 维度 | 内容 |
|---|---|
| macOS | `brew install gh` |
| Ubuntu | **官方 apt repo**（强烈建议）：<br>`deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main`<br>⚠️ Ubuntu universe 自带版本落后约 2 年（2.46.0 vs 上游 2.96+） |
| Fedora 44/45 | `dnf install gh` → 2.97.0 / 2.104.0（✅ 够新） |
| Fedora 要最新版 | `sudo dnf install dnf5-plugins`<br>`sudo dnf config-manager addrepo --from-repofile=https://cli.github.com/packages/rpm/gh-cli.repo`<br>`sudo dnf upgrade gh` |
| ⚠️ dnf5 vs dnf4 语法 | Fedora 45（dnf5）用 `addrepo --from-repofile=`<br>RHEL9/Rocky（dnf4）用 `--add-repo` |
| 坑 | 安装 GitHub repo 时 GPG key 提示必须**全部接受**，否则整个事务回滚 |

### 4.5 btop — 资源监控

| 维度 | 内容 |
|---|---|
| 全平台 | `brew install btop` / `apt install btop` / `dnf install btop` |
| GitHub Release | `btop-(VER)-(ARCH)-(PLATFORM).tbz`，**Linux 是 musl 静态编译**（内核 ≥ 2.6.39） |
| 附加权限 | Intel GPU / CPU 功耗监控需要：`sudo make setcap` 或 `sudo make setuid` |
| 用途 | LazyVim 侧栏、CLI 环境的 top 替代 |

### 4.6 zoxide — 智能目录跳转

| 维度 | 内容 |
|---|---|
| 全平台 | `brew install zoxide` / `apt install zoxide` / `dnf install zoxide` |
| fish 激活 | `zoxide init fish \| source` |
| 用途 | `z <关键词>` 跳目录，替代 `cd` |
| 坑 | 不建议再 `alias cd=z`，会破坏预期行为 |

### 4.7 qemu — 虚拟机模拟

| 维度 | 内容 |
|---|---|
| macOS | `brew install qemu` → 11.1.4，含**全部**模拟器；**OVMF 固件已内置**，不用单独装 |
| Ubuntu | `apt install qemu-system-x86 qemu-utils`（arm64 用 `qemu-system-arm`，其他架构 `qemu-system-misc`/`qemu-system-ppc`） |
| Fedora | `dnf install qemu-kvm qemu-img` 或 `dnf install qemu-system-x86 edk2-ovmf` |
| 加速 | macOS HVF / Linux KVM；**WSL2 无加速**（除非嵌套虚拟 + 特殊内核），性能约慢 5-10 倍 |
| 权限 | Linux 需 `kvm` 组 + `/dev/kvm`：`sudo usermod -aG kvm $USER` |

### 4.8 rex — 终端复用器 / 远程会话管理（**superlogical.com/rex**）

> ✅ 已确认是 [superlogical.com/rex](https://www.superlogical.com/rex/docs/automate/cli)（不是 rexrun-dev 的同名项目）。

**它是什么**：终端复用器 + 远程主机管理。Linux 侧跑 server，macOS 侧用 GUI 客户端通过 `ssh://` 连过去。

| 维度 | 内容 |
|---|---|
| **macOS (M1)** | ✅ **Rex for Mac GUI App**（独立下载，不是 CLI 安装）。客户端 + 会话/分屏管理 + "Add Remote Host…" |
| **Ubuntu 桌面 (U1)** | ✅ `.deb`（官方 install.sh 加 apt repo）或 `--tarball` 只装二进制 |
| **Ubuntu WSL2 (U2)** | ✅ 同上。⚠️ `rex server install` 需要 **systemd**（你现有 init.sh 已开启 `/etc/wsl.conf` 的 `systemd=true`）✅ |
| **Fedora 桌面 (F1)** | ✅ `.rpm`（官方 install.sh 加 dnf repo）或 `--tarball` |
| **Fedora WSL2 (F2)** | ✅ 同上，同样需要 systemd 才能跑常驻 server |
| 官方 install.sh | ✅ `curl -fsSL https://pkgs.superlogical.com/rex/install.sh \| sh`（Linux 专用） |
| 安装方式 | 默认：往 apt/dnf/zypper/pacman/apk 加 Rex 仓库并装 `rex` 包 → 随系统更新<br>`--tarball`：只装二进制到 `/usr/local/bin`，不装服务、无自动更新<br>`--channel stable\|preview\|snapshot`：选发布通道<br>`--dry-run`：打印所有命令不执行 |
| 系统要求 | x86-64 (需 SSE4.2) 或 ARM64；glibc **≥ 2.26**（Ubuntu 18.04+ / RHEL 8+ ✅）；Alpine 需 musl 3.21+；init 需 systemd 或 OpenRC（仅 server 模式要求，`rex` 命令本身不需要） |
| 你的环境 glibc | Ubuntu 24.04 = 2.39 ✅，Fedora 44/45 = 2.40+ ✅，**全部满足** |
| NixOS | ❌ 无官方仓库，install.sh 会说明并退出（不在你的范围内） |

**fish 集成（必须加，否则 `rex` 不在 PATH）**：

```fish
# ~/.config/fish/conf.d/rex.fish
if set -q REX_BIN_DIR
    fish_add_path --path --prepend --move $REX_BIN_DIR
end
```

> Rex 打开终端时会把 server 的 `rex` 目录放到 PATH 最前，并设 `REX_BIN_DIR`。如果你的 shell 配置用固定列表覆盖 PATH，`rex` 会被踢掉。
> 坑：不要把 `REX_BIN_DIR` 写进 `home.sessionPath` 之类的静态 PATH 变量——在 Rex 之外该变量为空，会往 PATH 里插一个空路径。

**常用命令**：`rex ls`（列会话）、`rex session inspect`、`rex block inspect`、`rex help`、`rex server install`（Linux 个人服务器开机自启，免 sudo）

⚠️ **供应链提醒**：默认安装方式会引入第三方 apt/dnf 仓库。若要更保守，用 `--tarball` 装二进制，但会失去自动更新。

### 4.9 Pi Agent — AI 编码 Agent（**可选，不装插件，凭证交互式输入**）

| 维度 | 内容 |
|---|---|
| 全平台 | ✅ npm：`npm install -g @earendil-works/pi-coding-agent` |
| 前置 | 需要 Node.js（用 `mise use -g node@latest` 装） |
| 插件 | ❌ **不安装**（用户指定）。现有 init.sh 第 8 步的 6 个扩展全部跳过 |
| **凭证** | ✅ **由用户在交互中输入，工具不预设、不写入代码库**<br>见下方交互流程 |
| 配置路径 | `~/.pi/agent/auth.json`（权限 600） |
| 跨平台通用 | ✅ 路径一致 |

**凭证交互流程（绝不硬编码）：**

```
$ bootup secret set pi.minimax-cn
? Provider : pi.minimax-cn
? API Key  : sk-xxxxx...              ← 交互输入，不回显
✔ 已写入 ~/.pi/agent/auth.json (mode 600)

# 读取时从 stdin 静默输入（不回显、不进 shell history）
$ bootup secret set pi.opencode-go --stdin
```

**安全约束（写进代码的硬性规则）：**

| # | 规则 |
|---|---|
| 1 | **密钥永不进 Git**：工具不提供"把密钥写进仓库"的能力；`tools.toml` 里只有 provider 名字，没有 key 字段 |
| 2 | **写入时终端不回显**：`term.ReadPassword(int(os.Stdin.Fd()))`，避免进 history / scrollback |
| 3 | **文件权限强制 600**：`os.WriteFile(path, data, 0o600)`，写完再显式 `os.Chmod` 修正（防 umask 影响） |
| 4 | **目录权限 700**：`~/.pi/agent/` 一并 chmod 700 |
| 5 | **日志脱敏**：任何 debug 输出、错误信息、manifest 快照都不得包含 key 原文 |
| 6 | **幂等合并**：已有 `auth.json` 时只更新指定 provider，不覆盖其他条目 |
| 7 | **支持 keyring**：可选走系统 keychain（macOS `security` / Linux `secret-tool`），进一步减少落盘 |

**推荐安装流程（写入 CLI 工具时）：**

```
1. mise install node                # 先有 Node
2. npm i -g @earendil-works/pi-coding-agent
3. bootup secret set pi.<provider>   # 交互式输入，工具只管写文件和权限
```

---

## 5. 优先级列表

> 优先级定义：
> **P0** = Bootstrap 前置，没有它装不了别的
> **P1** = 基础工具，所有设备统一安装，配置跨平台共享
> **P2** = 常用可选，绝大多数场景会用到
> **P3** = 按需安装，有明确触发场景才装

### P0 — Bootstrap 前置

| 序号 | 工具 | macOS | Ubuntu | Fedora | 备注 |
|---|---|---|---|---|---|
| 0.1 | Command Line Tools | ✅ `xcode-select --install` | — | — | Homebrew 依赖 |
| 0.2 | **Homebrew** | ✅ install.sh | ❌ | ❌ | macOS 最先装（用户指定） |
| 0.3 | curl / wget / tar / git / ca-certificates | ✅ brew | ✅ apt | ✅ dnf | 所有 install.sh 的前提 |
| 0.4 | 编译工具链 | CLT | ✅ `build-essential gcc g++ make cmake` | ✅ `gcc gcc-c++ make cmake` | tree-sitter / lazyvim 依赖 |
| 0.5 | 镜像源切换 | ✅ brew env | ✅ deb822 | ✅ dnf5 override | **必须最先执行**，否则后面全慢 |
| 0.6 | 系统 shell 工具链 | — | `openssl` | `openssl` | rex / gh 装仓库时要 |

### P1 — 基础工具（所有设备统一，配置共享）

| 序号 | 工具 | macOS | Ubuntu 24.04 | Ubuntu 26.04 | Fedora 44/45 | 配置路径 | 跨平台通用 |
|---|---|---|---|---|---|---|---|
| 1.1 | **fish** | brew 4.9.3<br>⚠️ 系统 3.7.1 勿用 | apt 3.7.1 | apt 4.2.1 | dnf 4.x | `~/.config/fish/` | ✅ |
| 1.2 | **starship** | brew | ⚠️ **无 apt 包**<br>→ install.sh | apt 1.22.1 | dnf / COPR | `~/.config/starship.toml` | ✅ **唯一一份** |
| 1.3 | **Nerd Font** | brew cask | 手动装字体 | 手动 | 手动 | 字体目录 | ✅ |
| 1.4 | **neovim** | brew 0.12.x | ⚠️ apt 0.9.5<br>→ **GitHub Release** | apt 0.11.6<br>（建议仍用 tarball） | dnf 0.12.6 | `~/.config/nvim/` | ✅ |
| 1.5 | **LazyVim** | git clone | git clone | git clone | git clone | `~/.config/nvim/` | ✅ |
| 1.6 | 基础开发工具 | brew | apt | apt | dnf | — | ❌ 包名不同 |
| 1.7 | tree-sitter / ripgrep / fd / lazygit / curl / unzip | brew | apt | apt | dnf | — | ❌ fd 名字不同 |
| 1.8 | **代理配置** | `~/.config/fish/conf.d/proxy.fish` | 同左 | 同左 | 同左 | fish 函数 | ✅ **已从 bash 迁移，端口可选默认 7897**（§3.6） |
| 1.9 | **镜像源配置** | `~/.config/fish/conf.d/mirror.fish` | `/etc/apt/sources.list.d/ubuntu.sources` | `/etc/dnf/repos.override.d/` | 同左 | 镜像站 ID | ✅ **USTC 默认，可选 TUNA/NJU**（§3.4） |

### P2 — 常用可选

| 序号 | 工具 | macOS | Ubuntu | Fedora | 备注 |
|---|---|---|---|---|---|
| 2.1 | **mise** | mise.run<br>（brew 源码编译慢） | mise.run / extrepo / PPA | mise.run / COPR | **用户指定必装**；`curl https://mise.run/fish \| sh` |
| 2.2 | **gh** | brew | ⚠️ 官方 apt repo（universe 落后 2 年） | dnf 2.97 / 2.104 ✅ | |
| 2.3 | **zoxide** | brew | apt | dnf | `zoxide init fish` |
| 2.4 | **btop** | brew | apt | dnf | |
| 2.5 | **opencode** | brew tap / install.sh | ⚠️ 仅 install.sh / npm / mise | ⚠️ 同左 | `mise use -g opencode` 可跨平台统一 |

### P3 — 按需

| 序号 | 工具 | macOS | Ubuntu | Fedora | 备注 |
|---|---|---|---|---|---|
| 3.1 | **qemu** | brew（含 OVMF） | apt 分架构包 | dnf | WSL2 无硬件加速 |
| 3.2 | **rex** (superlogical) | ✅ **Rex for Mac GUI App**<br>（独立下载，非 CLI） | ✅ install.sh（.deb）<br>需 systemd 跑 server | ✅ install.sh（.rpm）<br>需 systemd 跑 server | `--tarball` 可只装二进制；`REX_BIN_DIR` 要加进 fish PATH |
| 3.3 | **Pi Agent** | npm | npm | npm | **用户指定：可选、不装插件**。凭证**交互式输入**，永不进代码库（§4.9） |
| 3.4 | **WSL systemd + sshd** | — | ✅ 仅 WSL2 | ✅ 仅 WSL2 | **用户指定保留**。迁到 `shell/wsl-systemd.sh`；含 `/run/sshd` tmpfiles 修复（§3.5） |

---

## 5.5 未来 CLI 工具架构（Shell + Go）

> **本次不实现**，仅记录设计方向。目标是另起一个独立项目，把本文档的安装逻辑产品化（不修改 `init.sh`）。

### 5.5.0 命名：`bootup`（已确定）

**定名：`bootup`** —— 二进制/命令名 `bootup`，仓库 `bootup`，包名 `bootup-cli` / `bootup-dev`（见下方规避策略）。

| 维度 | 说明 |
|---|---|
| 语义 | **"启动开始"** —— 从零把一台裸机带到可用的开发环境。这个词直接描述了工具的**唯一动作**：开机后的第一件事 |
| 长度 | 6 字母，双音节常见英文词，听一遍就会拼，不需要查文档 |
| 组合性 | `bootup init` / `bootup sync` / `bootup doctor` / `bootup mirror` / `bootup proxy` / `bootup secret` —— 每个子命令语义自明 |
| 领域占用 | ⚠️ 仅 2 个冲突，且都是 **1 star 的个人项目**（详见下方冲突表），远好于 `anvil`/`forge` 那种主流工具占名 |
| 风格一致 | 与你现有的 `mole` / `opencode` / `mise` / `rex` / `gh` / `btop` / `zoxide` 同属"短、小写、无具体所指但好记"的一类 |

**⚠️ `bootup` 已有的冲突（2 个，均为小项目）：**

| 占用者 | 规模 | 冲突程度 | 说明 |
|---|---|---|---|
| [`amirkh8006/bootup-cli`](https://github.com/amirkh8006/bootup-cli) | 1 star · 2025-12 创建 | ⚠️ 二进制名相同 | Go + TUI，自动化安装配置 server 应用，**功能域与你高度重叠**（同语言组合、同样目标） |
| [`@btup/bootup`](https://www.skypack.dev/view/@btup/bootup) (npm) | 极小 | ⚠️ npm 命令名相同 | "给开源贡献者的 all-in-one 命令"，克隆 GitHub 仓库用。**与你的目标无关** |

**规避策略（重要）：利用"包名"和"二进制名"是两个独立命名空间**

这是 CLI 工具的通行做法 —— npm 的 `bin` 字段是"命令名 → 文件"的映射表，Debian 也是这么处理 `fd-find` → `fdfind` 的。**注册表上的包名不需要和可执行文件名一致**：

| 用途 | 建议名称 | 说明 |
|---|---|---|
| **二进制 / 命令名** | `bootup` | 用户敲的就是这个 |
| **npm 包名** | `bootup-cli` | 避开 `@btup/bootup` |
| **crates.io 包名** | `bootup-dev` | `kafkade/anvil` 就用过这招（原 `anvil-cli` 因被占用改为 `anvil-dev`，二进制仍叫 `anvil`） |
| **Homebrew** | 自有 tap `bootup-dev/tap` + formula `bootup` | 避开 homebrew-core |
| **Go module** | `github.com/<you>/bootup` | Go 的 module path 与二进制名本就可不同 |

> 这样既保住了你想表达的 "bootup" 这个词，又避开了注册表层的正面冲突。**唯一无法回避的是 PATH 上的二进制同名** —— 但那两个项目都是 1 star 个人项目，实际撞车概率极低。若仍担心，可提供 `bootup` + `bu` 两个可执行名（主名 + 短别名）。

**其他候选（调研记录，避免重复劳动）：**

| 名称 | 占用者 | 说明 |
|---|---|---|
| `anvil` | `0xjuanma/anvil` | **Go + Shell，功能几乎完全重合**（批量装工具 + 配置同步 + 私有 Git 仓库） |
| `forge` | `darwinz/forge`、`rana/forge`、`iancleary/forge`、`crucibledx/forge-cli` | 至少 4 个同类工具 |
| `smithy` | AWS Smithy CLI | AWS 官方，`brew install smithy-cli` 提供 `smithy` 命令 |
| `steward` | `workstation-steward` | macOS 供应链更新工具，提供 `steward` 命令 |
| `graft` | `skssmd/Graft`、`Shaik-Sirajuddin/graft`、`@graftsync/cli` | 3+ 个 |
| `winnow` | `@michaelborck/winnow-cli`、`Farhanward/winnow` | 2 个 |
| `fleet` | `fleetdm/fleet` | 设备管理平台，其 server 二进制就叫 `fleet` |
| `butler` | `butlerdotdev/butler` | K8s 平台 |
| `crucible` | `crucibledx/forge-cli` | SBOM 工具 |

**上线前请用专用工具再查一次**（这些工具专门查跨注册表的命令名冲突）：

| 工具 | 覆盖范围 | 用途 |
|---|---|---|
| [`staked`](https://github.com/bradleydwyer/staked) | **29 个注册表**（npm/PyPI/crates.io/Homebrew/Docker Hub/cocoapods…） | `brew install bradleydwyer/tap/staked` → `staked bootup bootup-cli bootup-dev` |
| [`avail`](https://github.com/knu/avail) | cargo/npm/pypi/gem/debian/homebrew/github/**mise**/nixpkgs… | `cargo install avail-cli` → `avail bootup` |
| [`name-audit`](https://github.com/tasuku43/dev-toolbox/tree/main/tools/name-audit) | Homebrew / apt-file / dnf / npm / PyPI（**查的是可执行文件名**，更准） | `docker run --rm ghcr.io/tasuku43/name-audit:latest bootup` |
| Global Executables | 命令名 → 包 → 生态 的溯源 | 查是否有"包名不同但命令同名"的隐蔽冲突 |

> 💡 另一个值得抄的做法：`beadhive/workspace` 的 ADR 里明确写了"**包名不是可保留的独立资源**"这一原则 —— 结论是"先把包名占住，二进制名放在包内部作为 console-script / cargo bin"。`bootup` 正好适用这个模式。

### 5.5.1 为什么是 Shell + Go 混合

参考 Mole（tw93/Mole）的分层思路——它用 Shell 写"删文件"这类危险逻辑（用户可读、可自行审计），用 Go + Bubble Tea 写磁盘分析器和实时面板（性能与交互要求高）。

| 层 | 语言 | 职责 | 理由 |
|---|---|---|---|
| **编排层** | Bash | 声明式安装步骤、幂等检查、apt/dnf/brew 分发 | 一行 `sed` 就能看懂"要做什么"，用户能自行审计与修改 |
| **交互层** | Go + Bubble Tea | 交互式 TUI：勾选工具、实时进度、版本闸门可视化 | 需要键盘交互、并发、状态机时 Bash 很吃力 |
| **数据层** | TOML | 工具清单 + 版本闸门表 | 与 mise / `mise.toml` 生态一致，人可读可手改 |

**关键设计取舍**：把"决定做什么"的逻辑放在 Shell（可审计），把"怎么做 + 怎么展示"放在 Go（性能与 UX）。这与 Mole 的分层动机完全一致。

### 5.5.2 建议技术栈

| 组件 | 选择 | 说明 |
|---|---|---|
| 语言 | Go 1.26 | 单二进制、静态编译、跨平台 |
| TUI | `charmbracelet/bubbletea` + `lipgloss` | 与 Mole 同款，生态成熟 |
| CLI 框架 | `spf13/cobra` | 子命令 + flag 生态最全 |
| 配置 | `pelletier/go-toml` | 对应 `tools.toml` |
| 模板 | `text/template` | 生成 shell 片段 |
| Shell 层 | Bash + `set -euo pipefail` | 必须过 shellcheck / shfmt |
| 测试 | `bats-core` + `go test` | Shell 与 Go 双轨 |
| Lint | `shellcheck` + `golangci-lint` | |
| 安全 | `gitleaks` + 密钥外置 | 对齐 Mole 的做法 |
| 分发 | Homebrew tap + GitHub Release + install.sh | 三渠道覆盖 macOS/Linux/WSL |

### 5.5.3 核心数据模型（tools.toml，自研）

**设计决策：自研 `tools.toml`**，不直接复用 `mise.toml`。理由：需要 `min_version` / `channels` / `priority` / `shared_config` / `providers` 这些 mise 没有的字段；同时保持 TOML 语法，后续可加导出器生成 `mise.toml` / `Brewfile`。

```toml
# ─────────────────────────────────────────────
# 顶层配置
# ─────────────────────────────────────────────
[settings]
default_profile = "base"          # minimal | base | full
mirror_provider = "ustc"          # ustc (默认) | tuna | nju
proxy_port       = 7897            # 代理端口，可选
state_dir        = "~/.local/state/bootup"

# ─────────────────────────────────────────────
# 镜像站定义（§3.4）
# ─────────────────────────────────────────────
[providers.ustc]
name     = "中国科学技术大学"
apt      = "https://mirrors.ustc.edu.cn/ubuntu"
dnf      = "https://mirrors.ustc.edu.cn/fedora"
brew     = "https://mirrors.ustc.edu.cn/homebrew-bottles"
brew_api = "https://mirrors.ustc.edu.cn/homebrew-bottles/api"   # NJU 无此项

[providers.tuna]
name     = "清华大学 TUNA"
apt      = "https://mirrors.tuna.tsinghua.edu.cn/ubuntu"
dnf      = "https://mirrors.tuna.tsinghua.edu.cn/fedora"
brew     = "https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles"
brew_api = "https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles/api"

[providers.nju]
name     = "南京大学"
apt      = "https://mirrors.nju.edu.cn/ubuntu"
dnf      = "https://mirrors.nju.edu.cn/fedora"
brew     = "https://mirrors.nju.edu.cn/homebrew-bottles"
# brew_api 缺省 → 只设 HOMEBREW_BOTTLE_DOMAIN，API 直连
brew_api = ""

# ─────────────────────────────────────────────
# 代理配置（§3.6）
# ─────────────────────────────────────────────
[proxy]
port     = 7897                    # 可选，默认 7897
host     = "127.0.0.1"
http     = "http://127.0.0.1:7897"
socks5   = "socks5://127.0.0.1:7897"
no_proxy = "localhost,127.0.0.1,::1"

# ─────────────────────────────────────────────
# 工具清单
# ─────────────────────────────────────────────
[[tool]]
name         = "neovim"
priority     = "P1"
min_version  = "0.11.2"            # 版本闸门（§1.5）
upstream     = "https://github.com/neovim/neovim/releases/latest/download"
channels = [
  { os = "linux", type = "tarball", asset = "nvim-linux-{arch}.tar.gz", dest = "~/.local/opt" },
  { os = "macos", type = "tarball", asset = "nvim-macos-{arch}.tar.gz", dest = "~/.local/opt" },
]
package       = { deb = "neovim", rpm = "neovim", brew = "neovim" }
config_path   = "~/.config/nvim"
shared_config = true               # 配置是否跨平台通用

[[tool]]
name        = "starship"
priority    = "P1"
channels = [
  { os = "linux", type = "install_script", url = "https://starship.rs/install.sh" },
]
package       = { deb = "starship", rpm = "starship", brew = "starship" }
config_path   = "~/.config/starship.toml"
shared_config = true

[[tool]]
name         = "fish"
priority     = "P1"
min_version  = "3.4.0"             # starship 支持下限
channels = [
  { os = "linux", type = "install_script", url = "https://mirrors.ustc.edu.cn/fedora" },  # 占位，见下
]
package       = { deb = "fish", rpm = "fish", brew = "fish" }
config_path   = "~/.config/fish"
shared_config = true
post_install  = "shell"            # 设默认 shell / 写 conf.d
```

> ⚠️ 注意 `fish` 那条：fish 没有官方 install.sh，只能走包管理器。`channels` 里的 `type = "install_script"` 仅作结构示意，实际应省略或指向一个"检查并提示"的动作。**清单里允许"某渠道缺失"，由版本闸门决定是否回落到包管理器**（§1.5 决策算法）。

### 5.5.4 状态、幂等与权限

| 概念 | 设计 |
|---|---|
| **状态文件** | `~/.local/state/bootup/manifest.json`，记录每个工具的：来源渠道 / 实际版本 / 安装路径 / 是否需要 sudo / 安装时间 |
| **幂等** | 每步先查状态再决定跳过或重装；全局 `--dry-run` 预演全部变更 |
| **平台探测** | 单一 `internal/detect` 输出结构化信息：OS 家族 / 发行版 / VERSION_ID / codename / arch / 是否 WSL / 是否桌面会话 |
| **版本闸门** | 把 §1.5 的表落成数据；安装前**实时查询仓库候选版本**再决策，而不是硬编码分支 |
| **权限** | 尽量免 sudo；需 sudo 的步骤单独标记，非交互模式用 `--yes` + 明确提示 |
| **镜像源** | 作为独立前置步骤（`bootup mirror`），不与工具安装耦合 |
| **WSL 特化** | `internal/detect` 识别 WSL 后，才启用 systemd / sshd / `/run/sshd` tmpfiles 这类特化逻辑 |

### 5.5.5 本文档 → CLI 实现的映射

| 文档章节 | CLI 实现位置 |
|---|---|
| §1.5 版本闸门表 | `tools.toml` 的 `min_version` + `internal/gate` |
| §1.3 同名不同包名 | `tools.toml` 的 `package` 段（deb/rpm/brew 三键） |
| §3.4 镜像源 | `internal/mirror/{apt,dnf,brew}.go` + `tools.toml` 的 `[providers]` |
| §3.6 代理配置 | `internal/proxy/` → 生成 `~/.config/fish/conf.d/proxy.fish` |
| §3.5 包清单 | `tools.toml` 的 `package` 段 + `profiles` |
| §4 各工具安装 | `internal/installer/{pkg,tarball,script,git}.go` |
| §5 优先级 | `priority` 字段 + `--profile minimal\|base\|full` |
| §5 跨平台通用配置 | `shared_config` 字段 → 走 git 仓库同步，不走模板 |
| §6 陷阱清单 | 安装器内的 `preflight` 前置检查 |
| §4.8 rex | 特殊安装器（Linux server + macOS GUI App 双形态） |
| §4.9 Pi Agent 凭证 | `internal/secret/`（交互输入 + 权限强制 + 日志脱敏） |
| §5.5.7 导出器 | `internal/exporter/{mise,brewfile,shell}.go`（只读、可复现） |

### 5.5.6 与现有 init.sh 的关系

| 项 | 处理 |
|---|---|
| `init.sh` 现有逻辑 | **废弃，不改造**。新工具的 `shell/` 层重新实现，只把已验证的步骤逻辑搬过去 |
| 迁移时机 | 新 CLI 工具成型后，`init.sh` 退化为纯参考 |
| 可直接复用的部分 | §3.5 表中列出的"可复用资产"（镜像源切换、基础包清单、代理函数、WSL sshd 修复） |
| 凭证 | ❌ `init.sh` 第 293–294 行的硬编码 key **彻底废弃**，改为交互式输入（§4.9） |

### 5.5.7 导出器设计（用户指定需要）

`tools.toml` 是唯一真相源，其余格式由导出器生成。**导出器只读，不产生副作用。**

```bash
bootup export mise        # → mise.toml
bootup export brewfile    # → Brewfile（macOS）
bootup export brewfile --platform linux   # → Brewfile.linux（Linuxbrew 可选）
bootup export shell       # → shell/ 下的可执行片段
bootup export all --out ./dist/
```

**各导出目标：**

| 目标 | 生成内容 | 用途 |
|---|---|---|
| `mise.toml` | `[tools]` 段（带版本 pin）+ `[bootstrap.packages]` 段（按 `os=` 分流） | 交给 mise 接管运行时与系统包，纳入你已有的 mise 工作流 |
| `Brewfile` | `brew "..."` / `cask "..."` / `mas "..."` + `if OS.mac?` 条件 | macOS 上直接 `brew bundle` |
| `Brewfile.linux` | 仅 formula（跳过 cask/mas） | Linuxbrew 场景（可选，默认不生成） |
| `shell/` | `install.sh` / `mirrors.sh` / `proxy.sh` / `wsl-systemd.sh` / `fish/*.fish` | 纯 Bash 脚本，可单独审阅和手工执行 |
| `exporters` 扩展 | 未来可加 `nix`、`tf`、`ansible` | 通过注册 `Exporter` 接口扩展 |

**导出规则（重要）：**

| # | 规则 |
|---|---|
| 1 | **导出必须可复现**：同样的 `tools.toml` → 同样的输出（排序固定、模板不引入时间戳/随机值） |
| 2 | **导出的内容是"意图"而非"结果"**：不包含任何密钥、不含机器特定路径 |
| 3 | **版本闸门结果不写入导出**：导出的 `mise.toml` 里 neovim 应是 `neovim@latest` 或 upstream tarball 指令，而不是本机实测的 `0.12.6`（除非 `tools.toml` 显式 pin） |
| 4 | **`OS.mac?` 条件自动生成**：由 `channels[].os` 和 `package.brew` 的存在性推导，无需手写 |
| 5 | **导出后必须可用**：CI 里跑 `bootup export mise && mise trust && mise bootstrap -n` 验证导出的 `mise.toml` 能被 mise 解析 |
| 6 | **导出器自身要有测试**：golden file 测试（输入 toml → 期望输出快照） |

**`tools.toml` → `mise.toml` 的映射示例：**

```toml
# tools.toml
[[tool]]
name = "neovim"
min_version = "0.11.2"
channels = [
  { os = "linux", type = "tarball", asset = "nvim-linux-{arch}.tar.gz" },
]
package = { deb = "neovim", rpm = "neovim" }
```

```toml
# 导出结果 mise.toml
[tools]
neovim = "latest"

[bootstrap.packages]
"deb:neovim" = { os = "linux" }
"rpm:neovim" = { os = "linux" }
```

> 注意：neovim 在 Ubuntu 24.04 上 apt 版本过低（0.9.5 < 0.11.2），导出的 `mise.toml` 只声明了包管理器通道 —— **实际安装仍需由 `bootup` 的版本闸门决策**（走 upstream tarball）。导出器如实反映"想装什么"，闸门决定"怎么装"。

### 5.5.8 安装 / 配置执行器设计（2026-12-06 新增）

> 目标：在 `tools.toml` 里声明"怎么装 + 装完做什么"，由 `bootup` 解析成执行计划并逐步执行。
> 本节是 §5.5.3 数据模型的**扩展**（新增 `[[tool.channel]]` / `[[tool.config]]`），不替换现有字段。

#### 设计动机

一个软件在 macOS / Linux 下通常有 2–4 种安装方式（官方 install.sh / 包管理器 / 上游预编译二进制 / git clone），装完之后还有三类行为：

| 类别 | 例子 | 语义 |
|---|---|---|
| 安装步骤 | `curl ... \| sh`、`brew install`、`tar -xzf` | 让二进制出现在 PATH |
| 一次性配置动作 | LazyVim 备份旧配置、`rm -rf ~/.config/nvim/.git` | 只执行一次，做完即弃 |
| 持久化配置片段 | `starship init fish \| source`、`zoxide init fish \| source` | **必须写入 shell 配置文件**，不是执行一次就结束 |

> ⚠️ 关键区分：`zoxide init fish | source` 在子进程里 `exec` 一次不会有任何持久效果。
> 正确做法是把这行写进 `~/.config/fish/conf.d/zoxide.fish`，由 fish 每次启动时 source。
> 因此执行器必须有 `write` 动作，不能只有 `exec`。

#### 类型化动作（不允许自由 shell 字符串）

| action | 用途 | 关键字段 |
|---|---|---|
| `run` | 一次性命令（备份、删 `.git`） | `argv` + `check` |
| `write` | 写配置文件 / conf.d 片段 | `path` + `template` + `mode` |
| `append_line` | 向 PATH 等配置追加一行 | `path` + `line` |
| `link` | 建软链（`fd`→`fdfind`、`bat`→`batcat`） | `src` + `dst` |
| `script` | 逃生舱：官方 install.sh / `curl \| sh` | `url` + `shell` + `sha256` |

所有命令用 **argv 数组** 表示，不做字符串拼接；`{arch}` / `{os}` / `{home}` 等占位符从白名单展开，避免注入。

#### TOML 数据模型（示例）

```toml
[[tool]]
name = "zoxide"
priority = "P1"
package = { deb = "zoxide", rpm = "zoxide", brew = "zoxide" }

[[tool.channel]]                       # 可多条，由 gate 决定走哪条
os = "linux"
type = "binary"                        # pkg | binary | tarball | install_script | git
url = "https://github.com/ajeetdsouza/zoxide/releases/download/0.11.0"
asset = { x86_64 = "zoxide-0.11.0-x86_64-unknown-linux-musl.tar.gz", arm64 = "zoxide-0.11.0-aarch64-unknown-linux-musl.tar.gz" }
check = "zoxide --version"

[[tool.config]]
when = "post_install"
action = "write"
path = "~/.config/fish/conf.d/zoxide.fish"
template = "zoxide init fish | source"
```

#### 执行流程

```
解析 tools.toml → detect 平台 → gate 定渠道 → 展开 argv/模板 → 生成 plan
  → --dry-run 打印每一步完整命令 → 逐步执行（check 幂等）→ 写 manifest.json → 可选 verify
```

1. **版本闸门优先**：有 `min_version` 的软件必须先查仓库候选版本再定渠道（§1.5）；TOML 里的 `channel` 是候选路径，不是硬编码分支。
2. **幂等**：每个步骤带 `check`（如 `command -v nvim`）；manifest 记录已完成步骤，`--force` 才重跑。
3. **可审计**：`--dry-run` 必须打印每一步将执行的确切命令与写入内容 —— 这是"Shell 编排可审计"原则的底线（§5.5.1）。
4. **安全**：凭证不进 TOML（走 `internal/secret`）；`script` 动作的远程脚本尽量带 `sha256` 校验；日志不回显敏感值。
5. **可移植**：shell 显式指定（`sh` / `bash`），脚本目标 bash 3.2（macOS 自带），不用关联数组 / `${v^^}` / `mapfile`（见 `PORTABILITY-CHECK.md` §1.3）。

#### 二进制安装渠道（`type = "binary"`）

直接下载 GitHub Releases 等上游预编译产物，解压后把单个可执行文件放到 `~/.local/bin`：

- **适合**：gh / btop / zoxide / lazygit / tree-sitter / mise / starship / opencode / nvim
- **注意**：fish 从 4.9.3 起提供 Linux 独立二进制 `fish-{version}-linux-{arch}.tar.xz`；macOS 只有 `.app.zip` / `.pkg`，走 brew（`mise use github:fish-shell/fish-shell` 在 Linux 实测可用）
- **与 `tarball` 的区别**：`binary` 只解出单个可执行文件；`tarball` 解包整个目录（如 neovim）
- 资产名用 `{arch}` / `{os}` 占位，实际命名需按各项目 Releases 实测确认
- 二进制渠道天然满足"全平台同版本"不变量，应优先于包管理器（§6.3 架构决策）

#### 配置步骤归类速查

| 工具 | 是否需要额外配置 | 说明 |
|---|---|---|
| starship | ✅ 写 conf.d | `starship init fish \| source` |
| zoxide | ✅ 写 conf.d | `zoxide init fish \| source` |
| fish | ✅ chsh + conf.d | 自身是 shell，承载其他工具的片段 |
| neovim / LazyVim | ✅ 一次性动作 + PATH | 备份旧配置 → clone starter → `rm -rf .git` → 写 PATH |
| mise | ✅ 写 conf.d | 激活钩子 |
| gh / btop / tree-sitter / lazygit / opencode | ❌ 无 | 纯二进制落到 PATH 即可，无 `init \| source` 需求 |

> 结论：**tree-sitter / lazygit 这类工具确实没有额外配置步骤**，装完二进制能用即可。
> 它们的价值在于给 LazyVim 提供能力（tree-sitter 解析、lazygit 在 nvim 内嵌终端调用），
> 配置发生在 LazyVim 一侧，不需要 bootup 写 shell 片段。

### 5.5.9 mise 包管理能力实测（2026-12-06）

> 验证 `mise use <tool>` 与 `mise use github:owner/repo` 能否作为 bootup 的**统一安装后端**。
> 实测环境：Docker 容器 `ubuntu:24.04` / `ubuntu:26.04` / `fedora:44` / `fedora:45`，
> 每个容器跑 22 个 spec（11 短名 + 11 github backend），mise **2026.12.3**。
>
> ⚠️ 宿主机为 Apple Silicon，容器架构均为 **aarch64**（非 x86_64）；x86_64 资产选择需另行验证。

#### 结果矩阵（四平台完全一致）

| 工具 | `mise use <短名>@latest` | `mise use github:owner/repo@latest` | 解析版本 |
|---|---|---|---|
| neovim | ✅ | ✅ `github:neovim/neovim` | 0.12.7 |
| starship | ✅ | ✅ `github:starship/starship` | 1.27.0 |
| gh | ✅ | ✅ `github:cli/cli` | 2.106.1 |
| btop | ✅ | ✅ `github:aristocratos/btop` | 1.4.8 |
| zoxide | ✅ | ✅ `github:ajeetdsouza/zoxide` | 0.11.0 |
| tree-sitter | ✅ | ✅ `github:tree-sitter/tree-sitter` | 0.27.2 |
| lazygit | ✅ | ✅ `github:jesseduffield/lazygit` | 0.67.0 |
| ripgrep | ✅ | ✅ `github:BurntSushi/ripgrep` | 16.0.0 |
| fd | ✅ | ✅ `github:sharkdp/fd` | 10.5.2 |
| fish | ❌ registry 无短名 | ✅ `github:fish-shell/fish-shell` | 4.9.3 |
| opencode | ❌ npm `postinstall` 退出码 127 | ✅ `github:anomalyco/opencode` | 2.4.5 |

补充验证：

- `mise use aqua:fish-shell/fish-shell@latest` ✅ —— 下载 `fish-4.9.3-linux-aarch64.tar.xz`
- `mise use aqua:anomalyco/opencode@latest` ✅ —— 走预编译包，绕开 npm 的 `postinstall` 失败
- 反例 `mise use github:git/git@latest` ❌ → `no versions found for github:git/git`（源-only 仓库无 release 资产）

失败详情：

| spec | 错误 |
|---|---|
| `fish@latest` | `fish not found in mise tool registry`（短名未注册，但 `aqua:` 前缀可用） |
| `opencode@latest` | `Failed to install npm:@opencode/cli@latest: lifecycle script postinstall failed ... exited with code Some(127)` |
| `github:anomalyco/opencode`（Fedora 45 首次） | 120s 超时（131 MB 包，下载速率约 1 MB/s）；重试 300s 上限后 32s 成功 |

#### 结论

1. **`github:` 后端通用性得到验证**：11/11 有预编译 release 资产的仓库全部成功，自动按 OS/arch 选资产，依赖仅 `curl` + 解压工具。适合作为 §5.5.8 `type = "binary"` 渠道的实现后端，可免去手工维护 asset 名表。
2. **发行版无关**：mise 绕过 apt/dnf，四平台结果零差异。这条路径下 §1.5 版本闸门（如 24.04 的 neovim 0.9.5）**不再触发**，所有平台解析到同一版本，天然满足"全平台同版本"不变量。
3. **短名 registry 有两个坑**：opencode 映射到 npm（最小容器缺构建环境，`postinstall` 挂掉）；fish 只有 `aqua:` 前缀可用，无短名。bootup 应显式用 `aqua:` / `github:` 前缀，不依赖短名。
4. **边界**：无 release 资产的仓库（`git/git` 反例）走不通 `github:` 后端，仍需 install.sh / 包管理器兜底；大体积资产需可配超时。
5. **配置步骤仍需 bootup 自己写**：mise 只负责把二进制放到 PATH，`starship init fish | source` 等 conf.d 片段（§5.5.8）不在其职责内。

> 对架构的影响：可考虑把 `internal/installer` 的 `ChannelPkg` / `ChannelTarball` / `ChannelScript` 收敛为
> "mise 短名或 `aqua:` 前缀" + "`github:` 后端" + "无 release 资产时的兜底"三种路径；
> `internal/gate` 的运行时版本查询在 mise 路径上可简化（版本由 mise 解析），但 Toolchain.md §1.5
> 的包管理器分支仍需保留，用于包管理器兜底路径。


---

## 6. 关键陷阱清单

### 6.1 硬性阻断级

| # | 陷阱 | 影响 | 规避 |
|---|---|---|---|
| 1 | **Ubuntu 24.04 的 neovim 是 0.9.5**，LazyVim 要求 ≥0.11.2 | LazyVim 完全无法启动 | 用 GitHub Release tarball，不用 apt |
| 2 | **Ubuntu 24.04 没有 starship 包** | `apt install starship` 失败 | 用 `starship.rs/install.sh` |
| 3 | **Fedora 45 repo 文件移到 `/usr/share/dnf5/repos.d/`** | 改 `/etc/yum.repos.d/` 全部无效 | 用 `dnf config-manager setopt` 写 override 层 |
| 4 | **`metalink=` 不置空** | 镜像切换"看起来成功"但没生效 | baseurl 和 metalink 必须同时设 |
| 5 | **`$releasever` 用双引号** | shell 展开成空，URL 损坏 | 用单引号 |
| 6 | **macOS 自带 fish 3.7.1** | 版本老，且不在 `/opt/homebrew` 导致 PATH 问题 | brew 装 4.x，`/etc/shells` 加 brew 路径 |
| 7 | **Fedora 44/45 的 `dnf config-manager` 在 `dnf5-plugins` 包** | 直接跑 `dnf config-manager setopt` 报命令不存在 | `sudo dnf install dnf5-plugins` |
| 8 | **Fedora 主仓库没有 starship 包**（实测 `dnf5 search starship` → No matches found） | `dnf install starship` → No match | COPR：`sudo dnf copr enable atim/starship`；或直接用 `starship.rs/install.sh` |

### 6.2 兼容性级

| # | 陷阱 | 规避 |
|---|---|---|
| 8 | Ubuntu 上 fd 的二进制叫 `fdfind`，bat 叫 `batcat` | 统一 alias 或装完做软链 |
| 9 | fish 非 POSIX | `curl \| bash` → `curl \| source`；脚本显式 `bash x.sh` |
| 10 | starship install.sh 拒绝在 zsh/非 POSIX bash 下运行 | 用 `sh` 执行 |
| 11 | `chsh` 在 WSL 改的是 Linux 侧 | Windows Terminal 也要指到 fish |
| 12 | 大小写：macOS 不敏感、Linux 敏感 | dotfiles 路径统一小写 |
| 13 | `mise` 装两个副本会跑到旧版 | `mise doctor` + `command -v mise` |
| 14 | opencode 仓库已迁移到 `anomalyco/opencode` | tap 名写对（`opencode` vs `opencode-v2`） |
| 15 | dnf5 的 `config-manager` 在 `dnf5-plugins` 包里 | 先 `dnf install dnf5-plugins` |
| 16 | GitHub repo 的 GPG key 提示要**全部**接受 | 否则整个 dnf 事务回滚 |
| 17 | 第三方镜像站的 `/api` 接口可能不同步 | 部分站只设 `HOMEBREW_BOTTLE_DOMAIN` 即可，API 直连 |
| 18 | **rex 覆盖 PATH**：它把 server 目录插到 PATH 最前并设 `REX_BIN_DIR` | shell 里用固定 PATH 列表会踢掉 `rex`；用 `fish_add_path --path --prepend --move $REX_BIN_DIR` |
| 19 | **rex 在 WSL2 需要 systemd** 才能跑常驻 server | 你的 init.sh 已开启 `/etc/wsl.conf` 的 `systemd=true` ✅；F2 同理 |
| 20 | **`sort -V` 是版本序不是字符串序**：`0.9.5 < 0.11.2`（按段比，9 < 11）。若用默认 `sort`（字符串序）会**误判 0.9.5 满足 ≥0.11.2**，导致 24.04 装上 LazyVim 起不来的 neovim | 必须用 `sort -V`；判定封装 `ver_ge() { [ "$(printf '%s\n%s\n' "$1" "$2" \| sort -V \| head -1)" = "$2" ]; }`（实测已验证） |
| 21 | Pi Agent 的 API Key 硬编码在 init.sh | 外部化到 `~/.config/pi/agent/auth.json`（chmod 600），脚本只保证文件存在 |
| 22 | **`sudo` 默认清空环境变量** → `sudo apt install` 不走代理 | `sudo -E`，或 sudoers 加 `Defaults env_keep += "http_proxy https_proxy ..."`，或用显式传参的 `proxy-apt-update` |
| 23 | **fish 变量作用域**：`set` 默认函数局部 | 用 `set -gx`；`unproxy` 只擦代理变量，别擦 `DEV_PROXY_PORT` |
| 24 | **NJU Homebrew 无 `/api` 端点** | NJU 只设 `HOMEBREW_BOTTLE_DOMAIN`，API 直连（元数据体积小，可接受） |
| 25 | **NJU 官方文档 brew.git 路径不一致**（`mirror.` vs `mirrors.`） | 优先用 USTC/TUNA；用 NJU 时先 `curl -I` 验证 |
| 26 | **NJU Ubuntu 仅 AMD64、Fedora 仅 x86_64** | 你的 Linux 设备全是 x86_64，不受影响；arm64 需另配 |

### 6.3 架构决策级

| 议题 | 建议 | 理由 |
|---|---|---|
| Linux 上要不要也装 Homebrew？ | **不要**。用 apt/dnf 原生 | Linuxbrew 要 root 权限装、占用额外磁盘、包名与 apt 冲突、apt/dnf 有更新的版本；且 `brew bundle` 在 Linux 上会 skip cask，统一收益低 |
| 包管理统一方案 | **用 mise bootstrap**（`[bootstrap.packages]` 支持 apt/dnf/brew/flatpak 等 18 种前缀 + `os=` 条件） | 一份 `mise.toml` 覆盖 5 台设备，可 `mise bootstrap -n` 预览 |
| dotfiles 管理统一方案 | **chezmoi**（Go 模板 + `.chezmoi.os` / `.chezmoi.arch` / `.chezmoi.osRelease.id`） | 注意 macOS 上 `.chezmoi.osRelease` 为 nil，访问 `.id` 会 template error，需 `hasKey` 保护或嵌套 if |
| starship.toml / nvim 配置 / fish 配置 | 直接用 git 仓库管理（这三个天然跨平台同构） | 不需要模板引擎 |
| 版本满足最低要求时，走包管理器还是 upstream？ | **优先 upstream（tarball / install.sh）** | 让 5 台设备工具版本完全一致成为可验证的不变量；包管理器版本受发行版冻结影响（Ubuntu 24.04 的 neovim 0.9.5 就是活例） |
| 镜像源切换做成独立步骤还是内嵌？ | **独立步骤**（`bootup mirror`） | 换源是低频高危操作，不该和工具安装耦合；也便于单独 dry-run |
| 镜像站集合 | ✅ **USTC 默认，TUNA / NJU 可选**，三者都写进 `tools.toml` 的 `[providers]` | 站点差异集中在配置表里，代码不硬编码任何域名 |
| 工具清单载体 | ✅ **自研 `tools.toml`** | 需要 `min_version` / `channels` / `priority` / `shared_config` / `[providers]` 这些 mise 没有的字段；后续可加导出器生成 `mise.toml` / `Brewfile` |
| 代理端口怎么定？ | ✅ **默认 7897，运行时可覆盖** | 三级优先级：`proxy <port>` 实参 > `DEV_PROXY_PORT` 环境变量 > `tools.toml` 的 `[proxy].port` |
| 代理配置放哪？ | `~/.config/fish/conf.d/proxy.fish` | fish 标准 conf.d 目录，`source` 顺序可控，可被 CLI 工具统一改写 |
| 换源工具用现成的还是自研？ | ✅ **自研** | LinuxMirrors / ChangeMirrors 都不支持 Fedora 45 的新路径；自研可控 |


---

## 7. 待办与待确认

### 7.1 已确认（本轮）

| # | 事项 | 结论 |
|---|---|---|
| 1 | `rex` 是哪个项目？ | ✅ **superlogical.com/rex**（终端复用器 + 远程会话管理）。macOS 用 GUI App，Linux 侧是 server。见 §4.8 |
| 2 | Ubuntu 基线版本 | ✅ **24.04 (noble) 为基线**，运行时检测 `VERSION_ID` 动态分支安装路径。见 §1.5 |
| 3 | Pi Agent | ✅ **降级为 P3 可选**，**不安装插件**。仅装包本身，凭证外部化。见 §5 P3 |
| 4 | 是否改造 init.sh | ✅ **本次不改造**。目标是后续另起 Shell + Go 的 CLI 工具。见 §5.5 |
| 5 | Fedora 45 repo 迁移 + starship 缺失 | ✅ **已在本机实测验证**（§1.6）。Fedora 45 确认 `/etc/yum.repos.d/` 只剩第三方源；starship 确认主仓库无包 |
| 6 | 镜像源站点 | ✅ **USTC 为默认**，可选 **TUNA**、**NJU**。见 §3.4 镜像站清单 |
| 7 | 代理函数 | ✅ **迁移到 fish**，端口**可选**，默认 **7897**。见 §3.6（已实测） |
| 8 | 工具清单载体 | ✅ **自研 `tools.toml`**（不直接复用 `mise.toml`）。见 §5.5.3 |
| 9 | Fedora WSL2 版本 | ✅ **44 / 45**（你确认的安装版本） |
| 10 | init.sh 的去留 | ✅ **废弃，不改造**。重新创建 CLI 工具的 `shell/` 层；凭证改为**交互式输入**，永不进代码库。见 §3.5 / §4.9 |
| 11 | WSL systemd + sshd | ✅ **保留**，迁到 `shell/wsl-systemd.sh`，仅 WSL 生效 |
| 12 | CLI 工具命名 | ✅ **确定用 `bootup`**（语义："启动开始"）。见 §5.5.0 |
| 13 | WSL2 网络 | ✅ **mirrored network**，代理直接指 `127.0.0.1:<port>`，无需 host IP |
| 14 | 导出器 | ✅ **需要**。`bootup export mise|brewfile|shell|all`。见 §5.5.7 |
| 15 | MCP server / Agent skill 集成 | ❌ **不需要**。不实现 MCP server，不做 Agent skill/plugin |
| 16 | 名称冲突复核 | ❌ **不需要**。直接采用 `bootup` |
| 17 | 代码仓库 | ✅ **`git@gitee.com:tao2333/bootup.git`**（Gitee 为主，后续可加 GitHub 镜像 remote） |

### 7.2 待办（仍需你决定）

| # | 事项 | 状态 |
|---|---|---|
| 18 | Git 身份（`user.name` / `user.email`）未设置 —— 首次提交前需要 | ✅ 已配置：`tao2333` / `zhoutao31415@outlook.com`（2026-12-05 核实） |
| 19 | macOS 侧的版本数据尚未实测（本轮只在 Fedora 45 上验证） | ✅ **已实测**（macOS 27.0.1 / arm64，见 §1.7）；`PORTABILITY-CHECK.md` 已回填 |
| 20 | Ubuntu 24.04 / 26.04 侧的版本数据来自 packages.ubuntu.com，未本地实测 | ✅ **验证阶段收尾（2026-12-05）**：24.04 WSL2 已实测（见 §1.8）；26.04 与 24.04 桌面按用户决定**暂不测**，26.04 版本号仍以 packages.ubuntu.com 为准 |
| 21 | 后续新增工具清单 | 📝 待补充 |

---

## 8. 后续扩展约定

新增工具时，在 §2 矩阵加一行、§5 优先级表加一行，并明确以下字段：

```
工具名 | 优先级 P0-P3 | macOS 渠道 | Ubuntu 渠道 | Fedora 渠道 | 配置路径 | 是否跨平台配置通用 | 备注
```

分类决策树（含版本闸门）：

```
Step 0: 查询仓库候选版本（apt-cache policy / dnf repoquery / brew info）
        有 min_version 约束？
          └ 是 → 候选版本 >= min_version？
                 ├ 是 → PKG_MANAGER（apt / dnf / brew）
                 └ 否 ↓
          └ 否 ↓

Step 1: 有 upstream tarball / GitHub Release 官方二进制？
          └ 是 → UPSTREAM_TARBALL（按 uname -m 选资产，保证全平台版本一致）
          └ 否 ↓

Step 2: 有官方 install.sh 且跨平台？
          └ 是 → INSTALL_SCRIPT
          └ 否 ↓

Step 3: 有 mise registry / aqua 条目？
          └ 是 → mise use -g（纳入统一管理）
          └ 否 ↓

Step 4: 有官方 vendor repo（apt/dnf）？
          └ 是 → VENDOR_REPO（如 gh）
          └ 否 ↓

Step 5: 必须自己编译 → 写 build 脚本
```

> **优先级原则**：Step 1 优先于 Step 0。版本满足最低要求时，仍优先走 upstream 通道，让 5 台设备版本完全一致成为可验证的不变量。

---

## 附：参考来源

- LazyVim 要求：<https://github.com/LazyVim/LazyVim#requirements>
- Neovim 官方安装：<https://neovim.io/doc/install/>
- Starship 安装矩阵：<https://starship.rs/guide/>
- mise 安装矩阵：<https://mise.jdx.dev/installing-mise.html>
- mise bootstrap packages：<https://mise.jdx.dev/bootstrap/packages/>
- opencode 安装：<https://github.com/anomalyco/opencode>
- GitHub CLI Linux 安装：<https://github.com/cli/cli/blob/HEAD/docs/install_linux.md>
- Fedora dnf5 repo 配置：<https://docs.fedoraproject.org/en-US/quick-docs/dnf/config-repositories/>
- Fedora 45 repo 迁移说明：<https://fedolinux.com/repos/>
- Ubuntu deb822 格式：<https://packages.ubuntu.com/>
- Homebrew 镜像（USTC）：<https://mirrors.ustc.edu.cn/help/homebrew-bottles.html>
- Homebrew 镜像（TUNA）：<https://mirrors.tuna.tsinghua.edu.cn/help/homebrew-bottles/>
- Ubuntu 镜像（USTC）：<https://mirrors.ustc.edu.cn/help/ubuntu.html>
- Fedora 镜像（USTC）：<https://mirrors.ustc.edu.cn/help/fedora.html>
- Fish 官方文档：<https://fishshell.com/docs/current/>
- QEMU 下载页：<https://www.qemu.org/download/>
- Rex CLI：<https://www.superlogical.com/rex/docs/automate/cli>
- Rex Linux 安装：<https://www.superlogical.com/rex/docs/linux/installation>
- LazyVim starter：<https://github.com/LazyVim/starter>
- btop：<https://github.com/aristocratos/btop>
- zoxide：<https://github.com/ajeetdsouza/zoxide>
- Fish 在 Fedora/Ubuntu 的包版本：<https://packages.ubuntu.com/>
- Mackup（备选）：<https://github.com/lra/mackup>
