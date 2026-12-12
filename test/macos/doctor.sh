#!/bin/bash
# macOS 专用：doctor 的 brew / dscl / 字体分支（本次不运行）
set +e
ROOT="${ROOT:-$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)}"
BOOTUP="$ROOT/bootup.sh"
. "$ROOT/test/lib/assert.sh"
. "$ROOT/test/lib/coverage.sh"

capture /bin/bash "$BOOTUP" --doctor

mark_case mac_doctor_brew_branch
assert_group mac_doctor_brew_branch
assert_contains mac_doctor_brew_branch 'brew version' "$ASSERT_LAST_OUT" 'brew:'

mark_case mac_doctor_00_brew_fish
assert_group mac_doctor_00_brew_fish
assert_contains mac_doctor_00_brew_fish '00-brew.fish' "$ASSERT_LAST_OUT" '00-brew.fish'

mark_case mac_doctor_dscl_login_shell
assert_group mac_doctor_dscl_login_shell
assert_contains mac_doctor_dscl_login_shell 'login shell' "$ASSERT_LAST_OUT" '登录 shell:'

mark_case mac_doctor_font_dir
assert_group mac_doctor_font_dir
assert_contains mac_doctor_font_dir 'font check' "$ASSERT_LAST_OUT" 'Nerd Font'

assert_summary
