#!/bin/bash
# 用 kiri 在四个 Linux 镜像中运行集成测试；镜像缺失时自动 pull。
set +e
ROOT="${ROOT:-$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)}"
TMP="${TMP:-$ROOT/test/.tmp}"
COV_DIR="${COV_DIR:-$TMP/cov}"
export ROOT TMP COV_DIR

IMAGES="ubuntu:24.04 ubuntu:26.04 fedora:44 fedora:45"
LOG_DIR="$TMP/logs"
mkdir -p "$LOG_DIR" "$TMP/home" "$COV_DIR/traces"

image_present() {
    kiri image inspect "$1" >/dev/null 2>&1
}

ensure_image() {
    if image_present "$1"; then return 0; fi
    printf 'pulling %s\n' "$1" >&2
    kiri pull "$1" >/dev/null 2>&1
}

pass=0
fail=0
for image in $IMAGES; do
    safe=${image//:/_}
    log="$LOG_DIR/$safe.log"
    if ! ensure_image "$image"; then
        printf 'IMAGE %-14s FAIL (pull failed)\n' "$image"
        fail=$((fail + 1))
        continue
    fi
    kiri run --rm \
        -v "$ROOT:/src" \
        -w /src \
        -e HOME=/src/test/.tmp/home \
        -e COV_DIR=/src/test/.tmp/cov \
        -e BOOTUP_TEST_IMAGE="$image" \
        "$image" \
        bash /src/test/integration_linux.sh "$image" > "$log" 2>&1
    rc=$?
    if [ "$rc" -eq 0 ]; then
        printf 'IMAGE %-14s PASS (log=%s)\n' "$image" "$log"
        pass=$((pass + 1))
    else
        printf 'IMAGE %-14s FAIL rc=%d (log=%s)\n' "$image" "$rc" "$log"
        tail -30 "$log" >&2
        fail=$((fail + 1))
    fi
done

printf '\n== containers: %d passed, %d failed ==\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
