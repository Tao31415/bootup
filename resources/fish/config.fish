# bootup 默认 fish 配置
# 由 bootup.sh 安装；已有文件会先备份为 .bak.<timestamp>

# mise 的 shim 目录（mise activate 会再加入其管理的工具路径）
fish_add_path --path --prepend --move $HOME/.local/bin

set -gx EDITOR nvim
set -gx VISUAL nvim
