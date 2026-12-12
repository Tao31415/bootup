#!/bin/bash
# macOS 测试套件入口。默认只提示；设置 BOOTUP_TEST_MACOS=1 才真正运行。
set +e
ROOT="${ROOT:-$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)}"

if [ "${BOOTUP_TEST_MACOS:-0}" != 1 ]; then
    printf 'macOS suite is write-only for now. Run with BOOTUP_TEST_MACOS=1 bash %s\n' "$0"
    exit 0
fi

fail=0
for s in brew_detection.sh doctor.sh config_write.sh; do
    printf '\n=== %s ===\n' "$s"
    /bin/bash "$ROOT/test/macos/$s"
    [ $? -eq 0 ] || fail=$((fail + 1))
done
exit $fail
