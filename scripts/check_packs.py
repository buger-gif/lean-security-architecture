#!/usr/bin/env python3
"""check_packs.py — 兼容包装入口。

正式实现位于 `packs/scripts/check_packs.py`（与 `pack_common.py` 同目录）。
本文件只做转发，便于历史命令 `python3 scripts/check_packs.py ...` 继续可用。
"""

from __future__ import annotations

import runpy
import sys
from pathlib import Path

SCRIPT_DIR = Path(__file__).resolve().parent
TARGET = SCRIPT_DIR.parent / "packs" / "scripts" / "check_packs.py"

if __name__ == "__main__":
    if not TARGET.is_file():
        print(f"ERROR: 找不到检查器实现：{TARGET}", file=sys.stderr)
        raise SystemExit(2)
    sys.path.insert(0, str(TARGET.parent))
    sys.argv[0] = str(TARGET)
    runpy.run_path(str(TARGET), run_name="__main__")