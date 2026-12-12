#!/bin/bash
# macOS 专用：shell 配置写入路径（dry-run，隔离 HOME；本次不运行）
set +e
ROOT="${ROOT:-$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)}"
BOOTUP="$ROOT/bootup.sh"
TMP="${TMP:-$ROOT/test/.tmp}"
export HOME="$TMP/mac_home"
mkdir -p "$HOME"
. "$ROOT/test/lib/assert.sh"
. "$ROOT/test/lib/coverage.sh"

dryrun() {
    /bin/bash "$BOOTUP" --dry-run --no-tools --skip-font "$@" 2>&1
}

mark_case mac_fish_config
assert_group mac_fish_config
assert_contains mac_fish_config output "$(dryrun --shell fish)" '.config/fish/config.fish'

mark_case mac_zsh_source_line
assert_group mac_zsh_source_line
assert_contains mac_zsh_source_line output "$(dryrun --shell zsh)" '.zshrc'

mark_case mac_bash_source_line
assert_group mac_bash_source_line
assert_contains mac_bash_source_line output "$(dryrun --shell bash)" '.bashrc'

mark_case mac_starship_toml
assert_group mac_starship_toml
assert_contains mac_starship_toml output "$(dryrun --shell fish)" 'starship.toml'

mark_case mac_cask_filtering
assert_group mac_cask_filtering
out=$(/bin/bash "$BOOTUP" --dry-run --skip-font --tools obs 2>&1)
assert_not_contains mac_cask_filtering no_skip "$out" '跳过 obs'

assert_summary
