#!/usr/bin/env python3
"""生成并校验 Lean 资产的全量公理审计文件 `assets/lean/Audit.lean`。

用法（在仓库根执行）：

    python3 scripts/gen_axiom_audit.py --write   # 重新生成 assets/lean/Audit.lean
    python3 scripts/gen_axiom_audit.py --check   # 校验：生成结果与现有文件一致且源码未违规
    python3 scripts/gen_axiom_audit.py           # 不落盘，把生成内容打印到 stdout

`--check` 退出码：0 = 通过；1 = 生成不一致或源码出现禁用构造；2 = 环境/路径错误。

为什么需要它：`#print axioms` 只能证明"列出来的定理"干净，手工维护的列表会漏。
本脚本扫描 `assets/lean` 下全部 `theorem`/`lemma` 声明并逐条生成 `#print axioms`，
任何新增/改名/删除都会让 `--check` 失败，避免审计列表悄悄过期。

同时做静态扫描，拒绝会让"证明"绕过 kernel 的构造：`axiom`、`unsafe`、
`implemented_by`、`@extern`、`partial`、`native_decide`，以及未闭合证明的 `sorry`
（扫描时跳过注释与字符串字面量，避免误伤说明文字）。
"""

from __future__ import annotations

import argparse
import difflib
import re
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
LEAN_DIR = REPO_ROOT / "assets" / "lean"
AUDIT_FILE = LEAN_DIR / "Audit.lean"

#: 除 Audit.lean 自身外，参与扫描的源码目录（相对 assets/lean）。
EXCLUDED_PARTS = {".lake"}

#: 会绕过 kernel 或让证明不闭合的构造。值为用于报错的说明。
FORBIDDEN_TOKENS: dict[str, str] = {
    "axiom": "禁止新增公理（公理只允许出现在假设账本里，不作为 Lean 声明）",
    "unsafe": "禁止 unsafe 声明（会绕过 kernel 检查）",
    "implemented_by": "禁止 implemented_by（可替换证明/计算的实现）",
    "@extern": "禁止 @extern（外部实现可绕过 kernel）",
    "partial": "禁止 partial 定义（可能不终止，破坏一致性）",
    "native_decide": "禁止 native_decide（依赖编译器而非 kernel 的判定）",
    "sorry": "禁止 sorry（证明未闭合，审计会出现 sorryAx）",
}

#: 允许定理依赖的公理白名单（与本文件 README、scripts/check.sh 保持一致）。
ALLOWED_AXIOMS = ["propext", "Classical.choice", "Quot.sound"]

AUDIT_HEADER = """\
/-!
# 公理审计（自动生成，请勿手工编辑）

本文件由 `scripts/gen_axiom_audit.py --write` 生成；CI 用同脚本的 `--check`
模式校验它没有过期。覆盖 `assets/lean` 下全部 `theorem`/`lemma` 声明，
逐条 `#print axioms`。

允许的公理：{allowed}
出现白名单以外的公理，表示引入了未声明的假设或未闭合的证明占位符。
-/

""".format(allowed="、".join(f"`{a}`" for a in ALLOWED_AXIOMS))


class ParseError(RuntimeError):
    """源码目录结构不符合预期（例如同名模块、无法解析的声明）。"""


def _blank_comments_and_strings(text: str) -> str:
    """把注释与字符串字面量的内容替换成空格，保留换行，便于安全地做 token 扫描。"""
    out: list[str] = []
    i, n = 0, len(text)
    block_depth = 0
    while i < n:
        ch = text[i]
        if block_depth > 0:
            if text.startswith("/-", i):
                block_depth += 1
                i += 2
                continue
            if text.startswith("-/", i):
                block_depth -= 1
                i += 2
                continue
            out.append("\n" if ch == "\n" else " ")
            i += 1
            continue
        if text.startswith("/-", i):
            block_depth = 1
            i += 2
            continue
        if text.startswith("--", i):
            j = text.find("\n", i)
            if j == -1:
                i = n
            else:
                out.append("\n")
                i = j + 1
            continue
        if ch == '"':
            out.append(" ")
            i += 1
            while i < n:
                cur = text[i]
                if cur == "\\":
                    i += 2
                    continue
                if cur == '"':
                    i += 1
                    break
                if cur == "\n":
                    out.append("\n")
                    i += 1
                    break
                out.append(" ")
                i += 1
            out.append(" ")
            continue
        if ch == "'":
            # 字符字面量（'a'、'\\n'）与标识符中的撇号（h'、foo'）区分开。
            if i + 1 < n and text[i + 1] == "\\":
                j = i + 2
                while j < n and text[j] != "'":
                    j += 1
                out.append(" ")
                i = min(j + 1, n)
                continue
            if i + 2 < n and text[i + 2] == "'":
                out.append(" ")
                i += 3
                continue
            out.append(ch)
            i += 1
            continue
        out.append(ch)
        i += 1
    return "".join(out)


