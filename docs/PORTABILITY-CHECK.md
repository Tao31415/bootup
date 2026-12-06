# bootup 跨平台验证清单（macOS / Ubuntu）

> 状态：v1 · 2026-12-05
> 目的：在 **macOS ARM** 和 **Ubuntu 24.04 / 26.04（桌面 + WSL2）** 上采集环境事实，
>       用来验证 `TOOLCHAIN.md` §1.5 版本闸门、§3.4 换源、§3.6 代理迁移的运行时分支。
> Fedora 44/45 已完成实测（见 `TOOLCHAIN.md` §1.6），本文不重复。
>
> **配套脚本：`scripts/probe.sh`**（只读，不改系统任何状态）
> 注：该脚本已从 shell-only 分发分支移除；等价的只读自检可用 `bash bootup.sh --doctor`。
> 本文记录的探测结果仍作为历史实测数据保留。

---

## 0. 30 秒快速开始

把 `scripts/probe.sh` 拷到目标机器，然后：

```bash
bash probe.sh              # 纯文本，直接复制粘贴回对话
bash probe.sh --json       # 末尾附一行 JSON 摘要，便于机器比对
```

> - 脚本兼容 **bash 3.2**（macOS 自带），不用关联数组 / `${v^^}` / `mapfile`。
> - 任何单项探测失败都不会中断脚本；`NOT_FOUND` / `NO` 本身就是有用数据。
> - 网络镜像探测最多耗时约 20 秒（8 个 URL × 8s 超时）。

---

## 1. 测什么：逐项对照表

### 1.1 平台识别（§0 目标设备矩阵）

| 探测项 | 命令 / 脚本字段 | 期望值 / 用途 |
|---|---|---|
| 架构 | `uname -m` | macOS = `arm64`，Ubuntu = `x86_64` |
| 系统版本 | `sw_vers -productVersion` / `. /etc/os-release` | macOS 12+；Ubuntu `VERSION_ID=24.04\|26.04`，`VERSION_CODENAME=noble\|resolute` |
| Bash 版本 | `bash_version` | macOS 自带 **3.2** ← 决定 shell 层不能用 bash4 特性 |
| `/bin/sh` 指向 | `sh_path` / `sh_is_bash` | macOS = `sh`（bash 3.2 的 POSIX 模式）；Ubuntu = `dash` |
| WSL 检测 | `is_wsl` | Ubuntu WSL2 必须为 `yes`（`grep -qi microsoft /proc/version`） |

### 1.2 版本闸门（§1.5，最高优先级）

> 这是整个版本闸门算法的输入：**运行时查询仓库候选版本，与最低要求比对**。

| 工具 | 脚本字段 | 最低要求 | 24.04 期望 | 26.04 期望 | macOS(brew) 期望 |
|---|---|---|---|---|---|
| neovim | `apt:neovim` / `brew:neovim` | **≥ 0.11.2** | 0.9.5 → 走 tarball | 0.11.6 → 可用 | 0.12.x → 可用 |
| starship | `apt:starship` / `brew:starship` | 无硬下限 | **无包** → install.sh | 1.22.1 → apt | 有 → brew |
| fish | `apt:fish` / `system_fish` / `brew:fish` | **≥ 3.4.0** | 3.7.1 → 可用 | 4.2.1 → 可用 | 系统 3.7.1 / brew 4.9.3 |
| gh | `apt:gh` | 无硬下限 | universe 旧 → GitHub repo | universe 2.46 → 仍建议官方 repo | brew |
| tree-sitter | `apt:tree-sitter-cli` / `brew:tree-sitter` | 无硬下限 | 有 | 有 | 有 |
| ripgrep / fd | `apt:ripgrep` / `apt:fd-find` / `brew:fd` | 无硬下限 | `fd-find` → **需 alias `fd=fdfind`** | 同左 | `fd` |

**注意**：`apt-cache policy` 的 Candidate 只有在 `apt-get update` 之后才准确。
Ubuntu 机器跑脚本前请先执行一次 `sudo apt-get update`。

### 1.3 Shell 原语可移植性（决定 shell/ 层能否跨平台）

> macOS 是 **BSD 工具链**，与 GNU 差异是最大的隐藏风险。
> §1.5 版本闸门用的 `sort -V`，在 macOS 上**可能不可用** —— 必须实测。

> 下表"实测"列为 **macOS 27.0.1 / arm64（2026-12-05）** 的结果；旧版 macOS 行为可能不同，脚本每次都会重新探测。

