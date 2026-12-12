# bootup 测试套件

纯 bash 测试，零依赖（不需要 bats）。容器测试用 [Kiri](https://runkiri.com) 的 docker 兼容 CLI `kiri`。

## 运行

```bash
bash test/run.sh                 # 单元 + 四镜像容器 + 覆盖率报告
bash test/run.sh --unit-only     # 只跑宿主机单元测试
bash test/run.sh --container-only
bash test/run.sh --no-container
bash test/run.sh --coverage-only # 只重生成 coverage.txt
bash test/run.sh --macos         # 附加运行 macOS 测试（默认不跑）
```

退出码：`0` 全通过，`1` 断言失败，`2` 前置条件/用法错误，`3` 覆盖率生成失败。

## 覆盖的镜像

`ubuntu:24.04`、`ubuntu:26.04`、`fedora:44`、`fedora:45`。镜像缺失时自动 `kiri pull`。
容器内只跑只读/smoke 测试：`bash -n`、`--help` / `--version` / `--completion`、`--doctor`、`--dry-run` 各参数组合、CATALOG 选择过滤、git 特例、bootstrap dry-run。不会执行真实安装、`chsh` 或写 `/etc`。

## 覆盖率

`test/coverage.txt` 由两部分组成：

- **行覆盖**：用 `PS4='+L${LINENO}:'` + `bash -x` 把带行号的 xtrace 写入 trace 文件，再汇总 bootup.sh 执行过的行号；单元测试用按原行号抽取的定义片段，行号可直接与 bootup.sh 合并。CATALOG 字面量视为数据，从分母中排除。
- **用例覆盖**：`test/cases.txt` 是规范用例清单，测试通过 `mark_case` 记录已覆盖 id。macOS 用例默认不跑，因此会显示为 missing。

报告含 `[LINE]`、`[CASE]`、`[PER-CASE]` 三段。没有 CI 阈值门禁。

## 目录

```
lib/assert.sh        断言库
lib/harness.sh       按原行号抽取 bootup.sh 定义片段
lib/coverage.sh      xtrace 采集与 mark_case
lib/container.sh     kiri 镜像探测/拉取/逐镜像运行
coverage/classify.awk  可执行行分母分类器
coverage/report.sh   生成 coverage.txt
unit.sh              宿主机单元测试
integration_linux.sh 容器内集成测试
macos/               macOS 测试代码（本次只写不跑）
cases.txt            规范用例 id
.tmp/                运行时产物（gitignore）
coverage.txt         生成的报告（gitignore）
```

修改 `bootup.sh` 的函数行号后，需要同步更新 `lib/harness.sh` 的 `KEEP` 范围与 `coverage/classify.awk` 的 `DATA_START/DATA_END`。