_NAMESPACE_RE = re.compile(r"^namespace\s+([A-Za-z_][\w.']*)\s*$")
_SECTION_RE = re.compile(r"^section(?:\s+[A-Za-z_][\w.']*)?\s*$")
_END_RE = re.compile(r"^end(?:\s+[A-Za-z_][\w.']*)?\s*$")
_ATTR_PREFIX_RE = re.compile(r"^(?:@\[[^\]]*\]\s*)+")
_DECL_PREFIX_RE = re.compile(
    r"^(?:private\s+|protected\s+|noncomputable\s+|unsafe\s+)*"
    r"(theorem|lemma)\s+([^\s:(\[{]+)"
)


def _module_name(lean_dir: Path, path: Path) -> str:
    rel = path.relative_to(lean_dir)
    return ".".join(rel.with_suffix("").parts)


def _iter_lean_files(lean_dir: Path) -> list[Path]:
    files = [
        p
        for p in lean_dir.rglob("*.lean")
        if not (set(p.relative_to(lean_dir).parts) & EXCLUDED_PARTS)
        and p.resolve() != AUDIT_FILE.resolve()
    ]
    return sorted(files, key=lambda p: str(p.relative_to(lean_dir)))


def scan_forbidden(lean_dir: Path) -> list[str]:
    """返回源码中的禁用构造列表，格式 `相对路径:行号: 说明`。"""
    findings: list[str] = []
    for path in _iter_lean_files(lean_dir):
        try:
            text = path.read_text(encoding="utf-8")
        except UnicodeDecodeError as exc:  # pragma: no cover - 防御性
            findings.append(f"{path.relative_to(REPO_ROOT)}: 无法按 UTF-8 读取（{exc}）")
            continue
        cleaned = _blank_comments_and_strings(text)
        for token, reason in FORBIDDEN_TOKENS.items():
            if token.startswith("@"):
                pattern = re.compile(rf"(?<![\w']){re.escape(token)}(?![\w'])")
            else:
                pattern = re.compile(rf"(?<![\w']){re.escape(token)}(?![\w'])")
            for match in pattern.finditer(cleaned):
                line = cleaned.count("\n", 0, match.start()) + 1
                findings.append(
                    f"{path.relative_to(REPO_ROOT)}:{line}: 出现禁用构造 `{token}`（{reason}）"
                )
    return findings


def parse_declarations(lean_dir: Path) -> tuple[list[str], list[str]]:
    """返回 (模块名列表, 全限定定理名列表)，顺序确定，便于 --check 比对。"""
    modules: list[str] = []
    decls: list[str] = []
    seen_decls: dict[str, Path] = {}
    for path in _iter_lean_files(lean_dir):
        module = _module_name(lean_dir, path)
        modules.append(module)
        code = _blank_comments_and_strings(path.read_text(encoding="utf-8"))
        # 用 (kind, name) 栈同时跟踪 namespace 与 section，end 统一弹栈。
        stack: list[tuple[str, str]] = []
        for line_no, raw_line in enumerate(code.splitlines(), 1):
            line = _ATTR_PREFIX_RE.sub("", raw_line.strip())
            if not line:
                continue
            m = _NAMESPACE_RE.match(line)
            if m:
                stack.append(("namespace", m.group(1)))
                continue
            if _SECTION_RE.match(line):
                stack.append(("section", ""))
                continue
            if _END_RE.match(line):
                if stack:
                    stack.pop()
                continue
            m = _DECL_PREFIX_RE.match(line)
            if not m:
                continue
            prefix = [name for kind, name in stack if kind == "namespace"]
            full = ".".join(prefix + [m.group(2)])
            if full in seen_decls:
                raise ParseError(
                    f"定理名重复：{full}（{seen_decls[full].relative_to(REPO_ROOT)} 与 "
                    f"{path.relative_to(REPO_ROOT)}）"
                )
            seen_decls[full] = path
            decls.append(full)
    return modules, decls


