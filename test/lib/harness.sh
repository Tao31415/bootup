# 定义抽取：把 bootup.sh 的函数定义按“原行号”抽到片段中，其余行留空。
# 这样 xtrace 的行号可直接与 bootup.sh 合并。修改 bootup.sh 后需同步 KEEP 范围。
ROOT="${ROOT:-$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)}"
BOOTUP="${BOOTUP:-$ROOT/bootup.sh}"
TMP="${TMP:-$ROOT/test/.tmp}"
SNIPPET="${SNIPPET:-$TMP/snippet.sh}"

KEEP="37-82,84-86,88-94,96-102,104-112,115-130,132-141,222-225,247-280,282-287,289-342,385-391,399-409,412-430,433-441,444-457,539-555,558-650,707-718,720-727,729-824,827-882,888-913,954-971,1044-1079"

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
OS=linux
PKG=mise
BREW_BIN=""
SUDO=""
TOOLS=\$(catalog_emit mise DEFAULT)
TOOLS_BREW=\$(catalog_emit brew DEFAULT)
$body
EOF
}
