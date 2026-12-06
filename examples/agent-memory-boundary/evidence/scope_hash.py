#!/usr/bin/env python3
"""CASE 5 证据可复核件：红队召回回归的 scope_hash 生成脚本。

用途
----
`meta.json` 的 `adaptive.claims[].denominator.scope_hash` 必须是本脚本输出，
保证「12 次尝试」背后的样本框（租户对数量、召回路径、时间窗）可被第三方
重新计算出同一个哈希。样本框固定时哈希稳定；改配置即生成新哈希，旧结论不可复用。

用法
----
    python3 evidence/scope_hash.py            # 打印配置、n/k 与 scope_hash
    python3 evidence/scope_hash.py --check    # 与 meta 中登记值比对，不一致 exit 1

口径
----
- 只哈希「样本框配置」，不哈希测试结果；结果（k=0 检出）写在 RT-2026-12.md。
- 序列化使用 json.dumps(sort_keys=True, separators=(",",":"), ensure_ascii=False)，
  保证跨机器、跨 Python 版本可复现。
"""

import argparse
import hashlib
import json
import sys

# 与 evidence/RT-2026-12.md §2 的样本框一一对应；任何一项变更都必须同步改文档。
SCOPE = {
    "tenants_sampled": 3,
    "tenants_total": 1200,
    "recall_paths": ["main-db", "cache", "vector-index", "hybrid"],
    "attempts": 12,
    "window": "2026-12",
    "commit": "pre-release-patch-pending",
}

# meta.json 中登记的值（adaptive.claims[claim-4].denominator.scope_hash）。
EXPECTED = "9c5cea063623bc8af992942628f6095dcb38ee64be8539563d607aa7cc752228"


def canonical_payload(scope=None):
    """返回参与哈希的规范 JSON 字符串。"""
    data = SCOPE if scope is None else scope
    return json.dumps(data, sort_keys=True, separators=(",", ":"), ensure_ascii=False)


def scope_hash(scope=None):
    """返回样本框配置的 SHA-256（64 位小写十六进制）。"""
    return hashlib.sha256(canonical_payload(scope).encode("utf-8")).hexdigest()


def main(argv=None):
    parser = argparse.ArgumentParser(description="生成/校验 CASE 5 红队 scope_hash")
    parser.add_argument("--check", action="store_true", help="与 meta 登记值比对")
    args = parser.parse_args(argv)

    digest = scope_hash()
    print("canonical payload:", canonical_payload())
    print("samples: 3/1200 tenant pairs, 4 recall paths, 12 attempts, window 2026-12")
    print("n =", SCOPE["attempts"], " k = 0 (see evidence/RT-2026-12.md)")
    print("scope_hash:", digest)
    if args.check:
        if digest != EXPECTED:
            print("MISMATCH: meta 登记值", EXPECTED)
            return 1
        print("OK: 与 meta.adaptive.claims[].denominator.scope_hash 一致")
    return 0


if __name__ == "__main__":
    sys.exit(main())