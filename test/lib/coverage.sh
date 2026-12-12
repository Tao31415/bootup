# 覆盖率采集：xtrace 行号 + 用例矩阵
ROOT="${ROOT:-$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)}"
BOOTUP="${BOOTUP:-$ROOT/bootup.sh}"
COV_DIR="${COV_DIR:-$ROOT/test/.tmp/cov}"

mkdir -p "$COV_DIR/traces"

# 生成带 PS4 的可执行副本：替换第 2 行注释，保持所有行号与 bootup.sh 一致。
# bash 5 不导入环境里的 PS4，因此必须在被跟踪脚本内部设置。
make_trace_copy() {
    local dst="$COV_DIR/bootup.trace.sh"
    awk 'NR==2 { printf "PS4=%c+L${LINENO}:%c\n", 39, 39; next } { print }' "$BOOTUP" > "$dst"
    printf '%s' "$dst"
}

# trace_bootup <tracefile> <bootup args...> ：保留 bootup 自身的退出码
trace_bootup() {
    local tf="$1"
    shift
    : > "$tf"
    /bin/bash -x "$(make_trace_copy)" "$@" 2>>"$tf"
    local rc=$?
    if [ -n "${ASSERT_CURRENT:-}" ]; then
        printf '%s|%d|%s\n' "$ASSERT_CURRENT" "$rc" "$tf" >> "$COV_DIR/cases.trace"
    fi
    return $rc
}

# trace_snippet <tracefile> <driver> ：驱动脚本按原行号 source 抽取片段
trace_snippet() {
    local tf="$1" driver="$2"
    : > "$tf"
    env PS4='+L${LINENO}:' /bin/bash -x "$driver" 2>>"$tf"
    local rc=$?
    if [ -n "${ASSERT_CURRENT:-}" ]; then
        printf '%s|%d|%s\n' "$ASSERT_CURRENT" "$rc" "$tf" >> "$COV_DIR/cases.trace"
    fi
    return $rc
}

mark_case() {
    printf '%s\n' "$1" >> "$COV_DIR/cases.seen"
}

reset_cov() {
    rm -rf "$COV_DIR"
    mkdir -p "$COV_DIR/traces"
    : > "$COV_DIR/cases.seen"
    : > "$COV_DIR/cases.trace"
}
