#!/usr/bin/env python3
"""复核 proof-certificate.md §11 证据表的 SHA-256（B1 防回归件）。

用法（仓库根）：python3 examples/agent-memory-boundary/evidence/verify_hashes.py
退出码：0=全部一致；1=有不一致或行格式无法解析。

约束与说明：
- §11 位置列写仓库相对路径（`evidence/...` / `lean/...`），hash 覆盖**全文件**；
- 本脚本自身（verify_hashes.py）为自指项：§11 中标注「自指」的行跳过
  内容校验，其 hash 由 review.md 记录并在冻结时人工核对；
- 仅校验 64 位小写十六进制 hash 行，忽略普通说明行。
"""
from __future__ import annotations

import hashlib
import re
import sys
from pathlib import Path

CASE = Path(__file__).resolve().parent.parent
CERT = CASE / "proof-certificate.md"
REPO = CASE.parent.parent
HEX64 = re.compile(r"\b([0-9a-f]{64})\b")
PATH_PAT = re.compile(r"`([^`]+?)`")


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 16), b""):
            h.update(chunk)
    return h.hexdigest()


def main() -> int:
    if not CERT.exists():
        print(f"ERROR: {CERT} 不存在", file=sys.stderr)
        return 1
    rows = 0
    bad = 0
    for lineno, line in enumerate(CERT.read_text(encoding="utf-8").splitlines(), 1):
        if not line.lstrip().startswith("|"):
            continue
        hashes = HEX64.findall(line)
        if not hashes:
            continue
        paths = [p for p in PATH_PAT.findall(line) if "/" in p or p.endswith(".py") or p.endswith(".lean")]
        if not paths:
            continue
        rows += 1
        rel = paths[-1].split(":")[0]
        expected = hashes[-1]
        if "自指" in line:
            print(f"SKIP  {rel}（自指项，hash 见 review.md）")
            continue
        target = CASE / rel if (CASE / rel).exists() else REPO / rel
        if not target.exists():
            print(f"MISS  {rel}: 文件不存在（{target}）")
            bad += 1
            continue
        actual = sha256_file(target)
        if actual == expected:
            print(f"OK    {rel}")
        else:
            print(f"FAIL  {rel}\n      expect {expected}\n      actual {actual}")
            bad += 1
    if rows == 0:
        print("ERROR: 未在 §11 找到任何 hash 行", file=sys.stderr)
        return 1
    print(f"checked {rows} row(s), {bad} mismatch(es)")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
