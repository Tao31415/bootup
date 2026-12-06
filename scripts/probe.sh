#!/usr/bin/env bash
# =============================================================================
# bootup 跨平台探测脚本
# =============================================================================
# 用途：在 macOS / Ubuntu / Fedora 上运行一次，采集 bootup 工具链设计所需的
#       全部环境事实。输出可直接粘贴回对话。
#
# 用法：
#   bash probe.sh              # 采集
#   bash probe.sh --json       # 采集 + 追加 JSON 摘要
#
# 设计约束：
#   - 必须在 bash 3.2（macOS 自带）上能跑：不用关联数组、不用 ${v^^}、不用 mapfile
#   - 任何探测失败都不能中断脚本
#   - 不修改系统任何状态（只读）
# =============================================================================

set -u

OUT=""
add() { OUT="${OUT}${1}"$'\n'; }
sec() { add ""; add "########## ${1} ##########"; }
kv()  { add "${1}=${2}"; }
has() { command -v "$1" >/dev/null 2>&1 && echo yes || echo no; }
ver_of() { "$@" --version 2>/dev/null | head -n1; }

# ---------------------------------------------------------------- 1. 平台识别
sec "1. PLATFORM"
kv "uname_s"  "$(uname -s)"
kv "uname_m"  "$(uname -m)"
kv "uname_r"  "$(uname -r)"
kv "hostname" "$(hostname 2>/dev/null || echo unknown)"

if [ "$(uname -s)" = "Darwin" ]; then
    kv "platform" "macos"
    kv "sw_vers_product" "$(sw_vers -productName 2>/dev/null || echo unknown)"
    kv "sw_vers_version" "$(sw_vers -productVersion 2>/dev/null || echo unknown)"
    kv "sw_vers_build"   "$(sw_vers -buildVersion 2>/dev/null || echo unknown)"
    kv "xcode_select"    "$(xcode-select -p 2>/dev/null || echo NOT_INSTALLED)"
    kv "brew_prefix"     "$(brew --prefix 2>/dev/null || echo NOT_INSTALLED)"
    kv "brew_version"    "$(brew --version 2>/dev/null | head -n1 || echo NOT_INSTALLED)"
    kv "system_fish"     "$(/usr/bin/fish --version 2>/dev/null || echo NOT_PRESENT)"
    kv "system_bash"     "$(/bin/bash --version 2>/dev/null | head -n1 || echo unknown)"
else
    kv "platform" "linux"
    if [ -r /etc/os-release ]; then
        # shellcheck disable=SC1091
        . /etc/os-release
        kv "os_id"             "${ID:-unknown}"
        kv "os_version_id"     "${VERSION_ID:-unknown}"
        kv "os_version_codename" "${VERSION_CODENAME:-none}"
        kv "os_pretty_name"    "${PRETTY_NAME:-unknown}"
        kv "os_id_like"        "${ID_LIKE:-none}"
    fi
    kv "glibc"            "$(ldd --version 2>/dev/null | head -n1)"
    kv "system_bash"      "$(/bin/bash --version 2>/dev/null | head -n1)"
    kv "systemctl_state"  "$(systemctl is-system-running 2>/dev/null || echo unavailable)"
    kv "xrdp_or_desktop"  "${XDG_CURRENT_DESKTOP:-none}/${XDG_SESSION_TYPE:-none}"
fi

# ------------------------------------------------------------------ 2. WSL 检测
sec "2. WSL_DETECTION"
if grep -qi microsoft /proc/version 2>/dev/null; then
    kv "is_wsl" "yes"
    kv "wsl_distro_name" "${WSL_DISTRO_NAME:-unset}"
    kv "wsl_interop"     "${WSL_INTEROP:-unset}"
    kv "proc_version"     "$(head -c 200 /proc/version 2>/dev/null)"
    kv "wsl_conf_exists" "$([ -f /etc/wsl.conf ] && echo yes || echo no)"
    kv "wsl_conf_content" "$(tr '\n' '|' < /etc/wsl.conf 2>/dev/null || echo empty)"
    kv "host_ip_default_route" "$(ip route show default 2>/dev/null | awk '{print $3}')"
    kv "resolv_conf_nameserver" "$(awk '/^nameserver/{print $2}' /etc/resolv.conf 2>/dev/null | head -1)"
else
    kv "is_wsl" "no"
fi

