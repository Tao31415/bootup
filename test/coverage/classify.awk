# 估算 bootup.sh 的“可执行行”分母：排除空行、注释、heredoc 内容、纯语法行与数据段。
# 用法：awk -v DATA_START=37 -v DATA_END=82 -f classify.awk bootup.sh > executable_lines.txt
BEGIN { in_heredoc = 0 }

{
    if (in_heredoc) {
        if ($0 == delim) in_heredoc = 0
        next
    }

    if (match($0, /<<-?[A-Za-z_][A-Za-z0-9_]*/)) {
        d = substr($0, RSTART, RLENGTH)
        sub(/^<</, "", d)
        sub(/^-/, "", d)
        delim = d
        in_heredoc = 1
    }

    line = $0
    sub(/^[ \t]+/, "", line)
    sub(/[ \t]+$/, "", line)

    if (line == "" || substr(line, 1, 1) == "#") next
    if (NR >= DATA_START && NR <= DATA_END) next
    if (line == "}" || line == "fi" || line == "done" || line == "esac" ||
        line == "then" || line == "do" || line == "else" || line == ";;" ||
        line == "*)" || line == "(" || line == ");" || line == ";;&") next

    print NR
}
