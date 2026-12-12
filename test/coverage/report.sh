#!/bin/bash
# 合并 xtrace 与用例矩阵，生成 test/coverage.txt
set +e
ROOT="${ROOT:-$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)}"
BOOTUP="${BOOTUP:-$ROOT/bootup.sh}"
COV_DIR="${COV_DIR:-$ROOT/test/.tmp/cov}"
OUT="${OUT:-$ROOT/test/coverage.txt}"

exec_lines="$COV_DIR/executable_lines.txt"
hit_lines="$COV_DIR/hit_lines.txt"
covered="$COV_DIR/covered_lines.txt"
missing="$COV_DIR/missing_lines.txt"
cases_seen="$COV_DIR/cases.uniq.txt"
cases_missing="$COV_DIR/cases.missing.txt"

awk -v DATA_START=37 -v DATA_END=82 -f "$ROOT/test/coverage/classify.awk" "$BOOTUP" | sort -n -u > "$exec_lines"

: > "$COV_DIR/all_hits.raw"
for tf in "$COV_DIR"/traces/*.trace; do
    [ -f "$tf" ] || continue
    sed 's/^+*//' "$tf" | sed -n 's/^L\([0-9][0-9]*\):.*/\1/p' >> "$COV_DIR/all_hits.raw"
done
sort -n -u "$COV_DIR/all_hits.raw" > "$hit_lines"

sort -n "$exec_lines" > "$COV_DIR/exec.sorted"
sort -n "$hit_lines" > "$COV_DIR/hits.sorted"
comm -12 "$COV_DIR/exec.sorted" "$COV_DIR/hits.sorted" > "$covered"
comm -23 "$COV_DIR/exec.sorted" "$COV_DIR/hits.sorted" > "$missing"

sort -u "$COV_DIR/cases.seen" 2>/dev/null > "$cases_seen"
sort -u "$ROOT/test/cases.txt" > "$COV_DIR/cases.expected"
comm -23 "$COV_DIR/cases.expected" "$cases_seen" > "$cases_missing"

compress() {
    awk 'NR==1 { s=$1; p=$1; next }
         $1==p+1 { p=$1; next }
         { print (s==p ? s : s "-" p); s=$1; p=$1 }
         END { if (NR>0) print (s==p ? s : s "-" p) }' "$1" | paste -sd, -
}

exec_n=$(wc -l < "$exec_lines" | tr -d ' ')
cov_n=$(wc -l < "$covered" | tr -d ' ')
exp_cases=$(wc -l < "$COV_DIR/cases.expected" | tr -d ' ')
seen_cases=$(wc -l < "$cases_seen" | tr -d ' ')
miss_cases=$(wc -l < "$cases_missing" | tr -d ' ')

pct() {
    awk -v a="$1" -v b="$2" 'BEGIN { if (b==0) print "0.0"; else printf "%.1f", a*100/b }'
}

{
    printf '# bootup.sh coverage report\n'
    printf '# generated: %s\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ')"
    printf '# script: %s\n' "$BOOTUP"
    printf '# method: PS4=+L${LINENO}: xtrace-on-stderr + case matrix\n'
    printf '# note: CATALOG literal (37-82) excluded as data; no CI threshold gate\n'
    printf '[LINE]\n'
    printf 'executable_lines=%s\n' "$exec_n"
    printf 'covered_lines=%s\n' "$cov_n"
    printf 'line_coverage=%s%%\n' "$(pct "$cov_n" "$exec_n")"
    printf 'uncovered_lines=%s\n' "$(compress "$missing")"
    printf '[CASE]\n'
    printf 'expected_cases=%s\n' "$exp_cases"
    printf 'covered_cases=%s\n' "$seen_cases"
    printf 'case_coverage=%s%%\n' "$(pct "$seen_cases" "$exp_cases")"
    printf 'missing_cases=%s\n' "$(paste -sd, - "$cases_missing")"
    printf '[PER-CASE]\n'
    printf 'case_id|rc|trace_lines|hit_lines\n'
    while IFS='|' read -r cid crc tf; do
        tf=${tf/#\/src/$ROOT}
        [ -f "$tf" ] || continue
        tl=$(wc -l < "$tf" | tr -d ' ')
        sed 's/^+*//' "$tf" | sed -n 's/^L\([0-9][0-9]*\):.*/\1/p' | sort -n -u > "$COV_DIR/one.trace"
        hl=$(comm -12 "$COV_DIR/exec.sorted" "$COV_DIR/one.trace" | wc -l | tr -d ' ')
        printf '%s|%s|%s|%s\n' "$cid" "$crc" "$tl" "$hl"
    done < "$COV_DIR/cases.trace"
} > "$OUT"

printf 'coverage written: %s\n' "$OUT"
printf 'line: %s/%s (%s%%), case: %s/%s (%s%%)\n' \
    "$cov_n" "$exec_n" "$(pct "$cov_n" "$exec_n")" \
    "$seen_cases" "$exp_cases" "$(pct "$seen_cases" "$exp_cases")"