# --------------------------------------------------- 3. 包管理器候选版本（核心）
sec "3. PACKAGE_CANDIDATE_VERSIONS"
kv "note" "apt 需先 apt-get update，Candidate 才准确"

PKGS="neovim starship fish gh zoxide btop tree-sitter-cli lazygit ripgrep fd-find fd make cmake gcc curl unzip git"

if [ "$(uname -s)" = "Darwin" ] && command -v brew >/dev/null 2>&1; then
    kv "manager" "brew"
    for p in $PKGS; do
        v=$(brew info --json=v2 "$p" 2>/dev/null \
            | sed -n 's/.*"stable": *"\([^"]*\)".*/\1/p' | head -1)
        [ -z "$v" ] && v=$(brew info --json=v2 "$p" 2>/dev/null \
            | tr ',' '\n' | sed -n 's/.*"stable":"\([^"]*\)".*/\1/p' | head -1)
        kv "brew:$p" "${v:-NOT_FOUND}"
    done
    brew_cask_ver() {
        v=$(brew info --cask "$1" 2>/dev/null | sed -n '1{ s/^==> //; s/^[^:]*: *//; s/ .*//; p; }')
        echo "${v:-NOT_FOUND}"
    }
    kv "brew_cask_firefox"   "$(brew_cask_ver firefox)"
    kv "brew_cask_vscode"    "$(brew_cask_ver visual-studio-code)"
elif command -v apt-cache >/dev/null 2>&1; then
    kv "manager" "apt"
    for p in $PKGS; do
        v=$(apt-cache policy "$p" 2>/dev/null | awk '/Candidate:/{print $2; exit}')
        inst=$(apt-cache policy "$p" 2>/dev/null | awk '/Installed:/{print $2; exit}')
        kv "apt:$p" "${v:-NOT_FOUND}"
        kv "apt_installed:$p" "${inst:-none}"
    done
    kv "apt_sources_files" "$(ls -1 /etc/apt/sources.list /etc/apt/sources.list.d/*.sources /etc/apt/sources.list.d/*.list 2>/dev/null | tr '\n' ' ')"
    kv "apt_universe_enabled" "$(apt-cache policy neovim 2>/dev/null | grep -q universe && echo yes || echo no)"
    kv "apt_ubuntu_sources_content" "$(tr '\n' '|' < /etc/apt/sources.list.d/ubuntu.sources 2>/dev/null || echo empty)"
elif command -v dnf >/dev/null 2>&1; then
    kv "manager" "dnf"
    for p in $PKGS; do
        v=$(dnf repoquery --latest-limit 1 --qf '%{version}' "$p" 2>/dev/null | head -1)
        [ -z "$v" ] && v=$(dnf5 repoquery --latest-limit 1 --qf '%{version}' "$p" 2>/dev/null | head -1)
        kv "dnf:$p" "${v:-NOT_FOUND}"
    done
    kv "dnf_version"        "$(dnf --version 2>/dev/null | head -1)"
    kv "dnf5_version"       "$(dnf5 --version 2>/dev/null | head -1 || echo none)"
    kv "dnf5_plugins"       "$(rpm -q dnf5-plugins 2>/dev/null || echo NOT_INSTALLED)"
    kv "repo_etc_yum"       "$(ls -1 /etc/yum.repos.d/*.repo 2>/dev/null | tr '\n' ' ')"
    kv "repo_usr_dnf5"      "$(ls -1 /usr/share/dnf5/repos.d/*.repo 2>/dev/null | tr '\n' ' ')"
    kv "override_dir"       "$(ls -1 /etc/dnf/repos.override.d/ 2>/dev/null | tr '\n' ' ')"
    kv "override_content"   "$(tr '\n' '|' < /etc/dnf/repos.override.d/99-config_manager.repo 2>/dev/null || echo empty)"
else
    kv "manager" "UNKNOWN"
fi

# ------------------------------------------------- 4. Shell 原语可用性（关键）
sec "4. SHELL_PRIMITIVES"
kv "note" "这些直接决定 shell/ 层能否跨平台"

