#!/usr/bin/env python3
"""CASE 5 证据可复核件：选项矩阵加权和与敏感性计算。

用途
----
`decision.md` §2 的 O0/O1/O2 加权得分、`decision-matrix.md` 的敏感性结论，
必须能用本脚本从评分表复算出来，避免第 1 轮「文档数字与评分表算术不一致」。

用法
----
    python3 evidence/decision_matrix.py

口径
----
- 评分 1–5，5 = 最优；权重和为 1.00。
- 敏感性按「只改一个权重、其余保持原值」计算；若总和因抬升而 >1.00，
  同时给出按新总和归一化的结果（文档中标注口径）。
- 反超条件用解析式：O2 − O1 = 2·w1 + 2·w2 − w3 − w4 − w5。
"""

# 五个准则与权重（对应 decision-matrix.md 表头）。
CRITERIA = [
    ("S1", "安全增益（召回隔离 + 删除传播 + 写入门）", 0.45),
    ("S2", "证据可复核性（可复算件/独立复现）", 0.25),
    ("S3", "交付风险（5 = 低风险）", 0.15),
    ("S4", "成本（5 = 低成本）", 0.10),
    ("S5", "可逆性（5 = 易回退）", 0.05),
]

# 评分表：每行依次对应 S1..S5。
SCORES = {
    "O0": [1, 1, 5, 5, 5],
    "O1": [3, 2, 3, 3, 4],
    "O2": [5, 4, 2, 2, 3],
}


def weighted(weights, scores):
    return sum(w * s for w, s in zip(weights, scores))


def normalize(weights):
    total = sum(weights)
    return [w / total for w in weights]


def main():
    weights = [c[2] for c in CRITERIA]
    print("== 权重 ==")
    for sid, name, w in CRITERIA:
        print(f"{sid} {name}: {w:.2f}")
    print("sum =", round(sum(weights), 4))

    print("\n== 基础加权和（权重和 1.00）==")
    base = {}
    for opt, sc in SCORES.items():
        base[opt] = weighted(weights, sc)
        print(opt, " ".join(str(x) for x in sc), "->", round(base[opt], 4))

    print("\n== 敏感性 1：S1 抬到 0.55，其余不变（总和 1.10，按原值）==")
    w_s1 = [0.55, 0.25, 0.15, 0.10, 0.05]
    for opt, sc in SCORES.items():
        print(opt, "->", round(weighted(w_s1, sc), 4))

    print("\n== 敏感性 2：S4 抬到 0.30，其余不变（总和 1.20，归一化后计算）==")
    w_s4 = normalize([0.45, 0.25, 0.15, 0.30, 0.05])
    for opt, sc in SCORES.items():
        print(opt, "->", round(weighted(w_s4, sc), 4))

    print("\n== 反超条件 O2 - O1 = 2w1 + 2w2 - w3 - w4 - w5 ==")
    w = [0.15, 0.15, 0.10, 0.55, 0.05]
    diff = 2 * w[0] + 2 * w[1] - w[2] - w[3] - w[4]
    print("反例权重 w=(0.15,0.15,0.10,0.55,0.05) -> O2-O1 =", round(diff, 4),
          "（<0，O1 反超；即成本权重升到 0.55 时目标形态不再最优）")

    print("\n== 结论 ==")
    print("排序：O2 > O1 > O0；O2 领先 O1", round(base["O2"] - base["O1"], 4),
          "，领先 O0", round(base["O2"] - base["O0"], 4))
    assert base["O2"] > base["O1"] > base["O0"]
    return 0


if __name__ == "__main__":
    raise SystemExit(main())