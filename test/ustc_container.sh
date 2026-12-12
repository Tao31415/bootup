#!/bin/bash
# opt-in：在一次性 Linux 容器中真实切换 apt/dnf 到 USTC 并验证。
# 默认不运行；设置 BOOTUP_TEST_USTC_REAL=1 才执行。
set +e
ROOT="${ROOT:-$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)}"

if [ "${BOOTUP_TEST_USTC_REAL:-0}" != 1 ]; then
    printf 'USTC real test is opt-in. Run: BOOTUP_TEST_USTC_REAL=1 bash %s\n' "$0"
    exit 0
fi

IMAGES="ubuntu:24.04 fedora:45"
pass=0; fail=0

for image in $IMAGES; do
    printf '\n=== %s ===\n' "$image"
    case "$image" in
        ubuntu*)
            check='grep -Rq "mirrors.ustc.edu.cn" /etc/apt/sources.list /etc/apt/sources.list.d/ 2>/dev/null &&
                   { grep -Rq "security.ubuntu.com" /etc/apt/sources.list /etc/apt/sources.list.d/ 2>/dev/null ||
                     grep -Rq "ports.ubuntu.com/ubuntu-ports" /etc/apt/sources.list /etc/apt/sources.list.d/ 2>/dev/null; } &&
                   apt-get update -qq'
            ;;
        fedora*)
            check='grep -Fq "$releasever" /etc/dnf/repos.override.d/99-ustc.repo &&
                   grep -Fq "$basearch" /etc/dnf/repos.override.d/99-ustc.repo &&
                   grep -q "mirrors.ustc.edu.cn" /etc/dnf/repos.override.d/99-ustc.repo &&
                   dnf -q repolist >/dev/null'
            ;;
    esac
    kiri run --rm -v "$ROOT:/src" -w /src "$image" bash -c \
        "bash /src/bootup.sh --use-ustc-mirror --no-tools --skip-shell --skip-font >/tmp/ustc.log 2>&1 && $check"
    rc=$?
    if [ "$rc" -eq 0 ]; then
        printf 'USTC %-14s PASS\n' "$image"
        pass=$((pass + 1))
    else
        printf 'USTC %-14s FAIL rc=%d\n' "$image" "$rc"
        fail=$((fail + 1))
    fi
done

printf '\n== ustc real: %d passed, %d failed ==\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