| 探测项 | 字段 | macOS 实测 | 影响 / 对策 |
|---|---|---|---|
| `sort -V` | `sort_-V` | **yes** ✅ | 可直接用；仍保留 awk 兜底覆盖旧系统 |
| `sort -h` | `sort_-h` | `yes` | 低风险 |
| `sed -i ''` | `sed_-i_BSD_style` | `yes` | BSD 写法可用 |
| `sed -i` (GNU) | `sed_-i_GNU_style` | **yes**（与预期相反） | 两种写法都通过，但脚本仍应显式按平台分支，不可省略 `''` |
| `readlink -f` | `readlink_-f` | **yes** | 旧版不可用，需回退到 `cd $(dirname) && pwd` |
| `realpath` | `realpath` | **yes** | 旧版不可用，需回退 |
| `realpath -m` | `realpath_-m` | `no` | 保持不用 |
| `date -d` | `date_-d` | `no` | BSD 用 `date -v` |
| `grep -P` | `grep_-P` | `no` | 用 `grep -E` 或 `rg` |
| `tac` / `timeout` | `tac` / `timeout` | `no` | 用 `tail -r` / `gtimeout` |
| `sha256sum` | `sha256sum` | **yes**（旧版 no） | 用 `shasum -a 256` 仍更安全 |
| `find -printf` | `find_-printf` | `no` | 无直接替代，避免依赖 |
| `ls --color` | `ls_--color` | **yes**（旧版 no） | 为兼容旧版仍建议 `ls -G` |
| `stat -c` / `stat -f` | `stat_-c` / `stat_-f` | `no` / `yes` | BSD 写法 `-f` |
| GNU 工具前缀 | `gsort_present` / `gsed_present` / `greadlink_present` | 全 `no` | 不能假设存在；自检后再选 |
| awk 实现 | `awk_works` / `awk_is_gnu` | `yes` / **no**（BSD awk） | §5 POSIX awk 版本比较 9/9 正确 → 可作兜底 |
| bash 数组/大小写转换 | `bash_assoc_array` / `bash_case_conversion` / `bash_mapfile` | 全 `no`（bash 3.2.57） | shell 层禁止这些特性 |
| Python3 / jq | `python3` / `jq` | `yes` / `yes` | JSON 解析可用 jq |

**两台机器已确认**：Fedora 45 与 macOS 27 的 `sort -V` 均可用，awk 版本比较 9 组用例（含 Debian 风格 `0.9.5-6ubuntu2`）在 GNU awk 与 BSD awk 上都全部正确。

### 1.4 镜像源与网络（§3.4）

脚本 `NETWORK_MIRRORS` 段会对下列 URL 做 HEAD 请求并记录 `http_code + time_total`：

| 站点 | Ubuntu 用 | Fedora 用 | macOS 用（实测 2026-12-05） |
|---|---|---|---|
| USTC（默认） | 待测 | 官方 metalink（换源未执行） | ✅ `ubuntu/` 0.06s · `homebrew-bottles/api` 0.41s · `brew.git` 0.22s |
| TUNA（可选） | 待测 | 待测 | ✅ `ubuntu/` 0.12s · `homebrew-bottles/api` 0.11s；❌ **`git/homebrew/brew.git/` 返回 404** |
| NJU（可选） | 待测 | 待测 | ✅ `ubuntu/` 0.11s · `homebrew-bottles/api` 0.10s |
| GitHub / Gitee | 待测 | 待测 | ✅ 1.32s / 0.15s |

**实测结论**：macOS 上全部默认镜像可达（USTC 最快或接近最快），GitHub 较慢（1.32s）属正常。
⚠️ TUNA 的 `brew.git` 路径 404 → `HOMEBREW_BREW_GIT_REMOTE` 不要指向该 URL；USTC 的 `brew.git/` 可用。

关注点：**默认 USTC 是否可达**；若不可达需记录哪个站点最快。

### 1.5 代理（§3.6）

`PROXY` 段采集 `http_proxy` / `https_proxy` / `all_proxy` / `no_proxy`。

> WSL2 是 **mirrored network**：Windows 与 WSL2 共享 `127.0.0.1`，
> 因此代理只需指向 `127.0.0.1:<port>`（默认 7897，可选），**无需获取 host IP**。
> 脚本 `WSL_DETECTION` 段会打印默认路由网关和 DNS，用于核对镜像网络模式。
>
> **Ubuntu 24.04 WSL2 实测**：`http(s)_proxy=http://127.0.0.1:7897`、`all_proxy` 未设；
> 默认路由 `192.168.84.1`、DNS `127.0.0.53`（systemd-resolved stub）。代理按 `127.0.0.1:<port>` 配置。

### 1.6 换源文件路径（§3.4，仅 Ubuntu）

脚本采集：
- `apt_sources_files` —— deb822 是否为 `/etc/apt/sources.list.d/ubuntu.sources`
- `apt_ubuntu_sources_content` —— 用于确认 USTC 替换的锚点文本
- `apt_universe_enabled` —— **neovim/starship/fish 在 universe**，必须启用
- `os_version_codename` —— 24.04=`noble` / 26.04=`resolute`，换源 URL 里的代号

