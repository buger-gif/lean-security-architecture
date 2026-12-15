#!/usr/bin/env python3
"""生成并校验 Lean 资产的全量公理审计文件，并把定理陈述锁进 `statements.lock`。

用法（在仓库根执行）：

    python3 scripts/gen_axiom_audit.py --write        # 重新生成 assets/lean/Audit.lean
    python3 scripts/gen_axiom_audit.py --check        # 静态扫描 + Audit.lean 比对 + 构建并解析审计输出 + 陈述锁
    python3 scripts/gen_axiom_audit.py --check --static-only
                                                      # 只做静态扫描 / Audit.lean / 锁结构校验（无需 Lean）
    python3 scripts/gen_axiom_audit.py --write-lock   # 构建并重新锁定 assets/lean/statements.lock
    python3 scripts/gen_axiom_audit.py --check --dir examples/tenant-isolation/lean
                                                      # 审计任意 Lean 子项目（无 statements.lock 要求）
    python3 scripts/gen_axiom_audit.py                # 不落盘，把生成内容打印到 stdout

为什么需要它：`#print axioms` 只能证明"列出来的定理"干净，手工维护的列表会漏；
只比对定理名字又会让"把陈述换成 True := trivial"这样的降级悄悄通过。本脚本：

1. 静态扫描 `--dir` 下全部 `.lean` 源文件（跳过注释与字符串），禁止
   `sorry` / `admit` / `implemented_by` / `@[extern` / `@[implemented_by` /
   `unsafe` / `partial` / `native_decide` / `#eval` / `IO.` / `IO ` / `System.` /
   `constant` / `axiom`；任何命中都会失败并打印 `文件:行号`。
2. 生成 `Audit.lean`：import 全部模块，对每条 theorem/lemma 先 `#check`（锁定陈述），
   再 `#print axioms`（锁定公理依赖）。
3. 构建 `lake env lean Audit.lean` 并**解析输出**：每条定理必须恰好有一行
   `'name' does not depend on any axioms` 或 `'name' depends on axioms: [a, b]`；
   依赖集合必须是 `assets/lean/allowed-axioms.txt` 的子集（默认
   `propext`、`Classical.choice`、`Quot.sound`）；`sorryAx`、`Lean.ofReduceBool`
   或任何未列入白名单的公理都会失败；缺行 / 多行 / 构建错误同样失败。
4. 比对 `assets/lean/statements.lock`（JSON，按模块记录 name -> 规范化后的
   `#check` 输出）：缺失、新增、陈述改变都会失败。确认是有意修改后，审核并运行
   `python3 scripts/gen_axiom_audit.py --write-lock` 并提交 lock 文件。

非默认 `--dir`（例如 `examples/*/lean`、`cases/*/lean`）不要求 statements.lock，
只做静态扫描 + 构建 + `#print axioms` 白名单校验；`--write` / `--write-lock`
只允许对 `assets/lean` 使用。

`--check` 退出码：0 = 通过；1 = 审计失败；2 = 环境/路径错误。
"""

from __future__ import annotations

import argparse
import difflib
import json
import os
import re
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_LEAN_DIR = (REPO_ROOT / "assets" / "lean").resolve()
AUDIT_FILE_NAME = "Audit.lean"
ALLOWED_AXIOMS_FILE = DEFAULT_LEAN_DIR / "allowed-axioms.txt"
STATEMENTS_LOCK = DEFAULT_LEAN_DIR / "statements.lock"
LOCK_SCHEMA_VERSION = 1

try:
    from lean_env import LeanEnvError, resolve_lean_env
except ImportError:  # pragma: no cover - only when the checkout is incomplete
    LeanEnvError = RuntimeError  # type: ignore[assignment,misc]

    def resolve_lean_env(*_args, **_kwargs):  # type: ignore[misc]
        raise LeanEnvError("scripts/lean_env.py is missing from this checkout")

#: 除 Audit.lean / 临时审计文件外，参与扫描的目录（任意层级）。
EXCLUDED_DIR_NAMES = {".lake", ".git", "__pycache__", "node_modules", ".venv"}

