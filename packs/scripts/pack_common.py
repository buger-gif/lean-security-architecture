#!/usr/bin/env python3
"""定理包工具链公共库。

被下列脚本复用：
  - packs/scripts/check_packs.py   定理包检查器
  - packs/scripts/gen_pack_lock.py 包元数据锁定文件生成器
  - packs/scripts/run_negative.py  负例测试运行器
  - scripts/check_packs.py         根目录薄包装入口

只依赖 Python 标准库。Lean 工具链通过 `lake` / `lake env lean` 调用；
所有临时 Lean 文件都以 `_PackCheck` / `_PackMeta` 开头，由调用方在 finally 中清理。
"""

from __future__ import annotations

import hashlib
import json
import os
import re
import shutil
import subprocess
from dataclasses import dataclass, field
from datetime import datetime
from pathlib import Path
from typing import Any, Iterable, Sequence

# ---------------------------------------------------------------------------
# 常量
# ---------------------------------------------------------------------------

PACKS_SCRIPTS_DIR = Path(__file__).resolve().parent
REPO_ROOT = PACKS_SCRIPTS_DIR.parents[1]  # packs/scripts -> repo root
PACKS_ROOT = REPO_ROOT / "packs"

EXPECTED_TOOLCHAIN = "leanprover/lean4:v4.36.0"
ALLOWED_AXIOMS: tuple[str, ...] = ("propext", "Classical.choice", "Quot.sound")

DEFAULT_BUILD_TIMEOUT = 900
DEFAULT_LEAN_TIMEOUT = 300

EXCLUDED_DIR_NAMES = {
    ".lake",
    ".git",
    ".github",
    "__pycache__",
    "node_modules",
    ".venv",
    ".cache",
}

CHECK_TEMP_PREFIX = "_PackCheck"
META_TEMP_PREFIX = "_PackMeta"
TEMP_FILE_PREFIXES = (CHECK_TEMP_PREFIX, META_TEMP_PREFIX)

# 安全层：这些层的 modelChecked 条目必须给出 satisfiableBy / discriminates
SAFETY_LAYERS = ("isolation", "mediation", "capability", "trust-boundary", "hook",
                 "identity-binding", "audit-integrity")

STATUS_VALUES = (
    "machineChecked",
    "modelChecked",
    "formalSemantics",
    "analysis",
    "proposed",
    "partiallyProved",
    "noPublicProof",
)

CONFIDENCE_VALUES = ("verified", "reported", "inferred")

# Lean 源码禁用构造（R2 / SPEC §9）。token 为展示名，pattern 为匹配正则。
FORBIDDEN_TOKENS: tuple[tuple[str, str], ...] = (
    ("sorry", r"(?<![\w'.])sorry\b"),
    ("admit", r"(?<![\w'.])admit\b"),
    ("axiom", r"(?<![\w'.])axiom\b"),
    ("unsafe", r"(?<![\w'.])unsafe\b"),
    ("partial", r"(?<![\w'.])partial\b"),
    ("native_decide", r"(?<![\w'.])native_decide\b"),
    ("#eval", re.escape("#eval")),
    ("IO.", r"(?<![\w'.])IO\."),
    ("System.", r"(?<![\w'.])System\."),
    ("implemented_by", r"(?<![\w'.])implemented_by\b"),
    ("@[extern", re.escape("@[extern")),
    ("@extern", re.escape("@extern")),
)

# Lean 名字（生成 #check / #dump_sig 前做注入防护）
LEAN_NAME_RE = re.compile(r"^[A-Za-z_][A-Za-z0-9_']*(?:\.[A-Za-z_][A-Za-z0-9_']*)*$")

# #print axioms 输出行（续行会先被拼成逻辑行）
AXIOM_LINE_RE = re.compile(
    r"^'(?P<name>.+)' (?:(?P<none>does not depend on any axioms)|"
    r"depends on axioms: \[(?P<axioms>.*)\])\s*$"
)

# Lean 诊断行，如 SecarchCore/Basic.lean:31:8: error: ...
DIAGNOSTIC_RE = re.compile(r"^\S+:\d+:\d+: (?:error|warning|info):")

DUMP_SIG_ELAB = '''\
open Lean Elab Command

/-- 打印声明签名与公理依赖：`SIG\\t<name>\\t<type>\\tAXIOMS\\t<axioms,分隔>` -/
elab "#dump_sig " n:ident : command => do
  let name := n.getId
  let typeFmt <- liftTermElabM do
    let ci <- getConstInfo name
    Lean.PrettyPrinter.ppExpr ci.type
  let typeStr := String.intercalate " " (typeFmt.pretty.splitOn "\\n")
  let axs <- Lean.collectAxioms name
  let axStr := String.intercalate "," (axs.toList.map toString)
  logInfo m!"SIG\\t{name}\\t{typeStr}\\tAXIOMS\\t{axStr}"'''

# ---------------------------------------------------------------------------
# 异常
# ---------------------------------------------------------------------------


class PackError(RuntimeError):
    """工具链内部可预期的错误（配置/结构/解析/工具缺失）。"""


class ToolchainError(PackError):
    """lean/lake 不可用。"""


class PackFormatError(PackError):
    """Pack.lean / lakefile.toml 无法解析。"""


# ---------------------------------------------------------------------------
# 环境与子进程
# ---------------------------------------------------------------------------


