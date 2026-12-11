# 00- 前缀保证最先加载：brew 安装的 tools 依赖 shellenv 写入 PATH
# 兼容 Apple Silicon (/opt/homebrew) 与 Intel (/usr/local)
for brew_bin in /opt/homebrew/bin/brew /usr/local/bin/brew
    if test -x $brew_bin
        $brew_bin shellenv | source
        break
    end
end
