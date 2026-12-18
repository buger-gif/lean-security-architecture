#!/usr/bin/env bash
# Repository self-check for the lean-security-architecture skill package.
#
# Usage:
#   ./scripts/check.sh [--lean|--no-lean] [--full] [--json] [--case <dir>] [--require-terms]
#
#   (no arguments)  repository self-check:
#                     protected-file snapshot -> validate_skill.py ->
#                     pack catalog (gen_pack_catalog.py) ->
#                     absolute-path/secret scan -> report_metrics.py --budget
#                     (决策报告注意力预算：模板 + examples) ->
#                     gen_axiom_audit.py --check
#                     (静态扫描 + 解析式公理白名单 + statements.lock) ->
#                     example/case Lean audits (gen --check --dir) ->
#                     lake build -> lake env lean Audit.lean ->
#                     packs: check_packs.py --all ->
#                     protected-file integrity re-check
#   --no-lean       skip the Lean build; the axiom audit runs in --static-only
#                   mode (still scans sources, checks Audit.lean and the
#                   statements.lock name set), and the theorem packs are
#                   checked with check_packs.py --static-only (toolchain,
#                   forbidden-construct scan, P1/P2 structure, no lake needed)
#   --lean          force the Lean steps (the default); kept as an explicit
#                   alias for scripts that pass a mode flag
#   --full          additionally run tests/run_negative.py,
#                   tests/run_security_tests.py, tests/run_report_delivery_tests.py
#                   and coverage.py --check
#   --json          one machine-readable JSON line per step on stdout
#   --case <dir>    validate one case directory via scripts/check_case.py and
#                   exit with its status code (repository checks are skipped);
#                   if the case has lean/Proof.lean, the case's Lean project is
#                   also statically scanned and axiom-audited (--no-lean makes
#                   that static-only), and protected files are integrity-checked
#                   around the build
#   --require-terms fail closed when no custom term list is available
#                   (.sensitive-terms file or SENSITIVE_TERMS env var); release
#                   gates should use it, ordinary CI runs do not need it
#
# Lean 解析：不再要求 elan shim 在 PATH 上可用。scripts/lean_env.py 会先读
# lean-toolchain，再直接使用 $HOME/.elan/toolchains/<toolchain>/bin（实测
# shim 调 lean --version 会挂起，直连二进制 0.3s 返回）；也可显式指定
#   LAKE_BIN=/abs/toolchain/bin/lake 或 LEAN_TOOLCHAIN_BIN=/abs/toolchain/bin
# 解析失败会打印可操作的安装/指定路径提示，不会静默挂死。
#
# Exit codes: 0 = all checks passed, 1 = a check failed, 2 = usage or
# environment problem (invalid argument, python3/lean toolchain missing, bad regex).
#
# 构建期完整性：任何 Lean 构建（lake build / lake env lean / 脚本内的
# gen_axiom_audit.py --check）之前，对受保护文件做 SHA-256 快照；构建后复算，
# 不一致即失败。这可以抓住 `#eval IO.FS.writeFile` 之类在构建期篡改仓库
# （例如偷偷改 tests/run_negative.py）的供应链攻击；静态扫描阶段同时禁止
# #eval / IO. / unsafe 等构造出现在 Lean 源文件中。
# 快照范围：仓库模式 = `git ls-files` 的已跟踪文件 ∪ 未跟踪但未被忽略的新文件
# （排除 .git/.lake/__pycache__/dist/tmp/.audit 等）；--case 模式 = case 目录 +
# assets/ + scripts/。
#
# Compatible with macOS bash 3.2. Deliberately avoids `set -e`; problems are
# collected step by step so one failure still reports the remaining state.

set -uo pipefail

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd) || exit 2
REPO_ROOT=$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd) || exit 2
PYTHON=${PYTHON:-python3}

NO_LEAN=0
FULL=0
JSON=0
REQUIRE_TERMS=0
CASE_DIR=""
ENV_ERROR=0
FAILED_STEPS=""
SKIPPED_STEPS=""
TMP_DIR=""
PROTECTED_BEFORE=""
PROTECTED_AFTER=""
PROTECTED_SCOPE="repo"
PROTECTED_CASE_DIR=""
SNAPSHOT_ARMED=0

usage() {
  cat <<'USAGE'
Usage: ./scripts/check.sh [--lean|--no-lean] [--full] [--json] [--case <dir>] [--require-terms]

  --lean           force the Lean build (the default; explicit alias)
  --no-lean        skip the Lean build (axiom audit and theorem-pack checks run
                   in --static-only mode)
  --full           also run negative tests, security tests and the coverage check
  --json           emit one JSON object per step on stdout
  --case <dir>     run scripts/check_case.py for one case, keep its exit code
  --require-terms  fail closed when no custom term list is configured
  -h, --help       show this help

Exit codes: 0 = passed, 1 = check failed, 2 = usage/environment error.
USAGE
}

die_usage() {
  printf 'error: %s\n\n' "$1" >&2
  usage >&2
  exit 2
}