def render_audit(modules: list[str], decls: list[str]) -> str:
    # Lean 要求 `import` 出现在文件最前面（注释之前也不行），因此先 import 再放说明。
    lines: list[str] = [f"import {module}\n" for module in modules]
    lines.append("\n" + AUDIT_HEADER)
    lines.append("-- 逐条 `#print axioms`（顺序由 gen_axiom_audit.py 固定，勿手工调整）\n")
    for decl in decls:
        lines.append(f"#print axioms {decl}\n")
    return "".join(lines)


def generate(lean_dir: Path) -> tuple[str, int, int]:
    findings = scan_forbidden(lean_dir)
    if findings:
        raise ParseError("源码中出现了禁用构造：\n  - " + "\n  - ".join(findings))
    modules, decls = parse_declarations(lean_dir)
    if not decls:
        raise ParseError(f"{lean_dir.relative_to(REPO_ROOT)} 下没有找到任何 theorem/lemma 声明")
    return render_audit(modules, decls), len(modules), len(decls)


def cmd_check(lean_dir: Path) -> int:
    try:
        expected, module_count, decl_count = generate(lean_dir)
    except ParseError as exc:
        print(f"[FAIL] {exc}", file=sys.stderr)
        return 1
    if not AUDIT_FILE.is_file():
        print(
            f"[FAIL] 缺少 {AUDIT_FILE.relative_to(REPO_ROOT)}；"
            "请运行 python3 scripts/gen_axiom_audit.py --write",
            file=sys.stderr,
        )
        return 1
    actual = AUDIT_FILE.read_text(encoding="utf-8")
    if actual != expected:
        diff = list(
            difflib.unified_diff(
                actual.splitlines(),
                expected.splitlines(),
                fromfile="assets/lean/Audit.lean（当前）",
                tofile="assets/lean/Audit.lean（应生成）",
                lineterm="",
            )
        )
        print(
            "[FAIL] assets/lean/Audit.lean 与生成结果不一致（审计列表已过期）；"
            "请运行 python3 scripts/gen_axiom_audit.py --write 后重新提交",
            file=sys.stderr,
        )
        for line in diff[:40]:
            print(line, file=sys.stderr)
        if len(diff) > 40:
            print(f"...（省略 {len(diff) - 40} 行）", file=sys.stderr)
        return 1
    print(
        f"axiom audit: OK — {decl_count} 条 theorem/lemma，{module_count} 个模块，"
        f"Audit.lean 与源码一致"
    )
    return 0


def cmd_write(lean_dir: Path) -> int:
    try:
        expected, module_count, decl_count = generate(lean_dir)
    except ParseError as exc:
        print(f"[FAIL] {exc}", file=sys.stderr)
        return 1
    if AUDIT_FILE.exists() and AUDIT_FILE.read_text(encoding="utf-8") == expected:
        print(f"axiom audit: 不变 — {decl_count} 条 theorem/lemma，{module_count} 个模块")
        return 0
    AUDIT_FILE.write_text(expected, encoding="utf-8")
    print(
        f"axiom audit: 已写入 {AUDIT_FILE.relative_to(REPO_ROOT)} — "
        f"{decl_count} 条 theorem/lemma，{module_count} 个模块"
    )
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="生成/校验 assets/lean/Audit.lean，并静态扫描源码中的禁用构造。"
    )
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--write", action="store_true", help="重新生成 assets/lean/Audit.lean")
    mode.add_argument(
        "--check",
        action="store_true",
        help="校验生成结果与现有 Audit.lean 一致且源码无禁用构造（CI 用，0=通过，1=失败）",
    )
    args = parser.parse_args(argv)

    if not LEAN_DIR.is_dir():
        print(f"[FAIL] 找不到目录 {LEAN_DIR.relative_to(REPO_ROOT)}", file=sys.stderr)
        return 2
    try:
        if args.write:
            return cmd_write(LEAN_DIR)
        if args.check:
            return cmd_check(LEAN_DIR)
        expected, module_count, decl_count = generate(LEAN_DIR)
        sys.stdout.write(expected)
        print(
            f"-- {decl_count} 条 theorem/lemma，{module_count} 个模块（未落盘；用 --write 写回）",
            file=sys.stderr,
        )
        return 0
    except ParseError as exc:
        print(f"[FAIL] {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())