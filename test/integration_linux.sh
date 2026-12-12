#!/bin/bash
# 容器内集成测试入口：只在 Linux 镜像中由 kiri 调用。
set +e
ROOT="${ROOT:-/src}"
BOOTUP="$ROOT/bootup.sh"
TMP="${TMP:-$ROOT/test/.tmp}"
COV_DIR="${COV_DIR:-$TMP/cov}"
export ROOT BOOTUP TMP COV_DIR

. "$ROOT/test/lib/assert.sh"
. "$ROOT/test/lib/coverage.sh"

mkdir -p "$TMP/home" "$COV_DIR/traces"

run_case() {
    local cid="$1" want="$2"
    shift 2
    mark_case "$cid"
    assert_group "$cid"
    trace_bootup "$COV_DIR/traces/$cid.trace" "$@" >/dev/null 2>&1
    capture /bin/bash "$BOOTUP" "$@"
    if [ "$want" = any ]; then
        assert_true "$cid rc(any)" 0
    else
        assert_eq "$cid rc" "$want" "$RC"
    fi
}

run_case int_version 0 --version
assert_contains int_version "$ASSERT_LAST_OUT" 'bootup 0.3.0 (shell-only)'

run_case int_help 0 --help
assert_contains int_help "$ASSERT_LAST_OUT" '--tools'

run_case int_completion_fish 0 --completion fish
assert_contains int_completion_fish "$ASSERT_LAST_OUT" 'complete -c bootup'

run_case int_completion_zsh 0 --completion zsh
assert_contains int_completion_zsh "$ASSERT_LAST_OUT" '#compdef bootup'

run_case int_completion_bash 0 --completion bash
assert_contains int_completion_bash "$ASSERT_LAST_OUT" '_bootup_completion'

run_case int_completion_invalid 2 --completion powershell
run_case int_unknown_flag 2 --bogus
assert_contains int_unknown_flag "$ASSERT_LAST_OUT" '未知参数'

run_case int_platform_linux 0 --dry-run --no-tools --skip-shell --skip-font
assert_contains int_platform_linux "$ASSERT_LAST_OUT" '平台: linux'
assert_contains int_platform_linux "$ASSERT_LAST_OUT" 'pkg=mise'

run_case int_dryrun_default 0 --dry-run --skip-shell --skip-font
assert_contains int_dryrun_default "$ASSERT_LAST_OUT" '已选工具: neovim'
assert_contains int_dryrun_default "$ASSERT_LAST_OUT" '[dry-run]'
assert_not_contains int_dryrun_default "$ASSERT_LAST_OUT" 'mirrors.ustc.edu.cn'

run_case int_dryrun_no_tools 0 --dry-run --no-tools --skip-shell --skip-font
assert_contains int_dryrun_no_tools "$ASSERT_LAST_OUT" '跳过工具安装'
assert_not_contains int_dryrun_no_tools "$ASSERT_LAST_OUT" 'mise use -g'

run_case int_dryrun_all_tools 0 --dry-run --all-tools --skip-shell --skip-font
if command -v mise >/dev/null 2>&1; then
    all_installs=$(printf '%s\n' "$ASSERT_LAST_OUT" | grep -c '^\[dry-run\] mise use -g')
    assert_eq int_dryrun_all_tools install_count 22 "$all_installs"
else
    assert_contains int_dryrun_all_tools "$ASSERT_LAST_OUT" 'mise 不可用，跳过工具安装'
fi

run_case int_dryrun_tools_subset 0 --dry-run --skip-shell --skip-font --tools neovim,fish
assert_contains int_dryrun_tools_subset "$ASSERT_LAST_OUT" '已选工具: neovim fish'

run_case int_dryrun_config_only 0 --dry-run --config-only --skip-font
assert_not_contains int_dryrun_config_only "$ASSERT_LAST_OUT" 'mise use -g'

run_case int_dryrun_macos_skip 0 --dry-run --skip-shell --skip-font --tools mole,cc-switch
assert_contains int_dryrun_macos_skip "$ASSERT_LAST_OUT" '跳过 mole'
assert_contains int_dryrun_macos_skip "$ASSERT_LAST_OUT" '跳过 cc-switch'
assert_not_contains int_dryrun_macos_skip "$ASSERT_LAST_OUT" 'mise use -g'

