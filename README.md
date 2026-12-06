# bootup

一条命令把新的 Linux 设备带到可用的开发环境。**纯 Shell，无 Go 依赖。**

> 仓库默认分支为 `shell-only`（Gitee / GitHub 一致）；`main` 保留为后续 Go CLI 的备份分支。

- 包管理全部交给 [mise](https://mise.jdx.dev)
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

管道执行时脚本身旁没有 `resources/`，会自动自举到 `~/.local/share/bootup`（可用 `BOOTUP_HOME` 覆盖），下载顺序：

1. 对应源 Release 里的 `resources.tar.gz`（体积最小）
2. 仓库 archive tarball

**全程不依赖 git** —— 不需要假设新机器已安装 git；LazyVim starter 也走 tarball 而非 `git clone`。
已有资源时直接复用，不会重复下载。

## 默认 shell

运行时会询问选择（非交互环境默认 fish）：

```
1) fish   （由 mise 提供，始终可选）
2) zsh    （仅系统已安装时显示）
3) bash   （仅系统已安装时显示）
```

本工具**不安装 zsh / bash**。不同选择会写不同配置：

| 选择 | 写入内容 |
|---|---|
| fish | `~/.config/fish/config.fish` + `conf.d/{00-mise,starship,zoxide}.fish` |
| zsh | `~/.config/bootup/init.zsh`，并在 `~/.zshrc` 追加 `source` 行 |
| bash | `~/.config/bootup/init.bash`，并在 `~/.bashrc` 追加 `source` 行 |

fish 还会创建 `/usr/local/bin/fish` 软链并执行 `chsh`。

## 常用参数

```bash
bash bootup.sh --dry-run                  # 预览全部变更
bash bootup.sh --doctor                   # 只读自检
bash bootup.sh --shell fish|zsh|bash      # 跳过交互
bash bootup.sh --config-only              # 跳过工具安装
bash bootup.sh --skip-font                # 不装字体
bash bootup.sh --skip-shell               # 不改 shell 配置
bash bootup.sh --completion fish|zsh|bash # 生成补全脚本
bash bootup.sh --version                  # 版本与项目信息
bash bootup.sh --help                     # 完整帮助
```

环境变量：`BOOTUP_SHELL`（指定 shell）、`BOOTUP_HOME`（自举目录）、`BOOTUP_REPO`（覆盖自举源）。

## 默认安装的工具

neovim · starship · gh · btop · zoxide · tree-sitter · lazygit · ripgrep · fd · fastfetch · fish · opencode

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

版本号是 `bootup.sh` 顶部的 `BOOTUP_VERSION`（当前 `0.1.0`），用 `--version` 查看。
发布时手动按语义化版本递增：修复用 `0.1.x`，新功能用 `0.x.0`。
脚本每天最多检查一次远端同名分支的版本号并提示更新。

## License

[MIT](LICENSE)