#: 会绕过 kernel 或让证明不闭合的构造。值为用于报错的说明。
#: token 以词边界匹配（区分大小写），扫描前会先清空注释与字符串字面量。
FORBIDDEN_TOKENS: list[tuple[str, str]] = [
    ("sorry", "禁止 sorry（证明未闭合，审计会出现 sorryAx）"),
    ("admit", "禁止 admit（等同于 sorry，会留下 sorryAx）"),
    ("implemented_by", "禁止 implemented_by（可替换证明/计算的实现）"),
    ("@[extern", "禁止 @[extern（外部实现可绕过 kernel）"),
    ("@[implemented_by", "禁止 @[implemented_by（证明可被替换）"),
    ("unsafe", "禁止 unsafe 声明（会绕过 kernel 检查）"),
    ("partial", "禁止 partial 定义（可能不终止，破坏一致性）"),
    ("native_decide", "禁止 native_decide（依赖编译器而非 kernel 的判定）"),
    ("#eval", "禁止 #eval（可执行任意 IO，构建期篡改仓库文件）"),
    ("IO.", "禁止 IO.（证明/构建期不得执行任何 IO）"),
    ("IO ", "禁止 IO（证明/构建期不得执行任何 IO）"),
    ("System.", "禁止 System.（不得读取环境/文件系统/进程状态）"),
    ("constant", "禁止 constant 声明（等价于公理）"),
    ("axiom", "禁止 axiom 声明（本项目源码不应声明任何公理）"),
]

#: 白名单文件的默认内容（文件缺失时回退到这里，便于在子项目里独立审计）。
DEFAULT_ALLOWED_AXIOMS = ["propext", "Classical.choice", "Quot.sound"]

AUDIT_HEADER = """\
/-!
# 公理审计（自动生成，请勿手工编辑）

本文件由 `scripts/gen_axiom_audit.py --write` 生成；CI 用同脚本的 `--check`
模式校验它没有过期。覆盖目标目录下全部 `theorem`/`lemma` 声明：
先逐条 `#check`（把定理陈述锁进 `statements.lock`），再逐条 `#print axioms`。

允许的公理：{allowed}
出现白名单以外的公理（例如 `sorryAx`、`Lean.ofReduceBool`），表示引入了未声明的
假设、未闭合的证明占位符或绕过 kernel 的判定。
-/

""".format(allowed="、".join(f"`{a}`" for a in DEFAULT_ALLOWED_AXIOMS))

#: 解析 `lake env lean Audit.lean` 的 `#print axioms` 输出行。
_AXIOM_LINE_RE = re.compile(
    r"^'(?P<name>.+)' (?:(?P<none>does not depend on any axioms)|"
    r"depends on axioms: \[(?P<axioms>.*)\])\s*$"
)
#: Lean 诊断行（构建错误/警告），不参与 #check 记录分组。
_DIAGNOSTIC_RE = re.compile(r"^\S+:\d+:\d+: (?:error|warning|info): ")
_LEAN_ERROR_RE = re.compile(r"^\S+:\d+:\d+: error: ")


class AuditError(RuntimeError):
    """审计失败（源码违规、生成不一致、构建输出不合规、陈述锁过期）。"""


class EnvironmentError(RuntimeError):
    """环境问题（目录不存在、lake 缺失、子进程超时）。"""


# --------------------------------------------------------------------------- #
# 源码静态扫描
# --------------------------------------------------------------------------- #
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


def _token_pattern(token: str) -> re.Pattern[str]:
    """token 的匹配正则：区分大小写、词边界（标识符字符包括 ' 以支持 h'）。"""
    if token in {"IO.", "System."}:
        # `IO.FS` / `System.FilePath`：点号后面必须能继续接标识符。
        return re.compile(rf"(?<![\w']){re.escape(token)}")
    if token == "IO ":
        return re.compile(r"(?<![\w'])IO[ \t]")
    if token == "#eval":
        return re.compile(r"(?<![\w'])#eval(?![\w'])")
    if token.startswith("@["):
        # `@[extern` 后面可能是 `]`、空白或参数，只约束左侧边界。
        return re.compile(rf"(?<![\w']){re.escape(token)}")
    return re.compile(rf"(?<![\w']){re.escape(token)}(?![\w'])")


_COMPILED_FORBIDDEN = [(token, reason, _token_pattern(token)) for token, reason in FORBIDDEN_TOKENS]


def _iter_lean_files(lean_dir: Path, skip: set[Path] | None = None) -> list[Path]:
    skip_resolved = {p.resolve() for p in (skip or set())}
    files: list[Path] = []
    for path in lean_dir.rglob("*.lean"):
        relative_parts = path.relative_to(lean_dir).parts
        if set(relative_parts) & EXCLUDED_DIR_NAMES:
            continue
        if path.resolve() in skip_resolved:
            continue
        # 审计文件本身（生成物，含 import/#print axioms）与上次 --check 残留的
        # 临时审计文件都不参与扫描/解析；对 --dir 指向的任意副本同样成立。
        if path.name.startswith("_AxiomAuditCheck"):
            continue
        if path.name == AUDIT_FILE_NAME:
            continue
        files.append(path)
    return sorted(files, key=lambda p: p.relative_to(lean_dir).as_posix())