def prepare_env() -> None:
    """把 elan 的 bin 目录放入 PATH（仅当存在且尚未在 PATH 中）。"""
    elan_bin = Path.home() / ".elan" / "bin"
    if not elan_bin.is_dir():
        return
    parts = os.environ.get("PATH", "").split(os.pathsep)
    if str(elan_bin) not in parts:
        os.environ["PATH"] = str(elan_bin) + os.pathsep + os.environ.get("PATH", "")


def find_lake() -> str | None:
    prepare_env()
    return shutil.which("lake")


def require_lake() -> str:
    lake = find_lake()
    if lake is None:
        raise ToolchainError(
            "找不到 lake。请确认 Lean 工具链已安装，并执行 "
            '`export PATH="$HOME/.elan/bin:$PATH"`。'
        )
    return lake


@dataclass
class RunResult:
    cmd: list[str]
    ok: bool
    output: str
    timed_out: bool = False

    @property
    def returncode(self) -> int:
        return 0 if self.ok else 1


def run_command(
    cmd: Sequence[str],
    cwd: Path | str,
    timeout: int = DEFAULT_LEAN_TIMEOUT,
) -> RunResult:
    """运行子进程，合并 stderr 到 stdout，返回结果（不抛异常）。"""
    argv = [str(part) for part in cmd]
    try:
        proc = subprocess.run(
            argv,
            cwd=str(cwd),
            stdin=subprocess.DEVNULL,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            errors="replace",
            timeout=timeout,
        )
        return RunResult(cmd=argv, ok=proc.returncode == 0, output=proc.stdout)
    except FileNotFoundError:
        return RunResult(cmd=argv, ok=False, output=f"命令不存在：{argv[0]}")
    except subprocess.TimeoutExpired as exc:
        output = exc.stdout or ""
        if isinstance(output, bytes):
            output = output.decode("utf-8", "replace")
        return RunResult(
            cmd=argv,
            ok=False,
            output=output + f"\n[超时] 命令超过 {timeout}s 未结束：{' '.join(argv)}",
            timed_out=True,
        )


def lake_build(cfg: "PackConfig", timeout: int = DEFAULT_BUILD_TIMEOUT) -> RunResult:
    lake = require_lake()
    return run_command([lake, "build"], cwd=cfg.path, timeout=timeout)


def lake_lean(
    cfg: "PackConfig",
    lean_file: Path,
    timeout: int = DEFAULT_LEAN_TIMEOUT,
) -> RunResult:
    lake = require_lake()
    try:
        rel = lean_file.resolve().relative_to(cfg.path.resolve())
    except ValueError:
        rel = lean_file
    return run_command([lake, "env", "lean", str(rel)], cwd=cfg.path, timeout=timeout)


def summarize_errors(output: str, limit: int = 10) -> list[str]:
    """从构建/Lean 输出提取便于人读的错误行。"""
    picked: list[str] = []
    for line in output.splitlines():
        text = line.strip()
        if not text:
            continue
        if "error" in text.lower() or text.startswith("✖"):
            if text not in picked:
                picked.append(text)
        if len(picked) >= limit:
            break
    if not picked:
        tail = [line.strip() for line in output.splitlines() if line.strip()]
        picked = tail[-limit:]
    return picked


# ---------------------------------------------------------------------------
# 路径 / 文件
# ---------------------------------------------------------------------------


def now_iso() -> str:
    return datetime.now().astimezone().isoformat(timespec="seconds")


def rel_to_repo(path: Path) -> str:
    try:
        return path.resolve().relative_to(REPO_ROOT.resolve()).as_posix()
    except ValueError:
        return str(path)


