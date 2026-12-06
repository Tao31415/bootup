# bootup

> 状态：**Go 部分仍为骨架 / 占位代码**；**简化版 `bootup.sh` 已可用**（2026-12-06）。
> 目标：把 `docs/TOOLCHAIN.md` 里的跨平台开发环境方案产品化 —— **Shell 编排（可审计） + Go 交互（Bubble Tea） + TOML 数据**。
> 仓库：`git@gitee.com:tao2333/bootup.git`（Gitee 为主，后续可加 GitHub 镜像）。

## 快速开始（简化版 bootup.sh）

Linux 新设备一条命令（**必须用 `bash`，不要用 `sh`** —— 脚本用了 `pipefail`，dash 不支持）：

```bash
curl -fsSL https://gitee.com/tao2333/bootup/raw/main/bootup.sh | bash
```

管道执行时脚本附近没有 `resources/`，会自动**自举**：把仓库克隆到
`~/.local/share/bootup`（可用 `BOOTUP_HOME` 覆盖），拉取 `resources/` 后再走正常流程。
自举全程**不依赖 git**。Gitee 不支持 `releases/latest/download/<file>` 短链（实测 404），
但支持带明确 tag 的 `releases/download/shell-latest/resources.tar.gz`（Gitee Go 流水线发布）。
下载失败时回退到仓库 archive tarball。若本机已有 `resources/`，则不会重复拉取。

```bash
bash bootup.sh --dry-run                  # 预览全部变更
bash bootup.sh --doctor                   # 只读自检
bash bootup.sh --shell fish|zsh|bash      # 非交互指定默认 shell
bash bootup.sh --completion fish          # 生成补全脚本
bash bootup.sh --version                  # 版本与项目信息
```

职责划分：**包管理全部交给 mise**，脚本只负责 Nerd Font、shell 初始化配置、默认 shell 与 LazyVim。
详见 [`docs/install.md`](docs/install.md)。

## 设计文档

- [`docs/TOOLCHAIN.md`](docs/TOOLCHAIN.md) —— 完整调研与设计（版本闸门、换源、代理、工具清单、CLI 架构）
- [`docs/PORTABILITY-CHECK.md`](docs/PORTABILITY-CHECK.md) —— macOS / Ubuntu / Fedora 实测清单
- 架构要点见 `docs/TOOLCHAIN.md` §5.5；数据模型见 §5.5.3

## 目录结构

```
bootup/
├── bootup.sh                    # 简化版引导脚本（自举 + mise 安装 + 配置）
├── resources/                   # 默认配置文件 + FiraCode Nerd Font
│   ├── fish/conf.d/             # mise / starship / zoxide 片段
│   └── starship.toml
├── go.mod                       # module gitee.com/tao2333/bootup
├── cmd/bootup/main.go           # CLI 入口（当前为 stdlib 占位，待换 Cobra）
├── internal/
│   ├── detect/                  # OS / 发行版 / VERSION_ID / codename / arch / WSL / 桌面会话
│   ├── gate/                    # 版本闸门：运行时查候选版本 + 比对 min_version
│   ├── manifest/                # 已安装状态 manifest.json
│   ├── mirror/{apt,dnf,brew}    # 三套换源逻辑（deb822 / dnf5 override / brew env）
│   ├── installer/{pkg,tarball,script,git}
│   ├── exporter/{mise,brewfile,shell}  # 只读导出器
│   ├── secret/                  # 凭证交互输入（不回显 / 600 / 日志脱敏）
│   └── tui/                     # Bubble Tea 交互层
├── shell/                       # Bash 编排层（set -euo pipefail，需过 shellcheck）
│   └── fish/conf.d/             # starship / mise / proxy / mirror 片段
├── tools.toml                   # 工具清单（唯一真相源，§5.5.3）
└── docs/                        # 设计文档
```

## 占位约定

- Go 包：导出类型/函数保留，函数体返回 `not implemented` 错误。
- Shell 脚本：`set -euo pipefail` + TODO 注释 + stderr 提示 + `exit 1`。
- 不写死任何 API Key / 凭证（见 `docs/TOOLCHAIN.md` §4.9）。

## 后续实现顺序（建议）

1. `internal/detect` + `shell/detect.sh`：平台探测（三平台已实测，见 §1.6–1.8）
2. `internal/gate` + `tools.toml`：版本闸门（tarball / install.sh / apt / dnf / brew 五条分支已验证）
3. `internal/mirror`：换源（注意 Fedora 45 repo 路径变更、Ubuntu 多文件混杂源）
4. `internal/installer` + `shell/install.sh`
5. `internal/proxy` → `shell/fish/conf.d/proxy.fish`
6. `internal/exporter` / `internal/secret` / `internal/tui`

## 校验

```bash
bash bootup.sh --doctor          # 只读自检（替代已移除的 scripts/probe.sh）
bash -n bootup.sh                # Shell 语法检查
# go build ./...                 # 待 Go 1.26 环境就绪后启用
```

## License

[MIT](LICENSE)