run_case int_dryrun_git_branch 0 --dry-run --skip-shell --skip-font --tools git
case "$ASSERT_LAST_OUT" in
    *'通过系统包管理器安装 git'*) _pass 'int_dryrun_git_branch dryrun install' ;;
    *'git version'*)              _pass 'int_dryrun_git_branch already installed' ;;
    *) _fail 'int_dryrun_git_branch output' 'git detection' "$ASSERT_LAST_OUT" ;;
esac

run_case int_dryrun_bootstrap_full 0 --dry-run
assert_contains int_dryrun_bootstrap_full "$ASSERT_LAST_OUT" 'starship.toml'
case "$ASSERT_LAST_OUT" in
    *'chsh'*)         _pass 'int_dryrun_bootstrap_full shell switch' ;;
    *'找不到 fish'*)  _pass 'int_dryrun_bootstrap_full shell unavailable' ;;
    *) _fail 'int_dryrun_bootstrap_full shell' 'chsh or missing fish' "$ASSERT_LAST_OUT" ;;
esac
assert_contains int_dryrun_bootstrap_full "$ASSERT_LAST_OUT" 'LazyVim starter'

run_case int_dryrun_check_update_offline 0 --dry-run --no-tools --skip-shell --skip-font
assert_not_contains int_dryrun_check_update_offline "$ASSERT_LAST_OUT" '有新版本'

run_case int_doctor_structure any --doctor
assert_contains int_doctor_structure "$ASSERT_LAST_OUT" 'bootup doctor'
assert_contains int_doctor_structure "$ASSERT_LAST_OUT" '依赖: curl'
assert_contains int_doctor_structure "$ASSERT_LAST_OUT" 'resources 完整'
assert_contains int_doctor_structure "$ASSERT_LAST_OUT" 'passed,'

run_case int_easter_egg 0 --dry-run --easter-egg --no-tools --skip-shell --skip-font
assert_contains int_easter_egg "$ASSERT_LAST_OUT" ' ________  ________'

if command -v zsh >/dev/null 2>&1; then
    run_case int_zsh_shell 0 --dry-run --no-tools --skip-font --skip-shell --shell zsh
    assert_contains int_zsh_shell "$ASSERT_LAST_OUT" '默认 shell: zsh'
else
    skip int_zsh_shell 'zsh not installed in image'
fi

run_case int_bash_shell 0 --dry-run --no-tools --skip-font --shell bash
assert_contains int_bash_shell "$ASSERT_LAST_OUT" '默认 shell: bash'

if command -v mise >/dev/null 2>&1; then
    run_case int_mise_doctor any --doctor
    assert_contains int_mise_doctor "$ASSERT_LAST_OUT" 'mise:'
else
    skip int_mise_doctor 'mise not installed in image'
fi

# 系统工具链与可选 USTC 镜像（全部 dry-run，不写 /etc）
run_case int_toolchain_dry_run 0 --dry-run --no-tools --skip-shell --skip-font
assert_contains int_toolchain_dry_run "$ASSERT_LAST_OUT" '检查系统工具链'

run_case int_ustc_dry_run_flag 0 --dry-run --no-tools --skip-shell --skip-font --use-ustc-mirror
assert_contains int_ustc_dry_run_flag "$ASSERT_LAST_OUT" 'USTC 镜像（实验性）'
case "${BOOTUP_TEST_IMAGE:-}" in
    fedora*)
        assert_contains int_ustc_dry_run_flag "$ASSERT_LAST_OUT" '99-ustc.repo' ;;
    *)
        assert_contains int_ustc_dry_run_flag "$ASSERT_LAST_OUT" '重写 apt 源为 USTC' ;;
esac

mark_case int_ustc_dry_run_env
assert_group int_ustc_dry_run_env
BOOTUP_USE_USTC_MIRROR=1 capture /bin/bash "$BOOTUP" --dry-run --no-tools --skip-shell --skip-font
assert_true int_ustc_dry_run_env "$RC"
assert_contains int_ustc_dry_run_env "$ASSERT_LAST_OUT" 'USTC 镜像（实验性）'

mark_case int_ustc_doctor_readonly
assert_group int_ustc_doctor_readonly
BOOTUP_USE_USTC_MIRROR=1 capture /bin/bash "$BOOTUP" --doctor
assert_contains int_ustc_doctor_readonly "$ASSERT_LAST_OUT" 'USTC 镜像只读状态'
assert_not_contains int_ustc_doctor_readonly "$ASSERT_LAST_OUT" '重写 apt 源为 USTC'

assert_summary
