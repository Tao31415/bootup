# 00- 前缀保证最先加载：后续 starship / zoxide 依赖 mise shims 在 PATH 中
# fish 的 conf.d 早于 config.fish 加载，所以这里自己先把 mise 所在目录加入 PATH
fish_add_path --path --prepend --move $HOME/.local/bin

if command -q mise
    mise activate fish | source
end
