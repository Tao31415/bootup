#!/bin/bash
# 宿主机单元 / 静态测试（bash 3.2 兼容）
set +e
ROOT="${ROOT:-$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)}"
BOOTUP="$ROOT/bootup.sh"
TMP="${TMP:-$ROOT/test/.tmp}"
COV_DIR="${COV_DIR:-$TMP/cov}"
export ROOT BOOTUP TMP COV_DIR

. "$ROOT/test/lib/assert.sh"
. "$ROOT/test/lib/coverage.sh"
. "$ROOT/test/lib/harness.sh"

mkdir -p "$TMP/home" "$TMP/fakebin" "$COV_DIR/traces"
make_snippet

catalog_lines() {
    awk 'BEGIN { on=0 } /^CATALOG=/ { on=1; next } on && /^\047/ { exit } on && !/^[[:space:]]*#/ && NF { print }' "$BOOTUP"
}

helper_case() {
    local cid="$1" body="$2" expected="$3"
    mark_case "$cid"
    assert_group "$cid"
    make_driver "$TMP/driver.sh" "$body"
    trace_snippet "$COV_DIR/traces/$cid.trace" "$TMP/driver.sh" >/dev/null 2>&1
    capture /bin/bash "$TMP/driver.sh"
    assert_true "$cid rc" "$RC"
    assert_eq "$cid output" "$expected" "$ASSERT_LAST_OUT"
}

helper_contains() {
    local cid="$1" body="$2" needle="$3"
    mark_case "$cid"
    assert_group "$cid"
    make_driver "$TMP/driver.sh" "$body"
    trace_snippet "$COV_DIR/traces/$cid.trace" "$TMP/driver.sh" >/dev/null 2>&1
    capture /bin/bash "$TMP/driver.sh"
    assert_true "$cid rc" "$RC"
    assert_contains "$cid output" "$ASSERT_LAST_OUT" "$needle"
}

# ---------- 静态检查 ----------
mark_case unit_static_bash_n
assert_group unit_static_bash_n
capture /bin/bash -n "$BOOTUP"
assert_true 'bash -n' "$RC"

mark_case unit_static_no_bash4
assert_group unit_static_no_bash4
capture grep -nE 'declare -A|typeset -A|mapfile|readarray|\$\{[A-Za-z_]+\^\^\}' "$BOOTUP"
ASSERT_LAST_OUT=$(printf '%s\n' "$ASSERT_LAST_OUT" | grep -v '^[0-9]*:#')
assert_eq 'no bash4 constructs' '' "$ASSERT_LAST_OUT"

mark_case unit_static_resources
assert_group unit_static_resources
for f in resources/fish/config.fish resources/fish/conf.d/00-mise.fish \
         resources/fish/conf.d/00-brew.fish resources/starship.toml resources/FiraCode.zip; do
    assert_file_exists "$f" "$ROOT/$f"
done

# ---------- CATALOG 不变量 ----------
mark_case unit_catalog_rows
assert_group unit_catalog_rows
assert_eq 'catalog rows' 40 "$(catalog_lines | wc -l | tr -d ' ')"

mark_case unit_catalog_defaults
assert_group unit_catalog_defaults
assert_eq 'default=1 rows' 12 "$(catalog_lines | awk -F'|' '$7==1' | wc -l | tr -d ' ')"

mark_case unit_catalog_fields
assert_group unit_catalog_fields
assert_eq 'all rows have 7 fields' '' "$(catalog_lines | awk -F'|' 'NF!=7')"

mark_case unit_catalog_unique_ids
assert_group unit_catalog_unique_ids
assert_eq 'no duplicate ids' '' "$(catalog_lines | awk -F'|' '{print $1}' | sort | uniq -d)"

mark_case unit_catalog_platforms
assert_group unit_catalog_platforms
assert_eq 'platform in cli/mac/cask' '' "$(catalog_lines | awk -F'|' '$6!="cli" && $6!="mac" && $6!="cask"')"

mark_case unit_catalog_default_flag
assert_group unit_catalog_default_flag
assert_eq 'default in 0/1' '' "$(catalog_lines | awk -F'|' '$7!="0" && $7!="1"')"

mark_case unit_catalog_git_only_default_nomise
assert_group unit_catalog_git_only_default_nomise
assert_eq 'only git has no mise spec among defaults' 'git' "$(catalog_lines | awk -F'|' '$7==1 && $6=="cli" && $3=="-" {print $1}')"