die_env() {
  printf 'error: %s\n' "$1" >&2
  exit 2
}

while [ $# -gt 0 ]; do
  case "$1" in
    --no-lean) NO_LEAN=1 ;;
    --lean) NO_LEAN=0 ;;
    --full) FULL=1 ;;
    --json) JSON=1 ;;
    --require-terms) REQUIRE_TERMS=1 ;;
    --case)
      [ $# -ge 2 ] || die_usage '--case requires a directory argument'
      CASE_DIR=$2
      shift
      ;;
    --case=*)
      CASE_DIR=${1#--case=}
      [ -n "$CASE_DIR" ] || die_usage '--case requires a directory argument'
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    --)
      shift
      [ $# -eq 0 ] || die_usage "unexpected argument: $1"
      ;;
    -*)
      die_usage "unknown option: $1"
      ;;
    *)
      die_usage "unexpected argument: $1"
      ;;
  esac
  shift
done

if ! command -v "$PYTHON" >/dev/null 2>&1; then
  die_env "'$PYTHON' not found; install Python 3 to run the check scripts."
fi

TMP_DIR=$(mktemp -d "${TMPDIR:-/tmp}/lean-security-check.XXXXXX") || die_env 'cannot create a temporary directory'
trap 'rm -rf "$TMP_DIR"' EXIT INT TERM HUP
PROTECTED_BEFORE="$TMP_DIR/protected-before.txt"
PROTECTED_AFTER="$TMP_DIR/protected-after.txt"

# Lean 工具链解析（不依赖 elan shim）。--no-lean 时不解析，避免无 Lean 的
# 文档/脚本改动被环境卡住；--case 模式在解析失败时降级为静态审计并给出警告，
# 仓库自检则维持 exit 2（要跳过请显式 --no-lean）。
# 保留调用方已导出的 LAKE_BIN / LEAN_TOOLCHAIN_BIN（CI 或手工 pin 时不能丢），
# 解析成功后由 lean_env.py 的结果覆盖。
LAKE_BIN=${LAKE_BIN:-}
LEAN_TOOLCHAIN_BIN=${LEAN_TOOLCHAIN_BIN:-}
LEAN_ENV_LOG="$TMP_DIR/lean-env.err"
if [ "$NO_LEAN" -eq 0 ]; then
  if LEAN_SHELL=$( "$PYTHON" "$REPO_ROOT/scripts/lean_env.py" \
        --request-dir "$REPO_ROOT/assets/lean" --shell 2>"$LEAN_ENV_LOG" ); then
    eval "$LEAN_SHELL"
    export LAKE_BIN LEAN_TOOLCHAIN_BIN
  fi
  # 显式 pin 了错误路径时立刻失败：不要带着一个不可执行的 LAKE_BIN 去跑
  # 后面的步骤（Python 脚本会以 exit 2 报环境错误，信息反而更绕）。
  if [ -n "$LAKE_BIN" ] && [ ! -x "$LAKE_BIN" ]; then
    [ -s "$LEAN_ENV_LOG" ] && cat "$LEAN_ENV_LOG" >&2
    printf 'error: LAKE_BIN is set but not executable: %s\n' "$LAKE_BIN" >&2
    printf 'unset it to let scripts/lean_env.py auto-detect, or point it at <toolchain>/bin/lake.\n' >&2
    exit 2
  fi
fi

LEAN_BUILD_TIMEOUT=${LEAN_BUILD_TIMEOUT:-1800}
LEAN_AUDIT_TIMEOUT=${LEAN_AUDIT_TIMEOUT:-900}
export LEAN_BUILD_TIMEOUT LEAN_AUDIT_TIMEOUT

# 跨平台超时包装：优先 GNU timeout/gtimeout，缺失时退化为直接执行（脚本已在
# 解析阶段用带超时的探测避免 shim 挂死）。
_run_timed() {
  local limit=$1
  shift
  if command -v timeout >/dev/null 2>&1; then
    timeout "$limit" "$@"
  elif command -v gtimeout >/dev/null 2>&1; then
    gtimeout "$limit" "$@"
  else
    "$@"
  fi
}

_json_escape() {
  # Escape a string for inclusion in a JSON document using python3.
  "$PYTHON" -c 'import json,sys; sys.stdout.write(json.dumps(sys.argv[1], ensure_ascii=False))' "$1"
}

_emit_json() {
  # _emit_json <step> <ok 0/1> <exit code> <cmd> <skipped 0/1>
  "$PYTHON" - "$@" <<'PY'
import json
import sys

step, ok, exit_code, cmd, skipped = sys.argv[1:6]
print(json.dumps(
    {"step": step, "ok": ok == "1", "exit": int(exit_code),
     "cmd": cmd, "skipped": skipped == "1"},
    ensure_ascii=False,
))
PY
}

note() {
  # Notes never pollute --json stdout.
  if [ "$JSON" -eq 1 ]; then
    printf '%s\n' "$1" >&2
  else
    printf '%s\n' "$1"
  fi
}