def _display(path: Path) -> str:
    try:
        return path.resolve().relative_to(REPO_ROOT).as_posix()
    except ValueError:
        return str(path)


def scan_forbidden(lean_dir: Path, skip: set[Path] | None = None) -> list[str]:
    """返回源码中的禁用构造列表，格式 `相对路径:行号: 说明`。"""
    findings: list[str] = []
    for path in _iter_lean_files(lean_dir, skip=skip):
        try:
            text = path.read_text(encoding="utf-8")
        except UnicodeDecodeError as exc:  # pragma: no cover - 防御性
            findings.append(f"{_display(path)}: 无法按 UTF-8 读取（{exc}）")
            continue
        cleaned = _blank_comments_and_strings(text)
        for token, reason, pattern in _COMPILED_FORBIDDEN:
            for match in pattern.finditer(cleaned):
                line = cleaned.count("\n", 0, match.start()) + 1
                findings.append(
                    f"{_display(path)}:{line}: 出现禁用构造 `{token}`（{reason}）"
                )
    return findings


# --------------------------------------------------------------------------- #
# 声明解析（支持跨行声明、namespace/section 栈）
# --------------------------------------------------------------------------- #
_NAMESPACE_LINE_RE = re.compile(r"^namespace(?:\s+([A-Za-z_][\w.']*))?\s*$")
_SECTION_LINE_RE = re.compile(r"^section(?:\s+[A-Za-z_][\w.']*)?\s*$")
_END_LINE_RE = re.compile(r"^end(?:\s+[A-Za-z_][\w.']*)?\s*$")
#: 行首（可跨行属性/修饰符）开始的 theorem/lemma；名字可以出现在下一行。
_DECL_RE = re.compile(
    r"(?m)^[ \t]*(?:@\[[^\n]*\][ \t]*\n[ \t]*)*"
    r"(?:private[ \t]+|protected[ \t]+|noncomputable[ \t]+|unsafe[ \t]+)*"
    r"(?:theorem|lemma)[ \t\r\n]+(?P<name>[A-Za-z_][\w.'?!]*)"
)


def _module_name(lean_dir: Path, path: Path) -> str:
    return ".".join(path.relative_to(lean_dir).with_suffix("").parts)


def parse_declarations(lean_dir: Path, skip: set[Path] | None = None) -> tuple[list[str], list[tuple[str, str]]]:
    """返回 (模块名列表, [(模块名, 全限定定理名)])，顺序确定，便于 --check 比对。"""
    modules: list[str] = []
    decls: list[tuple[str, str]] = []
    seen_decls: dict[str, Path] = {}
    for path in _iter_lean_files(lean_dir, skip=skip):
        module = _module_name(lean_dir, path)
        modules.append(module)
        text = path.read_text(encoding="utf-8")
        code = _blank_comments_and_strings(text)

        # 结构行（namespace/section/end）逐行跟踪；声明用全文正则匹配以支持跨行。
        structure: list[tuple[int, str, str]] = []
        for line_no, raw_line in enumerate(code.splitlines(), 1):
            line = raw_line.strip()
            if not line:
                continue
            match = _NAMESPACE_LINE_RE.match(line)
            if match:
                structure.append((line_no, "namespace", match.group(1) or ""))
                continue
            if _SECTION_LINE_RE.match(line):
                structure.append((line_no, "section", ""))
                continue
            if _END_LINE_RE.match(line):
                structure.append((line_no, "end", ""))
                continue

        for match in _DECL_RE.finditer(code):
            decl_line = code.count("\n", 0, match.start()) + 1
            stack: list[tuple[str, str]] = []
            for line_no, kind, name in structure:
                if line_no >= decl_line:
                    break
                if kind == "end":
                    if stack:
                        stack.pop()
                else:
                    stack.append((kind, name))
            prefix = [name for kind, name in stack if kind == "namespace"]
            full = ".".join(prefix + [match.group("name")])
            if full in seen_decls:
                raise AuditError(
                    f"定理名重复：{full}（{_display(seen_decls[full])} 与 {_display(path)}）"
                )
            seen_decls[full] = path
            decls.append((module, full))
    return modules, decls


