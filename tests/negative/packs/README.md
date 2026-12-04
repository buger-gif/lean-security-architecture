# 定理包工具链负例夹具

每个子目录是一个自包含的小型 Lake 包（`PackNegL1`），依赖 `packs/core`（相对路径
`../../../../packs/core`）。`expected.json` 声明该夹具被 `check_packs.py` 检查时
必须命中的失败档位与消息关键词。

| 夹具 | 期望失败 | 对应检查 |
| --- | --- | --- |
| `n1-missing-premise` | P1 | 条目缺 premises |
| `n2-missing-satisfiable` | P2 | 安全层 modelChecked 条目缺 satisfiableBy |
| `n3a-nonexistent-theorem` | P1 | entry.theoremName 不存在 |
| `n3b-type-drift` | P0.5 | lock 记录的定理类型与源码漂移 |
| `n4-missing-discriminates` | P2 | 安全层 modelChecked 条目缺 discriminates |
| `n5-sorry` | P0 | 源码静态扫描命中 `sorry` |

运行：`python3 packs/scripts/run_negative.py`。夹具会被复制到临时目录并把
`require path` 改写成绝对路径后再检查，仓库内不会产生 `.lake` 构建产物。