# --------------------------------------------------------------------------- #
# protected-file snapshot（构建期完整性）
# --------------------------------------------------------------------------- #
_snapshot_write() {
  # _snapshot_write <output-file>
  # 按 PROTECTED_SCOPE（repo|case）计算受保护文件的 SHA-256 清单。
  "$PYTHON" - "$REPO_ROOT" "$1" "$PROTECTED_SCOPE" "$PROTECTED_CASE_DIR" <<'PY'
import hashlib
import subprocess
import sys
from pathlib import Path

repo = Path(sys.argv[1]).resolve()
out = Path(sys.argv[2])
scope = sys.argv[3]
case_arg = sys.argv[4]

EXCLUDE_DIRS = {
    ".git", ".lake", "__pycache__", "dist", "tmp", ".audit",
    ".venv", "node_modules",
}
EXCLUDE_SUFFIXES = {".pyc", ".pyo", ".olean", ".ilean", ".zip", ".log"}


def excluded(rel: Path) -> bool:
    return bool(set(rel.parts) & EXCLUDE_DIRS) or rel.suffix in EXCLUDE_SUFFIXES


def display(path: Path) -> str:
    resolved = path.resolve()
    try:
        return resolved.relative_to(repo).as_posix()
    except ValueError:
        return resolved.as_posix()


def walk(root: Path) -> list[Path]:
    files: list[Path] = []
    if not root.is_dir():
        return files
    for path in root.rglob("*"):
        if not path.is_file():
            continue
        try:
            rel = path.relative_to(repo)
        except ValueError:
            rel = None
        if rel is not None and excluded(rel):
            continue
        if rel is None and path.name in {".DS_Store"}:
            continue
        files.append(path)
    return files


def git_listed() -> list[Path] | None:
    entries: list[Path] = []
    commands = (
        ["git", "-C", str(repo), "ls-files", "-z"],
        # 未跟踪但未被忽略的新文件在首次提交前同样受保护。
        ["git", "-C", str(repo), "ls-files", "-z", "--others", "--exclude-standard"],
    )
    for command in commands:
        try:
            proc = subprocess.run(command, capture_output=True)
        except OSError:
            return None
        if proc.returncode != 0:
            return None
        for item in proc.stdout.split(b"\0"):
            if not item:
                continue
            rel_text = item.decode("utf-8", "surrogateescape")
            rel = Path(rel_text)
            if excluded(rel):
                continue
            path = repo / rel
            if path.is_file():
                entries.append(path)
    return entries


if scope == "case":
    roots = []
    if case_arg:
        roots.append(Path(case_arg).resolve())
    roots.append(repo / "assets")
    roots.append(repo / "scripts")
    entries: list[Path] = []
    for root in roots:
        entries.extend(walk(root))
    entries = sorted({path.resolve() for path in entries})
else:
    entries = git_listed()
    if entries is None:
        entries = sorted(walk(repo))

lines: list[str] = []
for path in entries:
    try:
        digest = hashlib.sha256(path.read_bytes()).hexdigest()
    except OSError:
        digest = "<unreadable>"
    lines.append(f"{digest}  {display(path)}")
out.write_text("\n".join(sorted(lines)) + "\n", encoding="utf-8")
print(f"protected files: {len(lines)}")
PY
}

_snapshot_compare() {
  # _snapshot_compare <before> <after>
  "$PYTHON" - "$1" "$2" <<'PY'
import sys
from pathlib import Path


def load(path: str) -> dict[str, str]:
    entries: dict[str, str] = {}
    for line in Path(path).read_text(encoding="utf-8").splitlines():
        if not line.strip():
            continue
        digest, name = line.split("  ", 1)
        entries[name] = digest
    return entries


before_path, after_path = sys.argv[1], sys.argv[2]
before = load(before_path)
after = load(after_path)
changed = sorted(
    set(before) ^ set(after)
    | {name for name in before if name in after and before[name] != after[name]}
)
if changed:
    for name in changed:
        print(f"构建过程中受保护文件被修改：{name}", file=sys.stderr)
    print(
        "错误：Lean 构建期间受保护文件发生变化（可能被 #eval / IO 篡改）；"
        "拒绝继续。",
        file=sys.stderr,
    )
    sys.exit(1)
print(f"protected files unchanged: {len(before)}")
PY
}

# --------------------------------------------------------------------------- #
# individual checks
# --------------------------------------------------------------------------- #
_step_snapshot_before() {
  if _snapshot_write "$PROTECTED_BEFORE"; then
    SNAPSHOT_ARMED=1
    return 0
  fi
  return 1
}

_step_integrity_verify() {
  if [ "$SNAPSHOT_ARMED" -ne 1 ]; then
    printf 'error: 构建前快照缺失，无法校验构建完整性\n' >&2
    return 2
  fi
  _snapshot_write "$PROTECTED_AFTER" || return 1
  _snapshot_compare "$PROTECTED_BEFORE" "$PROTECTED_AFTER"
}

_step_validate_skill() {
  ( cd "$REPO_ROOT" && "$PYTHON" scripts/validate_skill.py )
}