# --------------------------------------------------------------------------- #
# 生成审计文件
# --------------------------------------------------------------------------- #
def render_audit(modules: list[str], decls: list[tuple[str, str]]) -> str:
    # Lean 要求 `import` 出现在文件最前面（注释之前也不行），因此先 import 再放说明。
    lines: list[str] = [f"import {module}\n" for module in modules]
    lines.append("\n" + AUDIT_HEADER)
    lines.append("-- 1) 锁定定理陈述：每条定理的 `#check` 输出写入 statements.lock\n")
    for _, decl in decls:
        lines.append(f"#check {decl}\n")
    lines.append("\n-- 2) 锁定公理依赖：白名单外的公理即失败\n")
    for _, decl in decls:
        lines.append(f"#print axioms {decl}\n")
    return "".join(lines)


def is_default_dir(lean_dir: Path) -> bool:
    return lean_dir.resolve() == DEFAULT_LEAN_DIR


def load_allowed_axioms() -> list[str]:
    """读取白名单文件；缺省回退到内置三条。"""
    if not ALLOWED_AXIOMS_FILE.is_file():
        return list(DEFAULT_ALLOWED_AXIOMS)
    allowed: list[str] = []
    for line_no, line in enumerate(
        ALLOWED_AXIOMS_FILE.read_text(encoding="utf-8").splitlines(), 1
    ):
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            continue
        if not re.fullmatch(r"[A-Za-z_][\w.']*", stripped):
            raise AuditError(
                f"{_display(ALLOWED_AXIOMS_FILE)}:{line_no}: 非法公理名 {stripped!r}"
            )
        allowed.append(stripped)
    if not allowed:
        raise AuditError(f"{_display(ALLOWED_AXIOMS_FILE)}: 白名单为空")
    return allowed


# --------------------------------------------------------------------------- #
# 构建与输出解析
# --------------------------------------------------------------------------- #
def _timeout_env(name: str, default: int) -> int:
    try:
        value = int(os.environ.get(name, ""))
    except ValueError:
        return default
    return value if value > 0 else default


def _lean_env(lean_dir: Path):
    try:
        return resolve_lean_env(lean_dir)
    except LeanEnvError as exc:
        raise EnvironmentError(str(exc)) from exc


def _run(command: list[str], cwd: Path, timeout: int = 300,
         env: dict[str, str] | None = None) -> subprocess.CompletedProcess[str]:
    try:
        return subprocess.run(
            command,
            cwd=str(cwd),
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=timeout,
            env=env,
        )
    except FileNotFoundError as exc:
        raise EnvironmentError(f"找不到命令 {command[0]!r}（请安装 Lean 4 / elan）") from exc
    except subprocess.TimeoutExpired as exc:
        raise EnvironmentError(
            f"命令超时（>{timeout}s）：{' '.join(command)}（目录 {_display(cwd)}）"
        ) from exc


def _build_project(lean_dir: Path) -> None:
    env = _lean_env(lean_dir)
    result = _run([env.lake, "build"], cwd=lean_dir,
                  timeout=_timeout_env("LEAN_BUILD_TIMEOUT", 900),
                  env=env.subprocess_env())
    if result.returncode != 0:
        raise AuditError(
            f"lake build 失败（{_display(lean_dir)}）：\n{_tail(result.stdout)}"
        )


def _tail(text: str, limit: int = 40) -> str:
    lines = text.splitlines()
    if len(lines) <= limit:
        return "\n".join(lines)
    return "\n".join([f"...（省略 {len(lines) - limit} 行）"] + lines[-limit:])


def _run_audit_file(lean_dir: Path, audit_name: str) -> str:
    env = _lean_env(lean_dir)
    result = _run([env.lake, "env", "lean", audit_name], cwd=lean_dir,
                  timeout=_timeout_env("LEAN_AUDIT_TIMEOUT", 600),
                  env=env.subprocess_env())
    output = result.stdout or ""
    if result.returncode != 0:
        raise AuditError(
            f"`lake env lean {audit_name}` 失败（退出码 {result.returncode}）：\n"
            f"{_tail(output)}"
        )
    return output


