#!/bin/bash
# 测试编排入口
set +e
ROOT="${ROOT:-$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)}"
TMP="$ROOT/test/.tmp"
COV_DIR="$TMP/cov"
export ROOT TMP COV_DIR

. "$ROOT/test/lib/coverage.sh"

usage() {
    cat <<EOF
用法: bash test/run.sh [选项]
  (无参数)        运行单元测试 + 四镜像容器测试 + 生成覆盖率报告
  --unit-only     只跑宿主机单元/静态测试
  --container-only 只跑 kiri 容器测试
  --coverage-only 只根据已有 traces 重生成 test/coverage.txt
  --no-container  跳过容器测试
  --macos         附加运行 macOS 测试套件（默认不运行）
  --help          显示本帮助

退出码: 0 全通过 / 1 断言失败 / 2 前置条件或用法错误 / 3 覆盖率生成失败
EOF
}

unit_rc=0
cont_rc=0
mac_rc=0

while [ "$#" -gt 0 ]; do
    case "$1" in
        --unit-only)      ONLY_UNIT=1 ;;
        --container-only) ONLY_CONT=1 ;;
        --coverage-only)  ONLY_COV=1 ;;
        --no-container)   NO_CONT=1 ;;
        --macos)          BOOTUP_TEST_MACOS=1 ;;
        -h|--help)        usage; exit 0 ;;
        *) printf '未知参数: %s\n' "$1" >&2; usage >&2; exit 2 ;;
    esac
    shift
done

if [ "${ONLY_COV:-0}" = 1 ]; then
    /bin/bash "$ROOT/test/coverage/report.sh"
    exit $?
fi

mkdir -p "$TMP/home" "$COV_DIR/traces" "$TMP/logs" "$TMP/fakebin"
reset_cov

if [ "${ONLY_CONT:-0}" != 1 ]; then
    /bin/bash "$ROOT/test/unit.sh"
    unit_rc=$?
fi

if [ "${ONLY_UNIT:-0}" != 1 ] && [ "${NO_CONT:-0}" != 1 ]; then
    if ! command -v kiri >/dev/null 2>&1; then
        printf 'kiri not found; install Kiri or use --no-container\n' >&2
        exit 2
    fi
    /bin/bash "$ROOT/test/lib/container.sh"
    cont_rc=$?
fi

if [ "${BOOTUP_TEST_MACOS:-0}" = 1 ]; then
    /bin/bash "$ROOT/test/macos/run.sh"
    mac_rc=$?
fi

/bin/bash "$ROOT/test/coverage/report.sh"
cov_rc=$?
[ "$cov_rc" -ne 0 ] && exit 3

[ "$unit_rc" -eq 0 ] && [ "$cont_rc" -eq 0 ] && [ "$mac_rc" -eq 0 ]