def read_text(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def write_text(path: Path, content: str) -> None:
    path.write_text(content, encoding="utf-8")


def sha256_text(text: str) -> str:
    return "sha256:" + hashlib.sha256(text.encode("utf-8")).hexdigest()


def sha256_bytes(data: bytes) -> str:
    return "sha256:" + hashlib.sha256(data).hexdigest()


def iter_files(root: Path) -> Iterable[Path]:
    """遍历目录下文件，跳过 .lake/.git 等目录与工具临时文件。"""
    if not root.is_dir():
        return
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = sorted(
            d for d in dirnames if d not in EXCLUDED_DIR_NAMES and not d.startswith(".")
        )
        for filename in sorted(filenames):
            path = Path(dirpath) / filename
            if filename.startswith(TEMP_FILE_PREFIXES):
                continue
            yield path


def iter_lean_files(root: Path) -> Iterable[Path]:
    for path in iter_files(root):
        if path.suffix == ".lean":
            yield path


def module_name(pack_dir: Path, path: Path) -> str | None:
    try:
        rel = path.resolve().relative_to(pack_dir.resolve())
    except ValueError:
        return None
    if rel.suffix != ".lean":
        return None
    parts = list(rel.with_suffix("").parts)
    return ".".join(parts)


# ---------------------------------------------------------------------------
# Lean 源码静态扫描
# ---------------------------------------------------------------------------


def blank_comments_and_strings(text: str) -> str:
    """把 Lean 注释与字符串字面量内容替换成空格（保留换行）。

    与 scripts/gen_axiom_audit.py 相同的思路，便于静态扫描不误报
    （注释里出现 `sorry`、字符串里出现 `axiom` 都不算违规）。
    """
    out: list[str] = []
    i = 0
    n = len(text)
    while i < n:
        ch = text[i]
        nxt = text[i + 1] if i + 1 < n else ""
        if ch == "/" and nxt == "-":
            depth = 1
            out.extend((" ", " "))
            i += 2
            while i < n and depth:
                pair = text[i : i + 2]
                if pair == "/-":
                    depth += 1
                    out.extend((" ", " "))
                    i += 2
                elif pair == "-/":
                    depth -= 1
                    out.extend((" ", " "))
                    i += 2
                else:
                    out.append("\n" if text[i] == "\n" else " ")
                    i += 1
            continue
        if ch == "-" and nxt == "-":
            while i < n and text[i] != "\n":
                out.append(" ")
                i += 1
            continue
        if ch == '"':
            out.append('"')
            i += 1
            while i < n:
                cur = text[i]
                if cur == "\\":
                    out.append(" ")
                    i += 1
                    if i < n:
                        out.append("\n" if text[i] == "\n" else " ")
                        i += 1
                    continue
                if cur == '"':
                    out.append('"')
                    i += 1
                    break
                out.append("\n" if cur == "\n" else " ")
                i += 1
            continue
        out.append(ch)
        i += 1
    return "".join(out)


def strip_comments(text: str) -> str:
    """去掉 Lean 注释、保留字符串内容（供解析结构化字面量）。"""
    out: list[str] = []
    i = 0
    n = len(text)
    while i < n:
        ch = text[i]
        nxt = text[i + 1] if i + 1 < n else ""
        if ch == "/" and nxt == "-":
            depth = 1
            out.extend((" ", " "))
            i += 2
            while i < n and depth:
                pair = text[i : i + 2]
                if pair == "/-":
                    depth += 1
                    out.extend((" ", " "))
                    i += 2
                elif pair == "-/":
                    depth -= 1
                    out.extend((" ", " "))
                    i += 2
                else:
                    out.append("\n" if text[i] == "\n" else " ")
                    i += 1
            continue
        if ch == "-" and nxt == "-":
            while i < n and text[i] != "\n":
                out.append(" ")
                i += 1
            continue
        if ch == '"':
            out.append(ch)
            i += 1
            while i < n:
                cur = text[i]
                if cur == "\\":
                    out.append(cur)
                    i += 1
                    if i < n:
                        out.append(text[i])
                        i += 1
                    continue
                out.append(cur)
                i += 1
                if cur == '"':
                    break
            continue
        out.append(ch)
        i += 1
    return "".join(out)


@dataclass(frozen=True)
class ForbiddenViolation:
    rel: str
    line: int
    token: str
    text: str

    def describe(self) -> str:
        return f"{self.rel}:{self.line} 含禁用构造 `{self.token}`：{self.text}"


def scan_forbidden(pack_dir: Path) -> list[ForbiddenViolation]:
    """静态扫描包内 .lean 源码，返回禁用构造列表（P0）。"""
    violations: list[ForbiddenViolation] = []
    for path in iter_lean_files(pack_dir):
        try:
            original = read_text(path)
        except UnicodeDecodeError as exc:  # 非 UTF-8 源文件
            violations.append(
                ForbiddenViolation(
                    rel=path.relative_to(pack_dir).as_posix(),
                    line=0,
                    token="<encoding>",
                    text=f"无法以 UTF-8 读取：{exc}",
                )
            )
            continue
        blank = blank_comments_and_strings(original)
        rel = path.relative_to(pack_dir).as_posix()
        for token, pattern in FORBIDDEN_TOKENS:
            regex = re.compile(pattern)
            for match in regex.finditer(blank):
                line_no = blank.count("\n", 0, match.start()) + 1
                line_text = original.splitlines()[line_no - 1].strip()
                violations.append(
                    ForbiddenViolation(
                        rel=rel, line=line_no, token=token, text=line_text
                    )
                )
    return violations


# ---------------------------------------------------------------------------
# 声明解析（theorem/lemma 全名，含 namespace 前缀）
# ---------------------------------------------------------------------------

_OPEN_ROOT_RE = re.compile(r"^\s*end(?:\s+([A-Za-z_][\w.']*))?\s*$", re.MULTILINE)
_KIND_RE = re.compile(
    r"^\s*(?:noncomputable\s+)?(namespace|section)(?:\s+([A-Za-z_][\w.']*))?\s*$",
    re.MULTILINE,
)
_DECL_RE = re.compile(
    r"(?m)^[ \t]*(?:@\[[^\n]*\][ \t]*\n[ \t]*)*"
    r"(?:(?:noncomputable|protected|private|unsafe|partial|local)[ \t]+)*"
    r"(?:theorem|lemma)[ \t\r\n]+(?P<name>[A-Za-z_][\w.'?!]*)"
)


@dataclass(frozen=True)
class DeclInfo:
    """包内一条 theorem/lemma 声明。"""

    name: str
    module: str
    file: str
    line: int
    private: bool = False


def _iter_structure_events(blank: str) -> Iterable[tuple[int, str, str]]:
    """按位置产出 namespace/section 打开与 end 关闭事件。

    事件 (位置, 种类, 名字)：
      - ("namespace", name)：打开命名空间，名字进入声明全名前缀；
      - ("section", name)：打开 section，**不进入前缀**（Lean 的
        `section foo` 名字只是作用域标签）；`noncomputable section` 同样处理；
      - ("close", "")：`end` / `end foo` 关闭最近的作用域。
    """
    events: list[tuple[int, str, str]] = []
    for match in _KIND_RE.finditer(blank):
        kind = "namespace" if match.group(1) == "namespace" else "section"
        events.append((match.start(), kind, match.group(2) or ""))
    for match in _OPEN_ROOT_RE.finditer(blank):
        events.append((match.start(), "close", ""))
    events.sort(key=lambda item: item[0])
    return events


def parse_declarations(pack_dir: Path) -> list[DeclInfo]:
    """解析包内所有 .lean 的 public theorem/lemma 全名（按文件/位置排序）。

    仅做文本级解析（不依赖构建），用于 P0.5 事实核查与伴随定理名称匹配。
    私有声明不纳入（无法从包入口 `#check`）。
    """
    decls: list[DeclInfo] = []
    seen: set[str] = set()
    for path in iter_lean_files(pack_dir):
        rel = path.relative_to(pack_dir).as_posix()
        module = module_name(pack_dir, path)
        if module is None:
            continue
        original = read_text(path)
        blank = blank_comments_and_strings(original)
        stack: list[tuple[str, str]] = []
        events = list(_iter_structure_events(blank))
        event_index = 0
        for match in _DECL_RE.finditer(blank):
            while event_index < len(events) and events[event_index][0] < match.start():
                _, kind, name = events[event_index]
                if kind in ("namespace", "section"):
                    stack.append((kind, name))
                elif stack:
                    stack.pop()
                event_index += 1
            short = match.group("name")
            prefix = ".".join(
                name for kind, name in stack if kind == "namespace" and name
            )
            full = f"{prefix}.{short}" if prefix else short
            is_private = bool(re.search(r"\bprivate\b", match.group(0)))
            line_no = blank.count("\n", 0, match.start()) + 1
            if is_private:
                continue
            if full in seen:
                continue
            seen.add(full)
            decls.append(
                DeclInfo(
                    name=full,
                    module=module,
                    file=rel,
                    line=line_no,
                    private=is_private,
                )
            )
    return decls


# ---------------------------------------------------------------------------
# Pack.lean 结构化字面量解析（def pack / def entries）
# ---------------------------------------------------------------------------


def _skip_ws(text: str, i: int) -> int:
    while i < len(text) and text[i] in " \t\r\n":
        i += 1
    return i


def _parse_string(text: str, i: int) -> tuple[str, int]:
    if i >= len(text) or text[i] != '"':
        raise PackFormatError(f"期望字符串字面量，位置 {i}")
    out: list[str] = []
    j = i + 1
    while j < len(text):
        ch = text[j]
        if ch == '"':
            return "".join(out), j + 1
        if ch == "\\":
            if j + 1 >= len(text):
                break
            nxt = text[j + 1]
            j += 2
            if nxt == "n":
                out.append("\n")
            elif nxt == "t":
                out.append("\t")
            elif nxt == "r":
                out.append("\r")
            elif nxt == "\\":
                out.append("\\")
            elif nxt == '"':
                out.append('"')
            elif nxt == "'":
                out.append("'")
            elif nxt == "u" and j < len(text) and text[j] == "{":
                end = text.find("}", j)
                if end < 0:
                    raise PackFormatError("字符串中的 \\u{...} 未闭合")
                try:
                    out.append(chr(int(text[j + 1 : end], 16)))
                except ValueError as exc:
                    raise PackFormatError(f"非法 unicode 转义：{exc}") from exc
                j = end + 1
            else:
                out.append(nxt)
            continue
        out.append(ch)
        j += 1
    raise PackFormatError("字符串字面量未闭合")


_IDENT_RE = re.compile(r"[A-Za-z_][A-Za-z0-9_'.]*")
_NUMBER_RE = re.compile(r"-?\d+(?:\.\d+)?")
_FIELD_RE = re.compile(r"([A-Za-z_][A-Za-z0-9_'.]*)\s*:=")


def _parse_value(text: str, i: int) -> tuple[Any, int]:
    i = _skip_ws(text, i)
    if i >= len(text):
        raise PackFormatError("字面量意外结束")
    ch = text[i]
    if ch == '"':
        return _parse_string(text, i)
    if ch == "[":
        return _parse_list(text, i)
    if ch == "{":
        return _parse_record(text, i)
    if ch == ".":
        match = _IDENT_RE.match(text, i + 1)
        if not match:
            raise PackFormatError(f"非法枚举字面量，位置 {i}")
        return "." + match.group(0), match.end()
    match = _IDENT_RE.match(text, i)
    if match:
        word = match.group(0)
        end = match.end()
        if word == "some":
            value, end = _parse_value(text, end)
            return value, end
        if word == "none":
            return None, end
        if word == "true":
            return True, end
        if word == "false":
            return False, end
        return word, end
    match = _NUMBER_RE.match(text, i)
    if match:
        raw = match.group(0)
        return (float(raw) if "." in raw else int(raw)), match.end()
    raise PackFormatError(f"无法解析字面量，位置 {i}：{text[i:i+40]!r}")


def _parse_list(text: str, i: int) -> tuple[list[Any], int]:
    if text[i] != "[":
        raise PackFormatError("期望列表字面量")
    items: list[Any] = []
    j = i + 1
    while True:
        j = _skip_ws(text, j)
        if j >= len(text):
            raise PackFormatError("列表字面量未闭合")
        if text[j] == "]":
            return items, j + 1
        if text[j] == ",":
            j += 1
            continue
        value, j = _parse_value(text, j)
        items.append(value)


def _parse_record(text: str, i: int) -> tuple[dict[str, Any], int]:
    if text[i] != "{":
        raise PackFormatError("期望结构体字面量")
    fields: dict[str, Any] = {}
    j = i + 1
    while True:
        j = _skip_ws(text, j)
        if j >= len(text):
            raise PackFormatError("结构体字面量未闭合")
        if text[j] == "}":
            return fields, j + 1
        if text[j] == ",":
            j += 1
            continue
        match = _FIELD_RE.match(text, j)
        if not match:
            raise PackFormatError(f"结构体字段解析失败，位置 {j}：{text[j:j+40]!r}")
        key = match.group(1)
        value, j = _parse_value(text, match.end())
        fields[key] = value


def _find_def_body(text: str, def_name: str) -> int | None:
    match = re.search(
        rf"(?m)^[ \t]*(?:private\s+)?def\s+{re.escape(def_name)}\b", text
    )
    if not match:
        return None
    assign = text.find(":=", match.end())
    if assign < 0:
        return None
    return _skip_ws(text, assign + 2)


def parse_def_record(pack_text: str, def_name: str) -> dict[str, Any] | None:
    body = _find_def_body(strip_comments(pack_text), def_name)
    if body is None:
        return None
    stripped = strip_comments(pack_text)
    if body >= len(stripped) or stripped[body] != "{":
        raise PackFormatError(f"`def {def_name}` 不是结构体字面量")
    record, _ = _parse_record(stripped, body)
    return record


def parse_def_list(pack_text: str, def_name: str) -> list[Any] | None:
    body = _find_def_body(strip_comments(pack_text), def_name)
    if body is None:
        return None
    stripped = strip_comments(pack_text)
    if body >= len(stripped) or stripped[body] != "[":
        raise PackFormatError(f"`def {def_name}` 不是列表字面量")
    items, _ = _parse_list(stripped, body)
    return items


def _as_str(value: Any) -> str:
    if value is None:
        return ""
    if isinstance(value, str):
        return value
    return str(value)


def _as_str_list(value: Any) -> list[str]:
    if value is None:
        return []
    if isinstance(value, str):
        return [value]
    if isinstance(value, list):
        return [_as_str(item) for item in value]
    return [_as_str(value)]


def _status_value(value: Any) -> str:
    text = _as_str(value)
    return text[1:] if text.startswith(".") else text


@dataclass
class EntryLiteral:
    """Pack.lean 中一条 Entry 的字面量内容（结构完整性以 SPEC §9 为准）。"""

    raw: dict[str, Any]

    def get(self, key: str) -> Any:
        return self.raw.get(key)

    @property
    def id(self) -> str:
        return _as_str(self.raw.get("id"))

    @property
    def theorem_name(self) -> str:
        return _as_str(self.raw.get("theoremName"))

    @property
    def layer(self) -> str:
        return _as_str(self.raw.get("layer"))

    @property
    def category(self) -> str:
        return _as_str(self.raw.get("category"))

    @property
    def status(self) -> str:
        return _status_value(self.raw.get("status"))

    @property
    def confidence(self) -> str:
        return _status_value(self.raw.get("confidence"))

    @property
    def evidence_subject(self) -> str | None:
        value = self.raw.get("evidenceSubject")
        if value is None:
            return None
        return _status_value(value)

    @property
    def statement(self) -> str:
        return _as_str(self.raw.get("statement"))

    @property
    def source(self) -> str:
        return _as_str(self.raw.get("source"))

    @property
    def reviewed_at(self) -> str:
        return _as_str(self.raw.get("reviewedAt"))

    @property
    def satisfiable_by(self) -> str | None:
        value = self.raw.get("satisfiableBy")
        if value is None:
            return None
        text = _as_str(value)
        return text or None

    @property
    def discriminates(self) -> list[str]:
        return _as_str_list(self.raw.get("discriminates"))

    @property
    def requires(self) -> list[str]:
        return _as_str_list(self.raw.get("requires"))

    @property
    def assumptions(self) -> list[str]:
        return _as_str_list(self.raw.get("assumptions"))

    @property
    def premises(self) -> list[dict[str, Any]]:
        value = self.raw.get("premises")
        if isinstance(value, list):
            return [item for item in value if isinstance(item, dict)]
        return []

    @property
    def premise_refs(self) -> list[tuple[str, str]]:
        refs: list[tuple[str, str]] = []
        for premise in self.premises:
            refs.append(
                (_as_str(premise.get("premiseId")), _as_str(premise.get("binder")))
            )
        return refs

    def core_premise_exempt(self) -> bool:
        """SPEC：core 包 category=access-control 且 layer=core 的条目可豁免 premise 要求。"""
        return self.layer == "core" and self.category == "access-control"


def entry_to_dict(entry: EntryLiteral) -> dict[str, Any]:
    return {
        "id": entry.id,
        "theoremName": entry.theorem_name,
        "layer": entry.layer,
        "category": entry.category,
        "status": entry.status,
        "confidence": entry.confidence,
        "evidenceSubject": entry.evidence_subject,
        "statement": entry.statement,
        "assumptions": entry.assumptions,
        "premises": [
            {"premiseId": pid, "binder": binder} for pid, binder in entry.premise_refs
        ],
        "satisfiableBy": entry.satisfiable_by,
        "discriminates": entry.discriminates,
        "requires": entry.requires,
        "source": entry.source,
        "reviewedAt": entry.reviewed_at,
    }


# ---------------------------------------------------------------------------
# 包配置
# ---------------------------------------------------------------------------


class PackConfigError(PackError):
    """包目录结构不满足工具链最低要求。"""


@dataclass
class PackConfig:
    path: Path
    package: str
    entry_file: Path
    meta_dir: Path
    entries_file: Path
    lakefile: Path
    audit_file: Path
    toolchain: str | None

    @property
    def rel(self) -> str:
        return rel_to_repo(self.path)

    @property
    def has_lock(self) -> bool:
        return (self.path / "pack-meta.lock.json").is_file()


_TOML_NAME_RE = re.compile(r'(?m)^\s*name\s*=\s*"([^"]+)"')
_TOML_SECTION_RE = re.compile(r"(?m)^\s*\[")


def read_lakefile_package(lakefile: Path) -> str:
    text = read_text(lakefile)
    head = _TOML_SECTION_RE.split(text, maxsplit=1)[0]
    match = _TOML_NAME_RE.search(head)
    if not match:
        raise PackConfigError(f"{lakefile.name} 中找不到顶层 `name = \"...\"`")
    return match.group(1)


def load_pack_config(pack_dir: Path | str) -> PackConfig:
    path = Path(pack_dir)
    if not path.is_absolute():
        candidate = (REPO_ROOT / path).resolve()
        path = candidate if candidate.is_dir() else (Path.cwd() / path).resolve()
    else:
        path = path.resolve()
    if not path.is_dir():
        raise PackConfigError(f"包目录不存在：{path}")
    lakefile = path / "lakefile.toml"
    if not lakefile.is_file():
        raise PackConfigError(f"缺少 lakefile.toml（不是定理包目录）：{path}")
    package = read_lakefile_package(lakefile)
    entry_file = path / f"{package}.lean"
    if not entry_file.is_file():
        raise PackConfigError(f"缺少包入口 `{package}.lean`：{path}")
    toolchain: str | None = None
    toolchain_file = path / "lean-toolchain"
    if toolchain_file.is_file():
        toolchain = read_text(toolchain_file).strip()
    meta_dir = path / package
    return PackConfig(
        path=path,
        package=package,
        entry_file=entry_file,
        meta_dir=meta_dir,
        entries_file=meta_dir / "Pack.lean",
        lakefile=lakefile,
        audit_file=path / "Audit.lean",
        toolchain=toolchain,
    )


def discover_all_packs() -> tuple[list[Path], list[dict[str, str]]]:
    """发现所有定理包目录；返回 (存在的包, 跳过的目录及原因)。"""
    found: list[Path] = []
    skipped: list[dict[str, str]] = []

    def consider(path: Path, group: str) -> None:
        if not path.exists():
            skipped.append({"path": rel_to_repo(path), "reason": f"{group} 目录不存在"})
            return
        if not path.is_dir():
            return
        if not (path / "lakefile.toml").is_file():
            skipped.append(
                {
                    "path": rel_to_repo(path),
                    "reason": "没有 lakefile.toml（尚未建包）",
                }
            )
            return
        found.append(path)

    consider(PACKS_ROOT / "core", "packs/core")
    for group in ("theory", "adapters", "scenarios"):
        base = PACKS_ROOT / group
        if not base.is_dir():
            skipped.append(
                {"path": rel_to_repo(base), "reason": f"packs/{group} 目录不存在"}
            )
            continue
        children = sorted(
            child for child in base.iterdir() if child.is_dir() and not child.name.startswith(".")
        )
        if not children:
            skipped.append(
                {"path": rel_to_repo(base), "reason": f"packs/{group} 下暂无包"}
            )
        for child in children:
            consider(child, f"packs/{group}")
    # 去重并保持顺序
    unique: list[Path] = []
    seen: set[Path] = set()
    for path in found:
        resolved = path.resolve()
        if resolved in seen:
            continue
        seen.add(resolved)
        unique.append(path)
    return unique, skipped


# ---------------------------------------------------------------------------
# Lean 临时文件（#check / #dump_sig）
# ---------------------------------------------------------------------------


def _render_header(imports: Sequence[str]) -> list[str]:
    seen: set[str] = set()
    ordered: list[str] = []
    for module in imports:
        if module and module not in seen:
            seen.add(module)
            ordered.append(module)
    lines = [f"import {module}" for module in ordered]
    lines.append("import Lean")
    lines.append("")
    return lines


def render_check_file(
    imports: Sequence[str],
    check_names: Sequence[str],
    dump_names: Sequence[str] = (),
) -> str:
    """生成 `_PackCheck.lean`：import 包入口、定义 #dump_sig、逐名 #check。"""
    lines = _render_header(imports)
    lines.extend(DUMP_SIG_ELAB.splitlines())
    lines.append("")
    lines.append("-- 由 packs/scripts/check_packs.py 生成，运行结束后自动删除；请勿手改。")
    for name in check_names:
        lines.append(f"#check {name}")
    for name in dump_names:
        lines.append(f"#dump_sig {name}")
    return "\n".join(lines) + "\n"


def render_meta_file(imports: Sequence[str], names: Sequence[str]) -> str:
    """生成 `_PackMeta.lean`：import 包入口、定义 #dump_sig、逐名输出签名+公理。"""
    lines = _render_header(imports)
    lines.extend(DUMP_SIG_ELAB.splitlines())
    lines.append("")
    lines.append("-- 由 packs/scripts/gen_pack_lock.py 生成，运行结束后自动删除；请勿手改。")
    for name in names:
        lines.append(f"#dump_sig {name}")
    return "\n".join(lines) + "\n"


def write_temp_lean(pack_dir: Path, prefix: str, content: str) -> Path:
    if not prefix.startswith(TEMP_FILE_PREFIXES):
        raise PackError(f"临时文件必须以 {TEMP_FILE_PREFIXES} 开头：{prefix}")
    path = pack_dir / f"{prefix}.lean"
    write_text(path, content)
    return path


def remove_temp_file(path: Path | None) -> None:
    if path is None:
        return
    try:
        path.unlink()
    except FileNotFoundError:
        pass


def leftover_temp_files(pack_dir: Path) -> list[Path]:
    leftovers: list[Path] = []
    for prefix in TEMP_FILE_PREFIXES:
        path = pack_dir / f"{prefix}.lean"
        if path.exists():
            leftovers.append(path)
    return leftovers


def module_imports_for(cfg: PackConfig) -> list[str]:
    """返回 `_PackCheck` / `_PackMeta` 应 import 的模块列表。

    规则：包入口模块 + 包内其它模块（排除 Audit.lean，它是 #print axioms 清单，
    import 它只会产生噪音输出）。导入全部模块可保证包内任意声明的名字可见。
    """
    modules: list[str] = [cfg.package]
    for path in iter_lean_files(cfg.path):
        module = module_name(cfg.path, path)
        if module is None:
            continue
        # Audit/*.lean 是 #print axioms 清单，import 它只会污染 #check 输出
        if module == "Audit" or module.endswith(".Audit"):
            continue
        modules.append(module)
    # 去重并保持顺序
    unique: list[str] = []
    for module in modules:
        if module not in unique:
            unique.append(module)
    return unique


# ---------------------------------------------------------------------------
# Lean 输出解析
# ---------------------------------------------------------------------------


def _logical_lines(output: str) -> list[str]:
    """把 Lean 的折行输出拼成逻辑行（续行以空格开头）。"""
    logical: list[str] = []
    buffer = ""
    for line in output.splitlines():
        if not line.strip():
            continue
        if line.startswith((" ", "\t")):
            buffer += " " + line.strip()
        else:
            if buffer:
                logical.append(buffer)
            buffer = line
    if buffer:
        logical.append(buffer)
    return logical


@dataclass
class CheckOutput:
    """解析 `_PackCheck.lean` 的输出。"""

    records: dict[str, str] = field(default_factory=dict)  # 名字 -> #check 签名
    dumps: dict[str, str] = field(default_factory=dict)  # 名字 -> 完整类型
    axioms: dict[str, list[str]] = field(default_factory=dict)
    diagnostics: list[str] = field(default_factory=list)

    def has_error_diagnostics(self) -> bool:
        return any(": error:" in item for item in self.diagnostics)


def parse_check_output(output: str) -> CheckOutput:
    parsed = CheckOutput()
    for line in _logical_lines(output):
        if DIAGNOSTIC_RE.match(line):
            parsed.diagnostics.append(line)
            continue
        if line.startswith("SIG\t"):
            parts = line.split("\t")
            if len(parts) >= 5:
                name, type_text, axioms_text = parts[1], parts[2], parts[4]
                parsed.dumps[name] = normalize_ws(type_text)
                parsed.axioms[name] = [
                    part.strip() for part in axioms_text.split(",") if part.strip()
                ]
            else:
                parsed.diagnostics.append(f"无法解析 #dump_sig 输出：{line}")
            continue
        # #check 输出：首 token 为名字，其余为签名
        head, sep, rest = line.partition(" ")
        name = head[:-1] if head.endswith(":") else head
        signature = rest if sep else ""
        if head.endswith(":") and not sep:
            name, signature = head[:-1], ""
        parsed.records[name] = normalize_ws(signature)
    return parsed


def parse_meta_output(output: str) -> tuple[dict[str, str], dict[str, list[str]]]:
    """解析 `_PackMeta.lean` 输出：返回 (类型映射, 公理映射)。"""
    parsed = parse_check_output(output)
    return parsed.dumps, parsed.axioms


@dataclass
class AuditOutput:
    axioms: dict[str, list[str]] = field(default_factory=dict)
    diagnostics: list[str] = field(default_factory=list)
    unparsed: list[str] = field(default_factory=list)


def parse_audit_output(output: str) -> AuditOutput:
    parsed = AuditOutput()
    for line in _logical_lines(output):
        if DIAGNOSTIC_RE.match(line):
            parsed.diagnostics.append(line)
            continue
        text = line.strip()
        match = AXIOM_LINE_RE.match(text)
        if not match:
            parsed.unparsed.append(text)
            continue
        name = match.group("name")
        if match.group("none") is not None:
            parsed.axioms[name] = []
        else:
            parsed.axioms[name] = [
                part.strip()
                for part in (match.group("axioms") or "").split(",")
                if part.strip()
            ]
    return parsed


def parse_audit_targets(audit_text: str) -> list[str]:
    """解析 Audit.lean 中 `#print axioms <name>` 的目标名。"""
    return [match.group(1) for match in _AUDIT_PRINT_RE.finditer(audit_text)]


_AUDIT_PRINT_RE = re.compile(r"^\s*#print\s+axioms\s+([A-Za-z_][\w.']*)", re.MULTILINE)


def disallowed_axioms(axioms: Iterable[str]) -> list[str]:
    return [axiom for axiom in axioms if axiom not in ALLOWED_AXIOMS]


def normalize_ws(text: str) -> str:
    return re.sub(r"\s+", " ", text).strip()


def is_lean_name(name: str) -> bool:
    return bool(LEAN_NAME_RE.match(name))


# ---------------------------------------------------------------------------
# 源文件哈希 / 锁文件工具
# ---------------------------------------------------------------------------


def hash_sources(pack_dir: Path) -> dict[str, str]:
    """包内源文件相对路径 -> sha256（用于 lock 漂移检测）。"""
    hashes: dict[str, str] = {}
    for path in iter_files(pack_dir):
        rel = path.relative_to(pack_dir).as_posix()
        if rel == LOCK_NAME:
            continue
        hashes[rel] = sha256_bytes(path.read_bytes())
    return dict(sorted(hashes.items()))


LOCK_NAME = "pack-meta.lock.json"


def load_lock(pack_dir: Path) -> dict[str, Any] | None:
    path = pack_dir / LOCK_NAME
    if not path.is_file():
        return None
    try:
        data = json.loads(read_text(path))
    except json.JSONDecodeError as exc:
        raise PackConfigError(f"{LOCK_NAME} 不是合法 JSON：{exc}") from exc
    if not isinstance(data, dict):
        raise PackConfigError(f"{LOCK_NAME} 顶层必须是对象")
    return data


def write_lock(pack_dir: Path, lock: dict[str, Any]) -> Path:
    path = pack_dir / LOCK_NAME
    write_text(path, json.dumps(lock, ensure_ascii=False, indent=2) + "\n")
    return path


def canonical_json(value: Any) -> str:
    return json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(",", ":"))