t_sort_v() { printf '0.9.5\n0.11.2\n' | sort -V >/dev/null 2>&1; }
t_sort_h() { printf '1K\n' | sort -h >/dev/null 2>&1; }
t_sed_i_bsd() { f=$(mktemp); echo x > "$f"; sed -i '' 's/x/y/' "$f" 2>/dev/null && grep -q y "$f"; rm -f "$f"; }
t_sed_i_gnu() { f=$(mktemp); echo x > "$f"; sed -i 's/x/y/' "$f" 2>/dev/null && grep -q y "$f"; rm -f "$f"; }
t_readlink_f() { readlink -f /tmp >/dev/null 2>&1; }
t_realpath()   { realpath /tmp >/dev/null 2>&1; }
t_realpath_m() { realpath -m /tmp/nope >/dev/null 2>&1; }
t_date_d()     { date -d '2020-01-01' >/dev/null 2>&1; }
t_grep_P()     { echo abc | grep -P 'a' >/dev/null 2>&1; }
t_head_q()     { head -q /dev/null >/dev/null 2>&1; }
t_tac()        { tac /dev/null >/dev/null 2>&1; }
t_timeout()    { timeout 1 true >/dev/null 2>&1; }
t_gsort()      { command -v gsort >/dev/null 2>&1; }
t_gsed()       { command -v gsed >/dev/null 2>&1; }
t_greadlink()  { command -v greadlink >/dev/null 2>&1; }
t_mktemp_d()   { d=$(mktemp -d 2>/dev/null) && [ -d "$d" ]; rm -rf "$d"; }
t_sha256()     { echo x | sha256sum >/dev/null 2>&1; }
t_shasum256()  { echo x | shasum -a 256 >/dev/null 2>&1; }
t_find_printf(){ find /tmp -maxdepth 0 -printf '%p\n' >/dev/null 2>&1; }
t_ls_color()   { ls --color=auto /tmp >/dev/null 2>&1; }
t_stat_c()     { stat -c '%s' /tmp >/dev/null 2>&1; }
t_stat_f()     { stat -f '%z' /tmp >/dev/null 2>&1; }
t_install_d()  { d=$(mktemp -d); install -d "$d/sub" 2>/dev/null; rm -rf "$d"; }
t_awk_works()  { awk 'BEGIN{print "x"}' 2>/dev/null | grep -q x; }
t_awk_gnu()    { awk --version 2>/dev/null | grep -qi 'gnu awk'; }
t_python3()    { python3 -c 'print(1)' >/dev/null 2>&1; }
t_jq()         { echo '{}' | jq . >/dev/null 2>&1; }
t_uname_o()    { uname -o >/dev/null 2>&1; }
t_pkgconfig()  { command -v pkg-config >/dev/null 2>&1; }

r() { if "$1"; then echo yes; else echo no; fi; }
kv "sort_-V"          "$(r t_sort_v)"
kv "sort_-h"          "$(r t_sort_h)"
kv "sed_-i_BSD_style" "$(r t_sed_i_bsd)"
kv "sed_-i_GNU_style" "$(r t_sed_i_gnu)"
kv "readlink_-f"      "$(r t_readlink_f)"
kv "realpath"         "$(r t_realpath)"
kv "realpath_-m"      "$(r t_realpath_m)"
kv "date_-d"          "$(r t_date_d)"
kv "grep_-P"          "$(r t_grep_P)"
kv "head_-q"          "$(r t_head_q)"
kv "tac"              "$(r t_tac)"
kv "timeout"          "$(r t_timeout)"
kv "mktemp_-d"        "$(r t_mktemp_d)"
kv "sha256sum"        "$(r t_sha256)"
kv "shasum_-a_256"    "$(r t_shasum256)"
kv "find_-printf"     "$(r t_find_printf)"
kv "ls_--color"       "$(r t_ls_color)"
kv "stat_-c"          "$(r t_stat_c)"
kv "stat_-f"          "$(r t_stat_f)"
kv "install_-d"       "$(r t_install_d)"
kv "awk_works"        "$(r t_awk_works)"
kv "awk_is_gnu"       "$(r t_awk_gnu)"
kv "python3"          "$(r t_python3)"
kv "jq"               "$(r t_jq)"
kv "uname_-o"         "$(r t_uname_o)"
kv "pkg-config"       "$(r t_pkgconfig)"
kv "gsort_present"    "$(r t_gsort)"
kv "gsed_present"     "$(r t_gsed)"
kv "greadlink_present" "$(r t_greadlink)"