# 定理包目录的条目表由 pack lock 生成；这里校验目录没有手改漂移。
_step_catalog() {
  ( cd "$REPO_ROOT" && "$PYTHON" scripts/gen_pack_catalog.py )
}

# 报告页与模板的静态一致性：render --check 抓 stale，check_report_html 抓
# 「表格容器不横向滚动」「打印隐藏浏览控件」「首屏没有结论/对比」等新模板
# 结构性回归（tidy -q -e 对中文 UTF-8 有假阳性，不在这里当验收）。
_step_report_html() {
  ( cd "$REPO_ROOT" && "$PYTHON" scripts/render_case_report.py --check ) &&
    ( cd "$REPO_ROOT" && "$PYTHON" scripts/check_report_html.py --self-test )
}

# 对话级方案（不建 case 的“出个方案”）的选型契约：≥3 候选含 O0、硬约束、
# 矩阵、推荐+落选理由、翻转条件、残余风险。--self-test 防守卫腐烂。
_step_proposal() {
  ( cd "$REPO_ROOT" && "$PYTHON" scripts/check_proposal.py --self-test )
}

# 正面/反面快照：fixture 头声明期望，失败原因也必须对得上，防止
# “因为别的原因失败也算通过”。
_step_proposal_fixtures() {
  ( cd "$REPO_ROOT" && "$PYTHON" tests/run_proposal_tests.py )
}

# 人话先行硬门：正文开头必须有「先看这一页（人话版）」六块（产品需求/威胁/
# 硬约束红线/成立前提/各选项人话版/推荐结论与强度边界），模板缺项要能拦下。
_step_first_look() {
  ( cd "$REPO_ROOT" && "$PYTHON" scripts/first_look.py --self-test )
}

_step_axiom_audit() {
  if [ "$NO_LEAN" -eq 1 ]; then
    ( cd "$REPO_ROOT" && "$PYTHON" scripts/gen_axiom_audit.py --check --static-only )
  else
    ( cd "$REPO_ROOT" && "$PYTHON" scripts/gen_axiom_audit.py --check )
  fi
}