**Ubuntu 24.04 WSL2 实测**：`apt_sources_files` 同时存在 `sources.list`、`tailscale.list`、`ubuntu.sources`；
`ubuntu.sources` 里 `noble` / `noble-updates` / `noble-backports` / **`noble-security`** 四个 suite 全部已指向 USTC；
`apt_universe_enabled=yes` ✅。
> ⚠️ `bootup mirror --status` 必须能识别"多文件 + 混杂源"状态，不能只看 `ubuntu.sources`。

### 1.7 权限与路径（决定安装方式）

`PATHS_PERMISSIONS` 段采集 `sudo_noninteractive` / `can_write_etc` / 各目录存在性与可写性。
WSL2 注意 `/run` 是 tmpfs，重启清空 —— systemd + sshd 需通过 `/etc/wsl.conf` 持久化。

---

## 2. 在哪测：机器 × 场景矩阵

| # | 机器 | 必测项 | 说明 |
|---|---|---|---|
| T1 | **macOS ARM** | 全部（§1.1–1.7） | ✅ **已测**（27.0.1） |
| T2 | **Ubuntu 24.04 桌面** | 全部 | ⏸️ **暂不测**（2026-12-05 用户决定）；T4 已覆盖版本闸门/包/原语 |
| T3 | **Ubuntu 26.04 桌面** | 全部 | ⏸️ **暂不测**（同上） |
| T4 | **Ubuntu 24.04 WSL2** | §1.1 / 1.5 / 1.6 / 1.7 + 代理 | ✅ **已测**（24.04.4，WSL2）—— neovim/starship/lazygit 分支全部确认 |
| T5 | **Ubuntu 26.04 WSL2** | 同 T4 | ⏸️ **暂不测**（同上） |
| T6 | Fedora 44 | 可选补测 | ⏸️ **暂不测**（Fedora 45 已实测） |

> **验证阶段收尾（2026-12-05）**：高风险分支 T1（macOS）/ T4（Ubuntu 24.04 WSL2）/ Fedora 45 均已实测，
> 版本闸门的核心分支（tarball / install.sh / COPR / apt）全部被真实数据验证。
> 剩余场景按用户决定暂不测试；如后续需要，直接跑 `scripts/probe.sh` 即可按本文流程回填。

---

## 3. 怎么回传

1. 在目标机器上运行 `bash probe.sh`（或 `bash probe.sh --json`）。
2. 把**完整输出**原样粘贴回对话（不要删 `NO` / `NOT_FOUND` 行，这些是关键数据）。
3. 如果某项失败，额外贴一下报错（`2>&1` 重跑）。

回传后我会：
- 把 9 组版本比较结果与 §1.5 预测逐项比对，修正文档中的版本号；
- 根据 `SHELL_PRIMITIVES` 决定 `ver_ge` 在 macOS 上走 awk 还是 `sort -V`；
- 把每个平台的探测结果归档进 `TOOLCHAIN.md` 的新一节（类比 §1.6 Fedora 记录）。

---

## 4. 待回填数据（收到探测结果后更新）

- [x] macOS ARM：`sort -V` 实测 **可用**（27.0.1），awk 兜底在 BSD awk 上也 9/9 正确 → 两套实现都保留
- [x] macOS ARM：brew 版本已回填 §1.5 表 + `TOOLCHAIN.md` §1.7（neovim 0.12.7 / starship 1.27.0 / fish 4.9.3 等）
- [x] macOS ARM：镜像可达性已回填（USTC/TUNA/NJU 全部可达；TUNA `brew.git` 404）
- [x] Ubuntu 24.04（WSL2）：neovim `0.9.5-6ubuntu2` ❌ / starship `NOT_FOUND` ❌ → 两条分支预测命中；universe=yes；**lazygit 无包** → 已修正设计
- [x] Ubuntu 24.04 WSL2：systemd 处于 `starting`（非缺失）、mirrored network 代理 `127.0.0.1:7897`、fish 已是登录 shell
- [x] Ubuntu 24.04 WSL2：镜像可达（USTC `ubuntu/` 0.05s 最快；GitHub 2.07s）
- [ ] ⏸️ Ubuntu 26.04（桌面 / WSL2）：各工具候选版本，与 24.04 的分支差异 —— **暂不测（2026-12-05 用户决定）**
- [ ] ⏸️ Ubuntu 24.04 **桌面**：GUI/systemd 常驻状态 —— **暂不测（同上）**
- [ ] ⏸️ Fedora 44：确认版本探测命令与 45 一致 —— **暂不测（同上，可选）**

> 验证阶段已于 2026-12-05 收尾。以上三项保留为可选项，后续如需覆盖，运行 `bash scripts/probe.sh` 并按 §3 回传即可。