def _parse_axiom_lines(
    output: str, decls: list[str]
) -> tuple[dict[str, list[str]], int]:
    """解析 `#print axioms` 输出段，返回 (name -> 公理列表, 该段起始行号)。"""
    lines = output.splitlines()
    first = None
    for index, line in enumerate(lines):
        if _AXIOM_LINE_RE.match(line):
            first = index
            break
    if first is None:
        raise AuditError(
            "`lake env lean` 输出中没有找到任何 `#print axioms` 结果行；"
            "请确认 Audit.lean 已生成且构建成功：\n" + _tail(output)
        )
    axioms: dict[str, list[str]] = {}
    order: list[str] = []
    for line_no, line in enumerate(lines[first:], start=first + 1):
        if not line.strip():
            continue
        if _DIAGNOSTIC_RE.match(line):
            continue
        match = _AXIOM_LINE_RE.match(line)
        if match is None:
            if line.startswith((" ", "\t")):
                continue
            raise AuditError(
                f"无法解析审计输出第 {line_no} 行（预期 'name' does not/depends on axioms）：{line!r}"
            )
        name = match.group("name")
        if name in axioms:
            raise AuditError(f"审计输出中定理 {name} 出现了多行结果（只允许一行）")
        if match.group("none"):
            axioms[name] = []
        else:
            raw = match.group("axioms").strip()
            axioms[name] = [item.strip() for item in raw.split(",") if item.strip()]
        order.append(name)
    expected = set(decls)
    missing = [decl for decl in decls if decl not in axioms]
    extra = [name for name in order if name not in expected]
    if missing or extra:
        details = []
        if missing:
            details.append("缺少输出行：" + ", ".join(missing[:8]) + (" ..." if len(missing) > 8 else ""))
        if extra:
            details.append("多余输出行：" + ", ".join(extra[:8]) + (" ..." if len(extra) > 8 else ""))
        raise AuditError("审计输出与源码中的定理集合不一致（" + "；".join(details) + "）")
    return axioms, first


def _parse_check_records(output: str, first_axiom_line_index: int, decls: list[str]) -> dict[str, str]:
    """解析 `#check` 输出段：每条定理一个记录（首行顶格，续行缩进）。"""
    lines = output.splitlines()[:first_axiom_line_index]
    records: list[list[str]] = []
    current: list[str] | None = None
    skipped_diagnostics = 0
    for line in lines:
        if not line.strip():
            continue
        if _DIAGNOSTIC_RE.match(line):
            # 诊断行不属于任何记录；忽略（构建失败已在上一步处理）。
            skipped_diagnostics += 1
            current = None
            continue
        if line.startswith((" ", "\t")):
            if current is not None:
                current.append(line)
            continue
        current = [line]
        records.append(current)
    if skipped_diagnostics:
        # 有诊断输出说明 stderr 混进了 stdout 的解析区，保守失败。
        raise AuditError(
            f"`#check` 输出段包含 {skipped_diagnostics} 行 Lean 诊断信息，无法可靠锁定陈述"
        )
    if len(records) != len(decls):
        raise AuditError(
            f"`#check` 输出记录数 {len(records)} 与定理数 {len(decls)} 不一致"
            f"（缺行或多行都会导致陈述无法锁定）：\n{_tail(output, 20)}"
        )
    result: dict[str, str] = {}
    for index, record in enumerate(records):
        first_line = record[0]
        name = first_line.split(None, 1)[0]
        expected = decls[index]
        if name != expected:
            raise AuditError(
                f"`#check` 第 {index + 1} 条输出为 {name!r}，预期 {expected!r}"
                f"（审计文件与源码顺序不一致）"
            )
        normalized = " ".join(" ".join(record).split())
        if not normalized.startswith(name):
            raise AuditError(f"`#check` 输出记录异常：{first_line!r}")
        result[expected] = normalized
    return result


# --------------------------------------------------------------------------- #
# 陈述锁
# --------------------------------------------------------------------------- #
def _build_lock(decls: list[tuple[str, str]], checks: dict[str, str]) -> dict:
    modules: dict[str, dict[str, str]] = {}
    for module, decl in decls:
        modules.setdefault(module, {})[decl] = checks[decl]
    return {
        "schema_version": LOCK_SCHEMA_VERSION,
        "note": "由 python3 scripts/gen_axiom_audit.py --write-lock 生成；"
        "锁定每条 theorem/lemma 的 #check 输出（含名字与类型）。"
        "修改陈述后需审核并重新生成。",
        "modules": modules,
    }


def render_lock(lock: dict) -> str:
    return json.dumps(lock, ensure_ascii=False, indent=2, sort_keys=True) + "\n"