# ---------- helper 单元测试 ----------
helper_case unit_helper_id_in_selection \
    'if id_in_selection nvim " nvim fish "; then printf yes; else printf no; fi; if id_in_selection missing " nvim fish "; then printf yes; else printf no; fi' \
    'yesno'
helper_case unit_helper_pad_ids \
    'printf "%s" "$(pad_ids " fish nvim fish ")"' \
    ' fish nvim '
helper_case unit_helper_catalog_gate \
    'catalog_gate nvim 1 ALL; printf %s $?; catalog_gate nvim 0 DEFAULT; printf %s $?; catalog_gate nvim 1 DEFAULT; printf %s $?' \
    '010'
helper_case unit_helper_catalog_has_id \
    'if catalog_has_id neovim; then printf yes; else printf no; fi; if catalog_has_id nope; then printf yes; else printf no; fi' \
    'yesno'
helper_case unit_helper_catalog_emit_mise \
    'catalog_emit mise DEFAULT | wc -l | tr -d " "' '10'
helper_case unit_helper_catalog_emit_brew \
    'catalog_emit brew DEFAULT | wc -l | tr -d " "' '12'
helper_case unit_helper_catalog_ids \
    'printf "%s %s" "$(catalog_ids ALL | wc -w | tr -d " ")" "$(catalog_ids DEFAULT | wc -w | tr -d " ")"' \
    '40 12'

helper_case unit_tool_installed_cli_present \
    'mkdir -p "$TMP/fakebin"; : > "$TMP/fakebin/nvim"; chmod +x "$TMP/fakebin/nvim"; PATH="$TMP/fakebin:$PATH"; if tool_installed neovim nvim cli; then printf yes; else printf no; fi' \
    'yes'
helper_case unit_tool_installed_cli_absent \
    'if tool_installed nope nope-cli cli; then printf yes; else printf no; fi' \
    'no'
helper_case unit_tool_installed_cask \
    'mkdir -p "$TMP/fakebin"; printf "#!/bin/bash\\n[ \$1 = list ] && [ \$2 = --cask ] && [ \$3 = obs ]\\n" > "$TMP/fakebin/brew"; chmod +x "$TMP/fakebin/brew"; PATH="$TMP/fakebin:$PATH"; if tool_installed obs - cask; then printf yes; else printf no; fi' \
    'yes'
helper_case unit_tool_installed_formula_dash \
    'mkdir -p "$TMP/fakebin"; printf "#!/bin/bash\\n[ \$1 = list ] && [ \$2 = --formula ] && [ \$3 = glowm ]\\n" > "$TMP/fakebin/brew"; chmod +x "$TMP/fakebin/brew"; PATH="$TMP/fakebin:$PATH"; if tool_installed glowm - cli; then printf yes; else printf no; fi' \
    'yes'

helper_contains unit_helper_run_dry_run \
    'DRY_RUN=1; rm -f "$TMP/marker"; run touch "$TMP/marker"; [ -f "$TMP/marker" ] && printf exists || printf absent' \
    '[dry-run]'
helper_case unit_helper_run_exec \
    'DRY_RUN=0; rm -f "$TMP/marker"; run touch "$TMP/marker"; [ -f "$TMP/marker" ] && printf exists || printf absent' \
    'exists'
helper_contains unit_helper_sudo_run_dry \
    'DRY_RUN=1; sudo_run echo hi' \
    '[dry-run]'
helper_contains unit_install_file_dry_run \
    'DRY_RUN=1; rm -f "$TMP/cfg"; install_file "$ROOT/resources/starship.toml" "$TMP/cfg"; [ -f "$TMP/cfg" ] && printf exists || printf absent' \
    '[dry-run] cp'
helper_case unit_install_file_real \
    'DRY_RUN=0; rm -f "$TMP/src" "$TMP/dst" "$TMP"/dst.bak.*; printf old > "$TMP/src"; printf old > "$TMP/dst"; install_file "$TMP/src" "$TMP/dst" >/dev/null 2>&1; printf new > "$TMP/src"; install_file "$TMP/src" "$TMP/dst" >/dev/null 2>&1; ls "$TMP"/dst.bak.* 2>/dev/null | wc -l | tr -d " "' \
    '1'