def build_lock(
    cfg: PackConfig,
    pack_meta: dict[str, Any],
    entries: Sequence[dict[str, Any]],
    theorems: dict[str, dict[str, Any]],
    sources: dict[str, str],
) -> dict[str, Any]:
    """组装 pack-meta.lock.json（键顺序固定、内容确定性）。"""
    return {
        "schemaVersion": "1.0",
        "tool": "packs/scripts/gen_pack_lock.py",
        "toolchain": cfg.toolchain or "unknown",
        "pack": {
            "id": pack_meta.get("id", ""),
            "title": pack_meta.get("title", ""),
            "version": pack_meta.get("version", ""),
            "formatVersion": pack_meta.get("formatVersion", ""),
        },
        "entries": list(entries),
        "theorems": dict(sorted(theorems.items())),
        "sources": dict(sorted(sources.items())),
        "generatedAt": now_iso(),
    }


def lock_without_timestamp(lock: dict[str, Any]) -> dict[str, Any]:
    return {key: value for key, value in lock.items() if key != "generatedAt"}


def diff_locks(expected: dict[str, Any], actual: dict[str, Any], limit: int = 12) -> list[str]:
    """返回人读的锁文件差异列表（expected = 重算值, actual = 磁盘值）。"""
    diffs: list[str] = []
    expected_core = lock_without_timestamp(expected)
    actual_core = lock_without_timestamp(actual)

    if expected_core.get("toolchain") != actual_core.get("toolchain"):
        diffs.append(
            f"toolchain 变化：lock={actual_core.get('toolchain')!r} "
            f"当前={expected_core.get('toolchain')!r}"
        )
    exp_pack = expected_core.get("pack") or {}
    act_pack = actual_core.get("pack") or {}
    for key in sorted(set(exp_pack) | set(act_pack)):
        if exp_pack.get(key) != act_pack.get(key):
            diffs.append(
                f"pack.{key} 变化：lock={act_pack.get(key)!r} 当前={exp_pack.get(key)!r}"
            )

    exp_entries = expected_core.get("entries") or []
    act_entries = actual_core.get("entries") or []
    if canonical_json(exp_entries) != canonical_json(act_entries):
        exp_map = {entry.get("id"): entry for entry in exp_entries if isinstance(entry, dict)}
        act_map = {entry.get("id"): entry for entry in act_entries if isinstance(entry, dict)}
        for entry_id in sorted(set(exp_map) | set(act_map)):
            if entry_id not in act_map:
                diffs.append(f"entry 新增：{entry_id}")
            elif entry_id not in exp_map:
                diffs.append(f"entry 已删除：{entry_id}")
            elif canonical_json(exp_map[entry_id]) != canonical_json(act_map[entry_id]):
                diffs.append(f"entry 元数据变化：{entry_id}")

    exp_theorems = expected_core.get("theorems") or {}
    act_theorems = actual_core.get("theorems") or {}
    for name in sorted(set(exp_theorems) | set(act_theorems)):
        if name not in act_theorems:
            diffs.append(f"定理新增：{name}")
        elif name not in exp_theorems:
            diffs.append(f"定理已删除：{name}")
        else:
            exp_item = exp_theorems[name] or {}
            act_item = act_theorems[name] or {}
            if canonical_json(exp_item) != canonical_json(act_item):
                diffs.append(f"定理签名/公理变化：{name}")

    exp_sources = expected_core.get("sources") or {}
    act_sources = actual_core.get("sources") or {}
    for rel in sorted(set(exp_sources) | set(act_sources)):
        if rel not in act_sources:
            diffs.append(f"源文件新增：{rel}")
        elif rel not in exp_sources:
            diffs.append(f"源文件已删除：{rel}")
        elif exp_sources[rel] != act_sources[rel]:
            diffs.append(f"源文件内容变化：{rel}")

    return diffs[:limit]


def print_json(payload: Any) -> None:
    print(json.dumps(payload, ensure_ascii=False, indent=2))