# bash 版本特性
kv "bash_version"     "${BASH_VERSION:-unknown}"
if [ -n "${BASH_VERSION:-}" ]; then
    kv "bash_assoc_array" "$( [ "${BASH_VERSINFO[0]}" -ge 4 ] && echo yes || echo no )"
    kv "bash_case_conversion" "$( [ "${BASH_VERSINFO[0]}" -ge 4 ] && echo yes || echo no )"
    kv "bash_mapfile"    "$( [ "${BASH_VERSINFO[0]}" -ge 4 ] && echo yes || echo no )"
fi
kv "sh_path"          "$(command -v sh)"
kv "sh_is_bash"       "$( [ "$(readlink /bin/sh 2>/dev/null)" = "bash" ] && echo yes || echo no )"

# ----------------------------------------------- 5. 版本比较（跨平台安全实现）
sec "5. VERSION_COMPARE"
kv "note" "验证 ver_ge 的两套实现是否一致"

cat > /tmp/bootup_verge_$$.awk <<'AWKEOF'
function seg(s, out,   n,a,i,c) {
  n = split(s, a, /[.\-+_~]/)
  for (i = 1; i <= n; i++) {
    c = a[i]
    gsub(/[^0-9].*/, "", c)
    out[i] = (c == "") ? 0 : c + 0
  }
  return n
}
function vcmp(a, b,   na, nb, xa, xb, i, n) {
  na = seg(a, xa); nb = seg(b, xb)
  n = (na > nb) ? na : nb
  for (i = 1; i <= n; i++) {
    if (xa[i] > xb[i]) return 1
    if (xa[i] < xb[i]) return -1
  }
  return 0
}
BEGIN {
  n = split(ARGV[1], pairs, ",")
  for (i = 1; i <= n; i++) {
    split(pairs[i], p, "|")
    r = vcmp(p[1], p[2])
    if (r >= 0) print p[1] " >= " p[2] " : OK"
    else          print p[1] " >= " p[2] " : FAIL"
  }
}
AWKEOF

PAIRS="0.9.5|0.11.2,0.11.6|0.11.2,0.11.2|0.11.2,1.22.1|0.11.2,4.2.1|3.4.0,1.27.0|0.11.2,0.9.5-6ubuntu2|0.11.2,1.22.1-9ubuntu1|0.11.2,0.12.6|0.11.2"

VERGE_OUT=$(awk -f /tmp/bootup_verge_$$.awk "$PAIRS" 2>/dev/null)
[ -n "$VERGE_OUT" ] && add "$VERGE_OUT"
rm -f /tmp/bootup_verge_$$.awk

kv "sort_-V_path" "$(if printf '0.9.5\n0.11.2\n' | sort -V 2>/dev/null | head -1 | grep -q 0.9.5; then echo 'sort -V 可用且版本序正确'; else echo 'sort -V 不可用或非版本序（需用 awk 实现）'; fi)"

# ------------------------------------------------- 6. 已安装的工具版本
sec "6. INSTALLED_TOOLS"
for t in fish starship nvim lazyvim zoxide btop gh mise opencode go node npm python3 git curl tree-sitter ripgrep fd lazygit; do
    p=$(command -v "$t" 2>/dev/null)
    if [ -n "$p" ]; then
        case "$t" in
            fish)     v=$(fish --version 2>/dev/null | head -1) ;;
            starship) v=$(starship --version 2>/dev/null | head -1) ;;
            nvim)     v=$(nvim --version 2>/dev/null | head -1) ;;
            gh)       v=$(gh --version 2>/dev/null | head -1) ;;
            mise)     v=$(mise --version 2>/dev/null | head -1) ;;
            opencode) v=$(opencode --version 2>/dev/null | head -1) ;;
            go)       v=$(go version 2>/dev/null | head -1) ;;
            node)     v=$(node --version 2>/dev/null | head -1) ;;
            npm)      v=$(npm --version 2>/dev/null | head -1) ;;
            tree-sitter) v=$(tree-sitter --version 2>/dev/null | head -1) ;;
            lazyvim)  v="(dir)"; ;;
            *)        v=$("$t" --version 2>/dev/null | head -1) ;;
        esac
        kv "$t" "${v:-unknown} @ ${p}"
    else
        kv "$t" "NOT_INSTALLED"
    fi
done
kv "fish_config_exists" "$([ -d "$HOME/.config/fish" ] && echo yes || echo no)"
kv "nvim_config_exists" "$([ -d "$HOME/.config/nvim" ] && echo yes || echo no)"
kv "starship_toml_exists" "$([ -f "$HOME/.config/starship.toml" ] && echo yes || echo no)"
kv "nvm_exists"         "$([ -d "$HOME/.nvm" ] && echo yes || echo no)"