helper_case unit_ensure_source_line_idempotent \
    'DRY_RUN=0; : > "$TMP/rc"; ensure_source_line "$TMP/rc" "source /x" >/dev/null; ensure_source_line "$TMP/rc" "source /x" >/dev/null; grep -c "^source /x$" "$TMP/rc"' \
    '1'
helper_case unit_write_config_file \
    'DRY_RUN=0; rm -f "$TMP/wcfg"; write_config_file "abc" "$TMP/wcfg" >/dev/null; wc -l < "$TMP/wcfg" | tr -d " "' \
    '1'
helper_contains unit_ensure_git_dry_run \
    'command() { if [ "$1" = -v ] && [ "$2" = git ]; then return 1; fi; builtin command "$@"; }; NEED_GIT=1; DRY_RUN=1; OS=linux; ensure_git' \
    '通过系统包管理器安装 git'
helper_contains unit_ensure_git_apt \
    'command() { if [ "$1" = -v ] && [ "$2" = git ]; then return 1; fi; builtin command "$@"; }; sudo_run() { printf "%s\n" "$*" >> "$TMP/apt.log"; }; mkdir -p "$TMP/fakebin"; printf "#!/bin/bash\nexit 0\n" > "$TMP/fakebin/apt-get"; chmod +x "$TMP/fakebin/apt-get"; PATH="$TMP/fakebin:$PATH"; rm -f "$TMP/apt.log"; NEED_GIT=1; DRY_RUN=0; OS=linux; ensure_git >/dev/null 2>&1; cat "$TMP/apt.log"' \
    'install -y -qq git'

helper_contains unit_version_info \
    'version_info' \
    'bootup 0.3.0 (shell-only)'
helper_contains unit_usage_output \
    'usage' \
    '--tools'
helper_case unit_completion_functions \
    'COMPLETION_SHELL=fish; print_completion | head -1; COMPLETION_SHELL=zsh; print_completion | head -1; COMPLETION_SHELL=bash; print_completion | head -1; ( COMPLETION_SHELL=powershell; print_completion ) >/dev/null 2>&1; printf %s $?' \
    'complete -c bootup -f
