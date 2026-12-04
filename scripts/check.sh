#!/usr/bin/env bash
# Repository self-check for the lean-security-architecture skill package.
#
# Usage:
#   ./scripts/check.sh [--no-lean] [--full] [--json] [--case <dir>]
#
#   (no arguments)  repository self-check:
#                     validate_skill.py -> absolute-path/secret scan ->
#                     gen_axiom_audit.py --check -> lake build -> axiom audit
#   --no-lean       skip the Lean build and Audit.lean compilation
#   --full          additionally run tests/run_negative.py and coverage.py --check
#   --json          one machine-readable JSON line per step on stdout
#   --case <dir>    validate one case directory via scripts/check_case.py and
#                   exit with its status code (repository checks are skipped);
#                   combine with --no-lean to skip the case's lake build
#
# Exit codes: 0 = all checks passed, 1 = a check failed, 2 = usage or
# environment problem (invalid argument, python3/lake missing, bad regex).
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
CASE_DIR=""
ENV_ERROR=0
FAILED_STEPS=""
SKIPPED_STEPS=""
TMP_DIR=""

usage() {
  cat <<'USAGE'
Usage: ./scripts/check.sh [--no-lean] [--full] [--json] [--case <dir>]

  --no-lean       skip Lean build and axiom audit compilation
  --full          also run negative tests and the coverage check
  --json          emit one JSON object per step on stdout
  --case <dir>    run scripts/check_case.py for one case, keep its exit code
  -h, --help      show this help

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
    --full) FULL=1 ;;
    --json) JSON=1 ;;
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
# individual checks
# --------------------------------------------------------------------------- #
_step_validate_skill() {
  ( cd "$REPO_ROOT" && "$PYTHON" scripts/validate_skill.py )
}

_step_axiom_audit() {
  ( cd "$REPO_ROOT" && "$PYTHON" scripts/gen_axiom_audit.py --check )
}

_step_negative() {
  ( cd "$REPO_ROOT" && "$PYTHON" tests/run_negative.py )
}

_step_coverage() {
  ( cd "$REPO_ROOT" && "$PYTHON" scripts/coverage.py --check )
}

_step_lean_build() {
  ( cd "$REPO_ROOT/assets/lean" && lake build )
}

_step_lean_audit() {
  ( cd "$REPO_ROOT/assets/lean" && lake env lean Audit.lean )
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

    abs_pattern='/Users/[A-Za-z0-9_][A-Za-z0-9_.-]*|/home/[A-Za-z0-9_][A-Za-z0-9_.-]*|/root/[A-Za-z0-9_][A-Za-z0-9_.-]*|C:\\Users\\[A-Za-z]|-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----|AKIA[0-9A-Z]{16}|ASIA[0-9A-Z]{16}'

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
    sanitized="$TMP_DIR/md-sanitized.txt"
    while IFS= read -r file; do
      [ -f "$file" ] || continue
      # Never scan the files that define the detection patterns themselves.
      case "$file" in
        ./scripts/check.sh|./scripts/validate_skill.py) continue ;;
      esac
      grep -Iq . -- "$file" 2>/dev/null || continue
      scan_file=$file
      case "$file" in
        *.md)
          # Markdown examples/inline code are documentation, not leaked paths:
          # blank fenced blocks and inline code while keeping line numbers.
          awk 'BEGIN{fence=0}
               /^[[:space:]]*(```|~~~)/{fence=!fence; print ""; next}
               { if (fence) {print ""} else {gsub(/`[^`]*`/,""); print} }' "$file" > "$sanitized" || exit 1
          scan_file=$sanitized
          ;;
      esac
      matches=$(grep -nE -- "$abs_pattern" "$scan_file" 2>/dev/null | awk -v f="$file" '{print f ":" $0}')
      if [ -n "$matches" ]; then
        printf '%s\n' "$matches"
        hits=1
      fi
      if [ ${#term_args[@]} -gt 0 ]; then
        matches=$(grep -nF "${term_args[@]}" -- "$scan_file" 2>/dev/null | awk -v f="$file" '{print f ":" $0}')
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
      printf 'note: .sensitive-terms not found; only default absolute-path/private-key/AWS patterns were scanned\n'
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
# --case mode: delegate to check_case.py and keep its exit code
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
  if [ "$JSON" -eq 1 ]; then
    "$PYTHON" scripts/check_case.py --case "$case_abs"$case_extra >"$TMP_DIR/case.log" 2>&1
    case_rc=$?
    if [ "$case_rc" -ne 0 ]; then
      cat "$TMP_DIR/case.log" >&2
    fi
    _emit_json check_case "$([ "$case_rc" -eq 0 ] && printf 1 || printf 0)" "$case_rc" "$case_cmd" 0
    exit "$case_rc"
  fi
  ( cd "$REPO_ROOT" && "$PYTHON" scripts/check_case.py --case "$case_abs"$case_extra )
  exit $?
fi

# --------------------------------------------------------------------------- #
# repository self-check
# --------------------------------------------------------------------------- #
if [ "$NO_LEAN" -eq 0 ] && ! command -v lake >/dev/null 2>&1; then
  cat >&2 <<'HINT'
error: 'lake' was not found on PATH, so the Lean build cannot run.

Install Lean 4 with elan:

  curl https://raw.githubusercontent.com/leanprover/elan/master/elan-init.sh -sSf | sh
  source "$HOME/.elan/env"

Then rerun ./scripts/check.sh, or use ./scripts/check.sh --no-lean to skip
the Lean steps while working on documentation/scripts only.
HINT
  exit 2
fi

run_step validate_skill "python3 scripts/validate_skill.py" _step_validate_skill
run_step paths "absolute-path/secret scan" _step_path_scan
run_step axiom_audit "python3 scripts/gen_axiom_audit.py --check" _step_axiom_audit

if [ "$NO_LEAN" -eq 1 ]; then
  skip_step lean_build "cd assets/lean && lake build" "--no-lean"
  skip_step lean_audit "cd assets/lean && lake env lean Audit.lean" "--no-lean"
else
  run_step lean_build "cd assets/lean && lake build" _step_lean_build
  if [ -n "$FAILED_STEPS" ]; then
    case " $FAILED_STEPS " in
      *" lean_build "*) skip_step lean_audit "cd assets/lean && lake env lean Audit.lean" "depends on lean_build" ;;
      *) run_step lean_audit "cd assets/lean && lake env lean Audit.lean" _step_lean_audit ;;
    esac
  else
    run_step lean_audit "cd assets/lean && lake env lean Audit.lean" _step_lean_audit
  fi
fi

if [ "$FULL" -eq 1 ]; then
  run_step negative "python3 tests/run_negative.py" _step_negative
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