def load_lock() -> dict:
    if not STATEMENTS_LOCK.is_file():
        raise AuditError(
            f"缺少 {_display(STATEMENTS_LOCK)}：定理陈述未锁定。"
            "请运行 python3 scripts/gen_axiom_audit.py --write-lock 并提交 lock 文件"
        )
    try:
        lock = json.loads(STATEMENTS_LOCK.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        raise AuditError(f"{_display(STATEMENTS_LOCK)} 不是合法 JSON：{exc}") from exc
    if not isinstance(lock, dict) or not isinstance(lock.get("modules"), dict):
        raise AuditError(f"{_display(STATEMENTS_LOCK)} 结构非法：缺少 modules 对象")
    return lock


def lock_expected_names(lock: dict) -> set[str]:
    names: set[str] = set()
    for module_map in lock["modules"].values():
        if not isinstance(module_map, dict):
            raise AuditError(f"{_display(STATEMENTS_LOCK)} 结构非法：模块条目必须是对象")
        names.update(module_map.keys())
    return names


def _diff_lock(expected_lock: dict, actual_lock: dict) -> list[str]:
    problems: list[str] = []
    expected_modules = expected_lock["modules"]
    actual_modules = actual_lock["modules"]
    missing_modules = sorted(set(expected_modules) - set(actual_modules))
    extra_modules = sorted(set(actual_modules) - set(expected_modules))
    for module in missing_modules:
        problems.append(f"lock 缺少模块 {module!r}（源码新增了模块或模块改名）")
    for module in extra_modules:
        problems.append(f"lock 多出模块 {module!r}（源码删除了模块或模块改名）")
    for module in sorted(set(expected_modules) & set(actual_modules)):
        expected_entries = expected_modules[module]
        actual_entries = actual_modules[module]
        missing = sorted(set(expected_entries) - set(actual_entries))
        extra = sorted(set(actual_entries) - set(expected_entries))
        for name in missing:
            problems.append(f"lock 缺少定理 {name!r}（新增定理必须重新生成 lock）")
        for name in extra:
            problems.append(f"lock 多出定理 {name!r}（删除/改名定理必须重新生成 lock）")
        for name in sorted(set(expected_entries) & set(actual_entries)):
            if expected_entries[name] != actual_entries[name]:
                problems.append(
                    f"定理陈述改变：{name!r}\n"
                    f"    lock: {actual_entries[name]}\n"
                    f"     源码: {expected_entries[name]}"
                )
    return problems


LOCK_HINT = (
    "若为有意修改，审核后运行 `python3 scripts/gen_axiom_audit.py --write-lock` "
    "并提交 assets/lean/statements.lock"
)


# --------------------------------------------------------------------------- #
# 各命令
# --------------------------------------------------------------------------- #
def _check_static(lean_dir: Path) -> tuple[list[str], list[tuple[str, str]]]:
    findings = scan_forbidden(lean_dir)
    if findings:
        raise AuditError("源码中出现了禁用构造：\n  - " + "\n  - ".join(findings))
    modules, decls = parse_declarations(lean_dir)
    if not decls:
        raise AuditError(f"{_display(lean_dir)} 下没有找到任何 theorem/lemma 声明")
    return modules, decls


def _audit_file_status(lean_dir: Path, expected: str) -> bool:
    """assets/lean/Audit.lean 是否与生成内容一致。"""
    if not is_default_dir(lean_dir):
        return True
    audit_file = lean_dir / AUDIT_FILE_NAME
    if not audit_file.is_file():
        raise AuditError(
            f"缺少 {_display(audit_file)}；请运行 python3 scripts/gen_axiom_audit.py --write"
        )
    actual = audit_file.read_text(encoding="utf-8")
    if actual == expected:
        return True
    diff = list(
        difflib.unified_diff(
            actual.splitlines(),
            expected.splitlines(),
            fromfile=f"{_display(audit_file)}（当前）",
            tofile=f"{_display(audit_file)}（应生成）",
            lineterm="",
        )
    )
    details = "\n".join(diff[:40])
    if len(diff) > 40:
        details += f"\n...（省略 {len(diff) - 40} 行）"
    raise AuditError(
        f"{_display(audit_file)} 与生成结果不一致（审计列表已过期）；"
        "请运行 python3 scripts/gen_axiom_audit.py --write 后重新提交\n" + details
    )


def _verify_axioms(axioms: dict[str, list[str]], allowed: list[str]) -> None:
    allowed_set = set(allowed)
    problems: list[str] = []
    for name in sorted(axioms):
        for axiom in axioms[name]:
            if axiom in allowed_set:
                continue
            hint = ""
            if axiom in {"sorryAx"}:
                hint = "（证明未闭合，出现 sorry/admit）"
            elif axiom == "Lean.ofReduceBool":
                hint = "（native 判定绕过 kernel）"
            problems.append(f"{name} 依赖白名单外的公理 {axiom}{hint}")
    if problems:
        raise AuditError(
            "公理白名单校验失败（允许：" + "、".join(allowed) + "）：\n  - "
            + "\n  - ".join(problems)
        )


def _collect_build_evidence(
    lean_dir: Path, modules: list[str], decls: list[tuple[str, str]], audit_name: str
) -> tuple[dict[str, list[str]], dict[str, str]]:
    decl_names = [name for _, name in decls]
    output = _run_audit_file(lean_dir, audit_name)
    axioms, first_axiom_line = _parse_axiom_lines(output, decl_names)
    checks = _parse_check_records(output, first_axiom_line, decl_names)
    return axioms, checks


def cmd_check(lean_dir: Path, static_only: bool) -> int:
    modules, decls = _check_static(lean_dir)
    expected = render_audit(modules, decls)
    _audit_file_status(lean_dir, expected)

    if is_default_dir(lean_dir):
        # 静态阶段也校验 lock 的名称集合（无需 Lean 也能发现"新增定理未锁"）。
        lock = load_lock()
        locked_names = lock_expected_names(lock)
        source_names = {name for _, name in decls}
        missing = sorted(source_names - locked_names)
        extra = sorted(locked_names - source_names)
        if missing or extra:
            details = []
            if missing:
                details.append("lock 缺少：" + ", ".join(missing[:8]))
            if extra:
                details.append("lock 多出：" + ", ".join(extra[:8]))
            raise AuditError(
                "statements.lock 与源码定理集合不一致（"
                + "；".join(details)
                + "）。"
                + LOCK_HINT
            )

    if static_only:
        print(
            f"axiom audit: OK（static）— {len(decls)} 条 theorem/lemma，"
            f"{len(modules)} 个模块，Audit.lean 与 statements.lock 名称集合一致"
        )
        return 0

    if not lean_dir.is_dir():
        raise EnvironmentError(f"找不到目录 {_display(lean_dir)}")
    _build_project(lean_dir)

    if is_default_dir(lean_dir):
        audit_name = AUDIT_FILE_NAME
        axioms, checks = _collect_build_evidence(lean_dir, modules, decls, audit_name)
        allowed = load_allowed_axioms()
        _verify_axioms(axioms, allowed)
        lock = load_lock()
        expected_lock = _build_lock(decls, checks)
        problems = _diff_lock(expected_lock, lock)
        if problems:
            raise AuditError(
                "statements.lock 与源码不一致（定理陈述被修改/删除/新增）：\n  - "
                + "\n  - ".join(problems)
                + "\n"
                + LOCK_HINT
            )
        print(
            f"axiom audit: OK — {len(decls)} 条 theorem/lemma 的公理依赖均在白名单内"
            f"（{'、'.join(allowed)}）；{len(modules)} 个模块；statements.lock 与源码逐条一致"
        )
        return 0

    # 非默认目录：静态扫描 + 构建 + 公理白名单（无 statements.lock 要求）。
    audit_name = f"_AxiomAuditCheck.{__import__('os').getpid()}.lean"
    audit_path = lean_dir / audit_name
    try:
        audit_path.write_text(expected, encoding="utf-8")
        axioms, _checks = _collect_build_evidence(lean_dir, modules, decls, audit_name)
    finally:
        try:
            audit_path.unlink()
        except OSError:
            pass
    _verify_axioms(axioms, load_allowed_axioms())
    print(
        f"axiom audit: OK — {_display(lean_dir)}: {len(decls)} 条 theorem/lemma 的公理依赖"
        f"均在白名单内（{'、'.join(load_allowed_axioms())}）；{len(modules)} 个模块"
        "（子项目不要求 statements.lock）"
    )
    return 0


def cmd_write(lean_dir: Path) -> int:
    if not is_default_dir(lean_dir):
        raise EnvironmentError(
            "--write 只允许用于 assets/lean（子项目审计文件由 --check 临时生成，不落盘）"
        )
    modules, decls = _check_static(lean_dir)
    expected = render_audit(modules, decls)
    audit_file = lean_dir / AUDIT_FILE_NAME
    if audit_file.exists() and audit_file.read_text(encoding="utf-8") == expected:
        print(f"axiom audit: 不变 — {len(decls)} 条 theorem/lemma，{len(modules)} 个模块")
        return 0
    audit_file.write_text(expected, encoding="utf-8")
    print(
        f"axiom audit: 已写入 {_display(audit_file)} — "
        f"{len(decls)} 条 theorem/lemma，{len(modules)} 个模块；"
        "请运行 --write-lock 更新 statements.lock"
    )
    return 0


def cmd_write_lock(lean_dir: Path) -> int:
    if not is_default_dir(lean_dir):
        raise EnvironmentError("--write-lock 只允许用于 assets/lean")
    modules, decls = _check_static(lean_dir)
    expected = render_audit(modules, decls)
    _audit_file_status(lean_dir, expected)
    if not lean_dir.is_dir():
        raise EnvironmentError(f"找不到目录 {_display(lean_dir)}")
    _build_project(lean_dir)
    axioms, checks = _collect_build_evidence(lean_dir, modules, decls, AUDIT_FILE_NAME)
    _verify_axioms(axioms, load_allowed_axioms())
    lock = _build_lock(decls, checks)
    rendered = render_lock(lock)
    if STATEMENTS_LOCK.is_file() and STATEMENTS_LOCK.read_text(encoding="utf-8") == rendered:
        print(
            f"axiom audit: statements.lock 不变 — {len(decls)} 条 theorem/lemma，"
            f"{len(modules)} 个模块"
        )
        return 0
    STATEMENTS_LOCK.write_text(rendered, encoding="utf-8")
    print(
        f"axiom audit: 已写入 {_display(STATEMENTS_LOCK)} — "
        f"{len(decls)} 条 theorem/lemma，{len(modules)} 个模块"
    )
    return 0


# --------------------------------------------------------------------------- #
def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description=(
            "生成/校验 Lean 公理审计文件（逐条 #check + #print axioms 解析 + 白名单 + "
            "statements.lock）并静态扫描禁用构造。"
        )
    )
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--write", action="store_true", help="重新生成 assets/lean/Audit.lean")
    mode.add_argument(
        "--check",
        action="store_true",
        help="静态扫描 + 构建并解析审计输出 + 验证白名单与 statements.lock（CI 用）",
    )
    mode.add_argument(
        "--write-lock",
        action="store_true",
        help="构建并重新生成 assets/lean/statements.lock（语句有意修改后使用）",
    )
    parser.add_argument(
        "--dir",
        default=None,
        help="Lean 项目根（含 lakefile.toml 的目录；默认 assets/lean）",
    )
    parser.add_argument(
        "--static-only",
        action="store_true",
        help="--check 时跳过 Lean 构建与输出解析（无 Lean 环境时使用）",
    )
    args = parser.parse_args(argv)

    if args.static_only and not args.check:
        parser.error("--static-only 只能与 --check 一起使用")
    if args.write or args.write_lock:
        if args.dir:
            parser.error("--write/--write-lock 不支持 --dir（只允许 assets/lean）")

    lean_dir = Path(args.dir).expanduser() if args.dir else DEFAULT_LEAN_DIR
    if not lean_dir.is_absolute():
        candidate = (Path.cwd() / lean_dir).resolve()
        if not candidate.is_dir() and (REPO_ROOT / lean_dir).is_dir():
            candidate = (REPO_ROOT / lean_dir).resolve()
        lean_dir = candidate
    lean_dir = lean_dir.resolve()

    if not lean_dir.is_dir():
        print(f"[FAIL] 找不到目录 {lean_dir}", file=sys.stderr)
        return 2
    if args.dir and not (lean_dir / "lakefile.toml").is_file():
        print(
            f"[FAIL] {lean_dir} 下没有 lakefile.toml，不是 Lean 项目根",
            file=sys.stderr,
        )
        return 2

    try:
        if args.write_lock:
            return cmd_write_lock(lean_dir)
        if args.write:
            return cmd_write(lean_dir)
        if args.check:
            return cmd_check(lean_dir, args.static_only)
        modules, decls = _check_static(lean_dir)
        sys.stdout.write(render_audit(modules, decls))
        print(
            f"-- {len(decls)} 条 theorem/lemma，{len(modules)} 个模块（未落盘；用 --write 写回）",
            file=sys.stderr,
        )
        return 0
    except EnvironmentError as exc:
        print(f"[FAIL] {exc}", file=sys.stderr)
        return 2
    except AuditError as exc:
        print(f"[FAIL] {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