# Audit every example/case Lean entry point (not just assets/lean): case
# projects have no statements.lock, so --dir runs the static scan + build +
# #print axioms whitelist without requiring a lock file.
_step_report_budgets() {
  # 决策报告的注意力预算（references/certificate-template.md“注意力预算”）：
  # 模板与 examples 的 decision.md / proof-certificate.md 必须可被机器验收。
  local files=() file
  for file in \
    assets/templates/case/decision.md \
    assets/templates/case/proof-certificate.md \
    assets/templates/light/decision.md; do
    [ -f "$REPO_ROOT/$file" ] && files[${#files[@]}]="$file"
  done
  for file in "$REPO_ROOT"/examples/*/decision.md "$REPO_ROOT"/examples/*/proof-certificate.md; do
    [ -f "$file" ] && files[${#files[@]}]="${file#"$REPO_ROOT"/}"
  done
  if [ "${#files[@]}" -eq 0 ]; then
    printf 'report_metrics: no decision/certificate reports found (skipped)\n'
    return 0
  fi
  ( cd "$REPO_ROOT" && "$PYTHON" scripts/report_metrics.py --budget "${files[@]}" )
}

_step_example_audits() {
  local dir rc=0
  for dir in "$REPO_ROOT"/examples/*/lean "$REPO_ROOT"/cases/*/lean; do
    [ -d "$dir" ] || continue
    if [ "$NO_LEAN" -eq 1 ]; then
      "$PYTHON" scripts/gen_axiom_audit.py --check --static-only --dir "$dir" || rc=1
    else
      "$PYTHON" scripts/gen_axiom_audit.py --check --dir "$dir" || rc=1
    fi
  done
  return "$rc"
}

_step_negative() {
  ( cd "$REPO_ROOT" && "$PYTHON" tests/run_negative.py )
}

_step_security_tests() {
  ( cd "$REPO_ROOT" && "$PYTHON" tests/run_security_tests.py )
}

# 默认自动交付回归：临时 case 副本上验证缺 HTML 自动生成、过期自动刷新、
# 渲染失败则 --case 直接失败，防止流程退回“收尾问一句要不要”。
_step_report_delivery_tests() {
  ( cd "$REPO_ROOT" && "$PYTHON" tests/run_report_delivery_tests.py )
}

_step_coverage() {
  ( cd "$REPO_ROOT" && "$PYTHON" scripts/coverage.py --check )
}

_step_lean_build() {
  ( cd "$REPO_ROOT/assets/lean" && _run_timed "$LEAN_BUILD_TIMEOUT" "$LAKE_BIN" build )
}

_step_lean_audit() {
  ( cd "$REPO_ROOT/assets/lean" && _run_timed "$LEAN_AUDIT_TIMEOUT" "$LAKE_BIN" env lean Audit.lean )
}

_step_packs() {
  ( cd "$REPO_ROOT" && "$PYTHON" packs/scripts/check_packs.py --all )
}

_step_packs_nolean() {
  ( cd "$REPO_ROOT" && "$PYTHON" packs/scripts/check_packs.py --all --static-only )
}

# The template is a pack too: it must pass its own checker, otherwise every
# pack scaffolded from it starts red.
_step_template_pack() {
  local extra="${1:-}"
  ( cd "$REPO_ROOT" && "$PYTHON" packs/scripts/check_packs.py \
      --pack assets/templates/lean-theorem-pack $extra )
}

_step_path_scan() {
  # Default patterns: absolute personal paths, private-key headers, AWS key ids.
  # Extra terms come from .sensitive-terms (untrusted/no false positives when
  # absent) or the SENSITIVE_TERMS environment variable.
  (
    cd "$REPO_ROOT" || exit 1
    file_list="$TMP_DIR/files.txt"
    find . -type f \
      ! -path './.git/*' \
      ! -path '*/.git/*' \
      ! -path './.lake/*' \
      ! -path '*/.lake/*' \
      ! -path './dist/*' \
      ! -path './cases/*' \
      ! -path './tmp/*' \
      ! -path '*/__pycache__/*' \
      ! -path './.audit/*' \
      ! -name '*.pyc' \
      ! -name '*.pyo' \
      ! -name '*.olean' \
      ! -name '*.ilean' \
      ! -name '*.trace' \
      ! -name '*.zip' \
      ! -name '.DS_Store' \
      ! -name '.sensitive-terms' \
      > "$file_list" || exit 1

    abs_pattern='/Users/[A-Za-z0-9_][A-Za-z0-9_.-]*|/home/[A-Za-z0-9_][A-Za-z0-9_.-]*|/root/[A-Za-z0-9_][A-Za-z0-9_.-]*|C:\\Users\\[A-Za-z]|-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----|AKIA[0-9A-Z]{16}|ASIA[0-9A-Z]{16}|gh[pousr]_[A-Za-z0-9]{36}|github_pat_[A-Za-z0-9_]{22,255}|xox[baprs]-[A-Za-z0-9-]{10,}'

    term_args=()
    if [ -f .sensitive-terms ]; then
      while IFS= read -r term || [ -n "$term" ]; do
        term=$(printf '%s' "$term" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')
        case "$term" in
          ''|\#*) term='' ;;
        esac
        if [ -n "$term" ]; then
          printf '' | grep -E -q -- "$term" >/dev/null 2>&1
          term_rc=$?
          if [ "$term_rc" -ge 2 ]; then
            printf 'error: invalid regular expression in .sensitive-terms: %s\n' "$term" >&2
            exit 2
          fi
          term_args[${#term_args[@]}]=-e
          term_args[${#term_args[@]}]="$term"
        fi
        term=''
      done < .sensitive-terms
    fi

    if [ -n "${SENSITIVE_TERMS:-}" ]; then
      while IFS= read -r term || [ -n "$term" ]; do
        term=$(printf '%s' "$term" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')
        if [ -n "$term" ]; then
          printf '' | grep -E -q -- "$term" >/dev/null 2>&1
          term_rc=$?
          if [ "$term_rc" -ge 2 ]; then
            printf 'error: invalid regular expression in SENSITIVE_TERMS: %s\n' "$term" >&2
            exit 2
          fi
          term_args[${#term_args[@]}]=-e
          term_args[${#term_args[@]}]="$term"
        fi
        term=''
      done <<EOF
$(printf '%s' "$SENSITIVE_TERMS" | tr ',' '\n')
EOF
    fi

    hits=0
    while IFS= read -r file; do
      [ -f "$file" ] || continue
      # Never scan the files that define the detection patterns themselves.
      case "$file" in
        ./scripts/check.sh|./scripts/validate_skill.py) continue ;;
      esac
      # Scan every file as-is: fenced code blocks and inline code are real
      # content and must be checked too. Binary files are skipped by grep -I.
      grep -Iq . -- "$file" 2>/dev/null || continue
      matches=$(grep -nE -- "$abs_pattern" "$file" 2>/dev/null | awk -v f="$file" '{print f ":" $0}')
      if [ -n "$matches" ]; then
        printf '%s\n' "$matches"
        hits=1
      fi
      if [ ${#term_args[@]} -gt 0 ]; then
        matches=$(grep -nF "${term_args[@]}" -- "$file" 2>/dev/null | awk -v f="$file" '{print f ":" $0}')
        if [ -n "$matches" ]; then
          printf '%s\n' "$matches"
          hits=1
        fi
      fi
    done < "$file_list"

    if [ "$hits" -ne 0 ]; then
      printf 'sensitive/absolute-path scan failed (matches shown above)\n' >&2
      exit 1
    fi
    if [ ! -f .sensitive-terms ] && [ -z "${SENSITIVE_TERMS:-}" ]; then
      if [ "$REQUIRE_TERMS" -eq 1 ]; then
        printf 'error: --require-terms was given but neither .sensitive-terms nor SENSITIVE_TERMS provides custom terms\n' >&2
        exit 2
      fi
      printf 'warning: no custom term list configured; only the built-in secret and personal-path patterns were scanned.\n' >&2
      printf 'warning: release gates should run with a term list and --require-terms.\n' >&2
    fi
    exit 0
  )
}

# --------------------------------------------------------------------------- #
# step runner
# --------------------------------------------------------------------------- #
run_step() {
  # run_step <name> <display cmd> <function...>
  local step_name=$1
  local step_cmd=$2
  shift 2
  local step_log="$TMP_DIR/$step_name.log"
  local rc=0
  if [ "$JSON" -eq 1 ]; then
    "$@" >"$step_log" 2>&1
    rc=$?
    if [ "$rc" -ne 0 ]; then
      printf -- '--- %s output ---\n' "$step_name" >&2
      cat "$step_log" >&2
      printf -- '--- end %s output ---\n' "$step_name" >&2
    fi
    _emit_json "$step_name" "$([ "$rc" -eq 0 ] && printf 1 || printf 0)" "$rc" "$step_cmd" 0
  else
    printf '==> %s\n' "$step_cmd"
    "$@" >"$step_log" 2>&1
    rc=$?
    cat "$step_log"
  fi
  if [ "$rc" -ne 0 ]; then
    FAILED_STEPS="$FAILED_STEPS $step_name"
    if [ "$rc" -eq 2 ]; then
      ENV_ERROR=1
    fi
  fi
  return 0
}

skip_step() {
  # skip_step <name> <display cmd> <reason>
  local step_name=$1
  local step_cmd=$2
  local reason=$3
  if [ "$JSON" -eq 1 ]; then
    _emit_json "$step_name" 1 0 "$step_cmd" 1
  else
    printf '==> %s: skipped (%s)\n' "$step_name" "$reason"
  fi
  SKIPPED_STEPS="$SKIPPED_STEPS $step_name"
}

# --------------------------------------------------------------------------- #
# --case mode: delegate to check_case.py, add case-Lean axiom audit and keep
# the case's exit code
# --------------------------------------------------------------------------- #
if [ -n "$CASE_DIR" ]; then
  case_abs=$CASE_DIR
  case "$case_abs" in
    /*) ;;
    *) case_abs=$(pwd)/$case_abs ;;
  esac
  if [ ! -d "$case_abs" ]; then
    die_env "--case directory not found: $CASE_DIR"
  fi
  case_extra=""
  if [ "$NO_LEAN" -eq 1 ]; then
    case_extra=" --no-lean"
  fi
  case_cmd="$PYTHON scripts/check_case.py --case $case_abs$case_extra"
  case_rc=0
  case_audit_rc=0
  case_integrity_rc=0
  case_budget_rc=0
  case_lean=0
  if [ -d "$case_abs/lean" ] && [ -f "$case_abs/lean/Proof.lean" ]; then
    case_lean=1
  fi
  case_build=0
  if [ "$case_lean" -eq 1 ] && [ "$NO_LEAN" -eq 0 ] && [ -n "$LAKE_BIN" ]; then
    case_build=1
  fi
  if [ "$case_lean" -eq 1 ] && [ "$NO_LEAN" -eq 0 ] && [ -z "$LAKE_BIN" ]; then
    printf 'warning: Lean toolchain not found; the case Lean project will only be statically audited.\n' >&2
    [ -s "$LEAN_ENV_LOG" ] && cat "$LEAN_ENV_LOG" >&2
  fi
  case_audit_cmd="$PYTHON scripts/gen_axiom_audit.py --check --dir $case_abs/lean"
  case_log="$TMP_DIR/case.log"
  audit_log="$TMP_DIR/case-audit.log"
  PROTECTED_SCOPE="case"
  PROTECTED_CASE_DIR="$case_abs"
  if [ "$case_build" -eq 1 ]; then
    if ! _step_snapshot_before >"$TMP_DIR/case-snapshot.log" 2>&1; then
      cat "$TMP_DIR/case-snapshot.log" >&2
      printf 'error: 无法生成 case 构建前的受保护文件快照\n' >&2
      exit 2
    fi
  fi
  if [ "$case_lean" -eq 1 ]; then
    if [ "$case_build" -eq 1 ]; then
      ( cd "$REPO_ROOT" && "$PYTHON" scripts/gen_axiom_audit.py --check --dir "$case_abs/lean" ) >"$audit_log" 2>&1
      case_audit_rc=$?
    else
      ( cd "$REPO_ROOT" && "$PYTHON" scripts/gen_axiom_audit.py --check --static-only --dir "$case_abs/lean" ) >"$audit_log" 2>&1
      case_audit_rc=$?
    fi
  fi
  ( cd "$REPO_ROOT" && "$PYTHON" scripts/check_case.py --case "$case_abs"$case_extra ) >"$case_log" 2>&1
  case_rc=$?
  # G4 ⑪：case 的 decision.md / proof-certificate.md 必须过注意力预算
  # （check_case.py 不负责篇幅指标，这里显式补跑 report_metrics --budget）。
  case_reports=()
  [ -f "$case_abs/decision.md" ] && case_reports[${#case_reports[@]}]="$case_abs/decision.md"
  [ -f "$case_abs/proof-certificate.md" ] && case_reports[${#case_reports[@]}]="$case_abs/proof-certificate.md"
  if [ "${#case_reports[@]}" -gt 0 ]; then
    ( cd "$REPO_ROOT" && "$PYTHON" scripts/report_metrics.py --budget "${case_reports[@]}" ) \
      >"$TMP_DIR/case-reports.log" 2>&1
    case_budget_rc=$?
  fi
  if [ "$case_build" -eq 1 ]; then
    if ! _step_integrity_verify >"$TMP_DIR/case-integrity.log" 2>&1; then
      cat "$TMP_DIR/case-integrity.log" >&2
      case_integrity_rc=1
    fi
  fi
  # 结论定稿（check_case 通过）后默认生成 HTML，不再由操作者手选或收尾询问。
  # 渲染是受保护快照之后的纯派生动作：源文件/模板/脚本已先验完整性；每次运行
  # 都重新渲染（缺失自动创建，结论或 meta 改动后自动刷新过期产物），再验新鲜度
  # 并跑结构/人话先行严格校验。check_case 未通过说明结论尚未定稿，不产出交付页。
  case_html_rc=0
  case_render_rc=0
  case_html_cmd="$PYTHON scripts/render_case_report.py --case-dir $case_abs && $PYTHON scripts/check_report_html.py --case-dir $case_abs"
  if [ "$case_rc" -eq 0 ]; then
    ( cd "$REPO_ROOT" &&
        "$PYTHON" scripts/render_case_report.py --case-dir "$case_abs" &&
        "$PYTHON" scripts/render_case_report.py --check --case-dir "$case_abs" ) \
      >"$TMP_DIR/case-html.log" 2>&1
    case_render_rc=$?
    if [ "$case_render_rc" -eq 0 ]; then
      ( cd "$REPO_ROOT" && "$PYTHON" scripts/check_report_html.py --case-dir "$case_abs" ) \
        >>"$TMP_DIR/case-html.log" 2>&1
      case_html_rc=$?
    else
      case_html_rc=$case_render_rc
    fi
  fi
  final_rc=$case_rc
  if [ "$final_rc" -eq 0 ] && [ "$case_audit_rc" -ne 0 ]; then
    final_rc=1
  fi
  if [ "$final_rc" -eq 0 ] && [ "$case_integrity_rc" -ne 0 ]; then
    final_rc=1
  fi
  if [ "$final_rc" -eq 0 ] && [ "$case_budget_rc" -ne 0 ]; then
    final_rc=1
  fi
  if [ "$final_rc" -eq 0 ] && [ "$case_html_rc" -ne 0 ]; then
    final_rc=1
  fi
  if [ "$case_html_rc" -ne 0 ]; then
    printf -- '--- case report html output ---\n' >&2
    cat "$TMP_DIR/case-html.log" >&2
    printf -- '--- end case report html output ---\n' >&2
  fi
  if [ "$case_budget_rc" -ne 0 ]; then
    printf -- '--- case report budget output ---\n' >&2
    cat "$TMP_DIR/case-reports.log" >&2
    printf -- '--- end case report budget output ---\n' >&2
  fi
  if [ "$case_lean" -eq 1 ] && [ "$case_audit_rc" -ne 0 ]; then
    printf -- '--- case axiom audit output ---\n' >&2
    cat "$audit_log" >&2
    printf -- '--- end case axiom audit output ---\n' >&2
  fi
  if [ "$JSON" -eq 1 ]; then
    if [ "$case_rc" -ne 0 ]; then
      cat "$case_log" >&2
    fi
    if [ "$case_lean" -eq 1 ]; then
      _emit_json case_axiom_audit "$([ "$case_audit_rc" -eq 0 ] && printf 1 || printf 0)" "$case_audit_rc" "$case_audit_cmd" 0
      _emit_json case_integrity "$([ "$case_integrity_rc" -eq 0 ] && printf 1 || printf 0)" "$case_integrity_rc" "case protected-file integrity" 0
    fi
    _emit_json case_report_budget "$([ "$case_budget_rc" -eq 0 ] && printf 1 || printf 0)" "$case_budget_rc" "report_metrics --budget (case reports)" 0
    if [ "$case_rc" -eq 0 ]; then
      _emit_json case_report_html "$([ "$case_html_rc" -eq 0 ] && printf 1 || printf 0)" "$case_html_rc" "$case_html_cmd" 0
      _emit_json case_report_render "$([ "$case_render_rc" -eq 0 ] && printf 1 || printf 0)" "$case_render_rc" "render_case_report.py --case-dir (automatic)" 0
    fi
    _emit_json check_case "$([ "$case_rc" -eq 0 ] && printf 1 || printf 0)" "$case_rc" "$case_cmd" 0
    exit "$final_rc"
  fi
  cat "$case_log"
  exit "$final_rc"
fi

# --------------------------------------------------------------------------- #
# repository self-check
# --------------------------------------------------------------------------- #
if [ "$NO_LEAN" -eq 0 ] && [ -z "$LAKE_BIN" ]; then
  [ -s "$LEAN_ENV_LOG" ] && cat "$LEAN_ENV_LOG" >&2
  cat >&2 <<'HINT'
error: no usable Lean 4 toolchain was found, so the Lean build cannot run.

Options:
  1) install elan, then reload PATH:
       curl -sSf https://elan.lean-lang.org/elan-init.sh | sh -s -- -y
       source "$HOME/.elan/env"
  2) or pin the real toolchain binary directly (the elan shim can hang while it
     downloads/updates; the scripts prefer this absolute path anyway):
       export LEAN_TOOLCHAIN_BIN="$HOME/.elan/toolchains/<toolchain-name>/bin"
       export LAKE_BIN="$LEAN_TOOLCHAIN_BIN/lake"     # optional, same effect
  3) or skip the Lean steps while working on docs/scripts:
       ./scripts/check.sh --no-lean
HINT
  exit 2
fi

if [ "$NO_LEAN" -eq 1 ]; then
  skip_step snapshot_before "protected-file snapshot (before build)" "--no-lean"
else
  run_step snapshot_before "protected-file snapshot (before build)" _step_snapshot_before
fi

run_step validate_skill "python3 scripts/validate_skill.py" _step_validate_skill
run_step catalog "python3 scripts/gen_pack_catalog.py (catalog entries match pack locks)" _step_catalog
run_step paths "absolute-path/secret scan" _step_path_scan
run_step report_budgets "python3 scripts/report_metrics.py --budget (templates + examples)" _step_report_budgets
run_step report_html "render_case_report.py --check + check_report_html.py --self-test" _step_report_html
run_step first_look "first_look.py --self-test (人话先行硬门)" _step_first_look
run_step proposal "check_proposal.py --self-test (对话级选型契约)" _step_proposal
run_step proposal_fixtures "tests/run_proposal_tests.py (正面/反面样例快照)" _step_proposal_fixtures
if [ "$NO_LEAN" -eq 1 ]; then
  run_step axiom_audit "python3 scripts/gen_axiom_audit.py --check --static-only" _step_axiom_audit
else
  run_step axiom_audit "python3 scripts/gen_axiom_audit.py --check" _step_axiom_audit
fi
run_step example_audit "gen_axiom_audit.py --check --dir examples/*/lean cases/*/lean" _step_example_audits

if [ "$NO_LEAN" -eq 1 ]; then
  skip_step lean_build "lean_env.py + lake build" "--no-lean"
  skip_step lean_audit "lean_env.py + lake env lean Audit.lean" "--no-lean"
  run_step packs "packs: check_packs.py --all --static-only" _step_packs_nolean
  run_step template_pack "packs: template pack check (static)" _step_template_pack --static-only
  skip_step build_integrity "protected-file integrity re-check" "--no-lean"
else
  run_step lean_build "lean_env.py + \"$LAKE_BIN\" build (cd assets/lean)" _step_lean_build
  if [ -n "$FAILED_STEPS" ]; then
    case " $FAILED_STEPS " in
      *" lean_build "*) skip_step lean_audit "lean_env.py + lake env lean Audit.lean" "depends on lean_build" ;;
      *) run_step lean_audit "lean_env.py + \"$LAKE_BIN\" env lean Audit.lean (cd assets/lean)" _step_lean_audit ;;
    esac
  else
    run_step lean_audit "lean_env.py + \"$LAKE_BIN\" env lean Audit.lean (cd assets/lean)" _step_lean_audit
  fi
  run_step packs "packs: check_packs.py --all" _step_packs
  run_step template_pack "packs: template pack check" _step_template_pack
  run_step build_integrity "protected-file integrity re-check" _step_integrity_verify
fi

if [ "$FULL" -eq 1 ]; then
  run_step negative "python3 tests/run_negative.py" _step_negative
  run_step security_tests "python3 tests/run_security_tests.py" _step_security_tests
  run_step report_delivery_tests "python3 tests/run_report_delivery_tests.py (default auto HTML)" _step_report_delivery_tests
  run_step coverage "python3 scripts/coverage.py --check" _step_coverage
fi

if [ "$ENV_ERROR" -eq 1 ]; then
  printf 'FAILED: check.sh stopped on an environment/configuration error%s\n' "$FAILED_STEPS" >&2
  exit 2
fi

if [ -n "$FAILED_STEPS" ]; then
  printf 'FAILED: check.sh step(s) failed:%s\n' "$FAILED_STEPS" >&2
  if [ -n "$SKIPPED_STEPS" ]; then
    printf 'skipped:%s\n' "$SKIPPED_STEPS" >&2
  fi
  exit 1
fi

if [ "$JSON" -eq 1 ]; then
  printf 'OK: check.sh passed%s\n' "${SKIPPED_STEPS:+ (skipped:$SKIPPED_STEPS)}" >&2
else
  printf 'OK: check.sh passed%s\n' "${SKIPPED_STEPS:+ (skipped:$SKIPPED_STEPS)}"
fi
exit 0
