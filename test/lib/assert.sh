# 简单断言库（bash 3.2 兼容；调用方不要 set -e）
ASSERT_PASS=0
ASSERT_FAIL=0
ASSERT_SKIP=0
ASSERT_CURRENT=""
ASSERT_LAST_OUT=""
RC=0

assert_group() {
    ASSERT_CURRENT="$1"
    printf '\n## %s\n' "$1"
}

_pass() {
    ASSERT_PASS=$((ASSERT_PASS + 1))
    printf '  ok   %s\n' "$1"
}

_fail() {
    ASSERT_FAIL=$((ASSERT_FAIL + 1))
    printf '  FAIL %s\n' "$1"
    printf '       expected: %s\n' "$2" >&2
    printf '       actual:   %s\n' "$3" >&2
}

skip() {
    ASSERT_SKIP=$((ASSERT_SKIP + 1))
    printf '  skip %s — %s\n' "$1" "${2:-}"
}

assert_eq() {
    if [ "$2" = "$3" ]; then _pass "$1"; else _fail "$1" "$2" "$3"; fi
}

assert_ne() {
    if [ "$2" != "$3" ]; then _pass "$1"; else _fail "$1" "not $2" "$3"; fi
}

assert_contains() {
    case "$2" in
        *"$3"*) _pass "$1" ;;
        *)      _fail "$1" "contains '$3'" "$2" ;;
    esac
}

assert_not_contains() {
    case "$2" in
        *"$3"*) _fail "$1" "not contains '$3'" "$2" ;;
        *)      _pass "$1" ;;
    esac
}

assert_true() {
    if [ "$2" -eq 0 ]; then _pass "$1"; else _fail "$1" "true(rc 0)" "rc $2"; fi
}

assert_false() {
    if [ "$2" -ne 0 ]; then _pass "$1"; else _fail "$1" "nonzero" "rc $2"; fi
}

assert_file_exists() {
    if [ -f "$2" ]; then _pass "$1"; else _fail "$1" "file $2" "missing"; fi
}

assert_exit() {
    local label="$1" want="$2"
    shift 2
    "$@" >/dev/null 2>&1
    RC=$?
    if [ "$RC" -eq "$want" ]; then _pass "$label"; else _fail "$label" "rc=$want" "rc=$RC"; fi
}

capture() {
    ASSERT_LAST_OUT=$("$@" 2>&1)
    RC=$?
}

assert_summary() {
    printf '\n== %s: %d passed, %d failed, %d skipped ==\n' \
        "${ASSERT_CURRENT:-all}" "$ASSERT_PASS" "$ASSERT_FAIL" "$ASSERT_SKIP"
    [ "$ASSERT_FAIL" -eq 0 ]
}