#compdef bootup
_bootup_completion() {
2'

helper_case unit_ustc_detect_ubuntu \
    'printf "ID=ubuntu\nVERSION_ID=\"24.04\"\nVERSION_CODENAME=noble\n" > "$TMP/osr-ubuntu"; detect_distro "$TMP/osr-ubuntu"' \
    'ubuntu|24.04|noble'
helper_case unit_ustc_detect_fedora \
    'printf "ID=fedora\nVERSION_ID=45\n" > "$TMP/osr-fedora"; detect_distro "$TMP/osr-fedora"' \
    'fedora|45|'
helper_case unit_ustc_mirror_status \
    'rm -rf "$TMP/mroot"; mkdir -p "$TMP/mroot/etc/apt/sources.list.d" "$TMP/mroot/etc/dnf/repos.override.d"; printf "URIs: https://mirrors.ustc.edu.cn/ubuntu\n" > "$TMP/mroot/etc/apt/sources.list.d/ubuntu.sources"; : > "$TMP/mroot/etc/dnf/repos.override.d/99-ustc.repo"; mirror_status "$TMP/mroot"' \
    'apt|ustc
dnf|ustc'
helper_case unit_ustc_apt_dry_run_no_write \
    'rm -rf "$TMP/fr"; mkdir -p "$TMP/fr/etc/apt"; printf "deb http://archive.ubuntu.com/ubuntu/ noble main\n" > "$TMP/fr/etc/apt/sources.list"; before=$(cat "$TMP/fr/etc/apt/sources.list"); DRY_RUN=1; out=$(ustc_apt_rewrite "$TMP/fr"); after=$(cat "$TMP/fr/etc/apt/sources.list"); case "$out" in *"[dry-run]"*) if [ "$before" = "$after" ]; then printf ok; else printf changed; fi ;; *) printf no-marker ;; esac' \
    'ok'
helper_case unit_ustc_apt_rewrite_and_backup \
    'rm -rf "$TMP/fr2"; mkdir -p "$TMP/fr2/etc/apt"; printf "deb http://archive.ubuntu.com/ubuntu/ noble main\n" > "$TMP/fr2/etc/apt/sources.list"; sudo_run() { "$@"; }; ustc_apt_rewrite "$TMP/fr2" >/dev/null; printf "%s|%s" "$(grep -c "mirrors.ustc.edu.cn" "$TMP/fr2/etc/apt/sources.list")" "$(ls "$TMP/fr2/etc/apt"/sources.list.bak.* 2>/dev/null | wc -l | tr -d " ")"' \
    '1|1'
helper_case unit_ustc_apt_security_untouched \
    'rm -rf "$TMP/fr4"; mkdir -p "$TMP/fr4/etc/apt"; printf "deb http://archive.ubuntu.com/ubuntu/ noble main\ndeb http://security.ubuntu.com/ubuntu/ noble-security main\n" > "$TMP/fr4/etc/apt/sources.list"; sudo_run() { "$@"; }; ustc_apt_rewrite "$TMP/fr4" >/dev/null; grep -c "security.ubuntu.com" "$TMP/fr4/etc/apt/sources.list"' \
    '1'
helper_case unit_ustc_apt_deb822 \
    'rm -rf "$TMP/fr3"; mkdir -p "$TMP/fr3/etc/apt/sources.list.d"; printf "URIs: http://archive.ubuntu.com/ubuntu\nSigned-By: /usr/share/keyrings/ubuntu-archive-keyring.gpg\n" > "$TMP/fr3/etc/apt/sources.list.d/ubuntu.sources"; sudo_run() { "$@"; }; ustc_apt_rewrite "$TMP/fr3" >/dev/null; printf "%s|%s" "$(grep -c "URIs: https://mirrors.ustc.edu.cn/ubuntu" "$TMP/fr3/etc/apt/sources.list.d/ubuntu.sources")" "$(grep -c "Signed-By:" "$TMP/fr3/etc/apt/sources.list.d/ubuntu.sources")"' \
    '1|1'
helper_case unit_ustc_apt_idempotent \
    'rm -rf "$TMP/fr5"; mkdir -p "$TMP/fr5/etc/apt"; printf "deb http://archive.ubuntu.com/ubuntu/ noble main\n" > "$TMP/fr5/etc/apt/sources.list"; sudo_run() { "$@"; }; ustc_apt_rewrite "$TMP/fr5" >/dev/null; ustc_apt_rewrite "$TMP/fr5" >/dev/null; ls "$TMP/fr5/etc/apt"/sources.list.bak.* 2>/dev/null | wc -l | tr -d " "' \
    '1'
helper_case unit_ustc_dnf_exact \
    'rm -rf "$TMP/dr"; mkdir -p "$TMP/dr/etc/dnf/repos.override.d"; sudo_run() { "$@"; }; ustc_dnf_override "$TMP/dr" >/dev/null; printf "%s" "$(cat "$TMP/dr/etc/dnf/repos.override.d/99-ustc.repo")"' \
    '[fedora]
baseurl=https://mirrors.ustc.edu.cn/fedora/releases/$releasever/Everything/$basearch/os/
metalink=

[updates]
baseurl=https://mirrors.ustc.edu.cn/fedora/updates/$releasever/Everything/$basearch/
metalink='
helper_case unit_ustc_dnf_literal_vars \
    'rm -rf "$TMP/dr2"; mkdir -p "$TMP/dr2/etc/dnf/repos.override.d"; sudo_run() { "$@"; }; ustc_dnf_override "$TMP/dr2" >/dev/null; f="$TMP/dr2/etc/dnf/repos.override.d/99-ustc.repo"; printf "%s|%s" "$(grep -c -F "\$releasever" "$f")" "$(grep -c -F "\$basearch" "$f")"' \
    '2|2'
helper_case unit_ustc_dnf_idempotent \
    'rm -rf "$TMP/dr3"; mkdir -p "$TMP/dr3/etc/dnf/repos.override.d"; sudo_run() { "$@"; }; ustc_dnf_override "$TMP/dr3" >/dev/null; ustc_dnf_override "$TMP/dr3" >/dev/null; ls "$TMP/dr3/etc/dnf/repos.override.d"/99-ustc.repo.bak.* 2>/dev/null | wc -l | tr -d " "' \
    '0'
helper_case unit_ustc_flag_surfaces \
    'printf "%s|%s|%s" "$(usage | grep -c -- "--use-ustc-mirror")" "$(COMPLETION_SHELL=zsh; print_completion | grep -c "use-ustc-mirror")" "$(COMPLETION_SHELL=bash; print_completion | grep -c "use-ustc-mirror")"' \
    '1|1|1'

assert_summary