# ------------------------------------------------------- 7. 路径与权限
sec "7. PATHS_PERMISSIONS"
kv "HOME"       "$HOME"
kv "SHELL_env"  "${SHELL:-unset}"
if command -v getent >/dev/null 2>&1; then
    kv "default_shell_passwd" "$(getent passwd "$(id -un)" 2>/dev/null | cut -d: -f7 || echo unknown)"
else
    # macOS 无 getent：用 dscl 读 UserShell
    kv "default_shell_passwd" "$(dscl . -read "/Users/$(id -un)" UserShell 2>/dev/null | awk '{print $2}' || echo unknown)"
fi
kv "etc_shells" "$(tr '\n' '|' < /etc/shells 2>/dev/null || echo none)"
kv "PATH"       "$PATH"
for d in "$HOME/.local/bin" "$HOME/.config" "$HOME/.config/fish" "$HOME/.local/share" /usr/local/bin /opt/homebrew/bin; do
    if [ -d "$d" ]; then
        kv "dir:$d" "exists writable=$( [ -w "$d" ] && echo yes || echo no )"
    else
        kv "dir:$d" "missing"
    fi
done
kv "sudo_noninteractive" "$(sudo -n true 2>/dev/null && echo yes || echo no)"
kv "can_write_etc" "$(sudo -n test -w /etc 2>/dev/null && echo yes || echo no)"
kv "id" "$(id 2>/dev/null)"

# ------------------------------------------------------- 8. 网络 / 镜像可达性
sec "8. NETWORK_MIRRORS"
kv "note" "各镜像站 HEAD 请求耗时（毫秒），用于验证镜像可达性"

probe_url() {
    u="$1"
    if command -v curl >/dev/null 2>&1; then
        r=$(curl -sS -o /dev/null -w '%{http_code} %{time_total}' --max-time 8 -I "$u" 2>/dev/null)
    else
        r="no-curl"
    fi
    kv "url:$u" "$r"
}

if [ "$(uname -s)" = "Darwin" ]; then
    probe_url "https://mirrors.ustc.edu.cn/ubuntu/"
    probe_url "https://mirrors.tuna.tsinghua.edu.cn/ubuntu/"
    probe_url "https://mirrors.nju.edu.cn/ubuntu/"
    probe_url "https://mirrors.ustc.edu.cn/homebrew-bottles/"
    probe_url "https://mirrors.ustc.edu.cn/homebrew-bottles/api/"
    probe_url "https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles/api/"
    probe_url "https://mirrors.nju.edu.cn/homebrew-bottles/api/"
    probe_url "https://mirrors.ustc.edu.cn/brew.git/"
    probe_url "https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/brew.git/"
else
    probe_url "https://mirrors.ustc.edu.cn/ubuntu/"
    probe_url "https://mirrors.tuna.tsinghua.edu.cn/ubuntu/"
    probe_url "https://mirrors.nju.edu.cn/ubuntu/"
    probe_url "https://mirrors.ustc.edu.cn/fedora/"
    probe_url "https://mirrors.tuna.tsinghua.edu.cn/fedora/"
    probe_url "https://mirrors.nju.edu.cn/fedora/"
fi
probe_url "https://github.com/"
probe_url "https://gitee.com/"

# ---------------------------------------------------------------- 9. 代理状态
sec "9. PROXY"
kv "http_proxy"  "${http_proxy:-unset}"
kv "https_proxy" "${https_proxy:-unset}"
kv "all_proxy"   "${all_proxy:-unset}"
kv "no_proxy"    "${no_proxy:-unset}"

# ------------------------------------------------------------------ 输出
echo "$OUT"
if [ "${1:-}" = "--json" ]; then
    echo ""
    echo "########## JSON_SUMMARY ##########"
    printf '{"platform":"%s","os_id":"%s","os_version":"%s","codename":"%s","arch":"%s","is_wsl":"%s","sort_V":"%s","bash":"%s"}\n' \
        "$(uname -s)" "${ID:-}" "${VERSION_ID:-}" "${VERSION_CODENAME:-}" "$(uname -m)" \
        "$( [ -f /proc/version ] && (grep -qi microsoft /proc/version && echo true || echo false) || echo false)" \
        "$(t_sort_v && echo true || echo false)" "${BASH_VERSION:-unknown}"
fi
