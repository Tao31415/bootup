# 定义抽取：把 bootup.sh 的函数定义按“原行号”抽到片段中，其余行留空。
# 这样 xtrace 的行号可直接与 bootup.sh 合并。修改 bootup.sh 后需同步 KEEP 范围。
ROOT="${ROOT:-$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)}"
BOOTUP="${BOOTUP:-$ROOT/bootup.sh}"
TMP="${TMP:-$ROOT/test/.tmp}"
SNIPPET="${SNIPPET:-$TMP/snippet.sh}"

KEEP="38-83,85-87,89-95,97-103,105-113,116-131,133-142,229-232,254-289,291-296,298-353,396-402,410-420,423-441,444-452,455-468,472-481,484-495,498-532,535-545,547-587,589-619,621-640,643-708,722-738,741-851,908-919,921-928,930-1025,1028-1083,1089-1114,1163-1180,1184-1227,1253-1263,1265-1288"

make_snippet() {
    mkdir -p "$TMP"
    awk -v keep="$KEEP" '
        BEGIN {
            n = split(keep, a, ",")
            for (i = 1; i <= n; i++) {
                split(a[i], r, "-")
                lo = r[1]; hi = (r[2] ? r[2] : r[1])
                for (k = lo; k <= hi; k++) want[k] = 1
            }
        }
        { if (want[NR]) print; else print "" }
    ' "$BOOTUP" > "$SNIPPET"
}

# make_driver <file> <body>：生成可独立 xtrace 的驱动脚本
make_driver() {
    local file="$1" body="$2"
    cat > "$file" <<EOF
#!/bin/bash
set +e
source "$SNIPPET"
BOOTUP_VERSION="0.3.0"
BOOTUP_REPO="https://github.com/Tao31415/bootup"
BOOTUP_ISSUES="https://github.com/Tao31415/bootup/issues"
ROOT="$ROOT"
RESOURCES="$ROOT/resources"
STATE_DIR="$TMP/home/.local/state/bootup"
HOME="$TMP/home"
DRY_RUN=0
CONFIG_ONLY=0
TOOLS_NONE=0
NEED_GIT=0
USE_USTC=0
APT_MIRROR_CHANGED=0
CLT_OK=0
OS=linux
PKG=mise
BREW_BIN=""
SUDO=""
TOOLS=\$(catalog_emit mise DEFAULT)
TOOLS_BREW=\$(catalog_emit brew DEFAULT)
$body
EOF
}
