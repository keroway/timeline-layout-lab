#!/usr/bin/env bash
# Claude Code Stop hook: turn-end validation for changed areas only.
# agent-assets/templates/post-stop-check.sh の共通部（stop_hook_active ガード・
# jq fallback・PROJECT_DIR 解決・差分収集）をそのままコピーし、検証コマンドだけを
# このリポジトリの CI（.github/workflows/ci.yml / `just check`）に合わせている。
#
# 失敗時は exit 2。ツール不在など「検証できない」場合も silent-pass しない。

set -u

INPUT="$(cat || true)"

if command -v jq >/dev/null 2>&1; then
  STOP_HOOK_ACTIVE="$(printf '%s' "$INPUT" | jq -r '.stop_hook_active // false' 2>/dev/null || echo false)"
else
  COMPACT_INPUT="$(printf '%s' "$INPUT" | tr -d ' \t\n\r')"
  case "$COMPACT_INPUT" in
  *'"stop_hook_active":true'*) STOP_HOOK_ACTIVE=true ;;
  *) STOP_HOOK_ACTIVE=false ;;
  esac
fi
[ "$STOP_HOOK_ACTIVE" = true ] && exit 0

if [ "${TIMELINE_LAYOUT_LAB_SKIP_STOP_HOOK:-}" = 1 ]; then
  exit 0
fi

PROJECT_DIR="${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}"
if ! cd "$PROJECT_DIR" 2>/dev/null; then
  {
    echo "Stop hook: cannot cd to PROJECT_DIR ($PROJECT_DIR); validation was not run."
    echo "  Set TIMELINE_LAYOUT_LAB_SKIP_STOP_HOOK=1 only to bypass this temporarily."
  } >&2
  exit 2
fi
if ! git rev-parse --git-dir >/dev/null 2>&1; then
  {
    echo "Stop hook: $(pwd) is not a Git repository; changed files cannot be determined."
    echo "  Set TIMELINE_LAYOUT_LAB_SKIP_STOP_HOOK=1 only to bypass this temporarily."
  } >&2
  exit 2
fi

COMMITTED_DIFF=""
if git rev-parse --abbrev-ref --symbolic-full-name '@{u}' >/dev/null 2>&1; then
  COMMITTED_DIFF="$(git diff --name-only '@{u}' -- 2>/dev/null || true)"
elif git rev-parse --verify origin/main >/dev/null 2>&1; then
  COMMITTED_DIFF="$(git diff --name-only origin/main...HEAD -- 2>/dev/null || true)"
fi
CHANGED_FILES="$(
  {
    printf '%s\n' "$COMMITTED_DIFF"
    git diff --name-only
    git diff --cached --name-only
    git ls-files --others --exclude-standard
  } | sed '/^$/d' | sort -u
)"
[ -z "$CHANGED_FILES" ] && exit 0

# MoonBit のソース・パッケージ定義・公開インターフェース・fixture が対象。
CODE_CHANGED=0
HOOK_CHANGED=0
while IFS= read -r file; do
  [ -z "$file" ] && continue
  case "$file" in
  *.mbt | *.mbt.md | *.mbti | moon.mod | */moon.mod | moon.pkg | */moon.pkg | fixtures/*) CODE_CHANGED=1 ;;
  esac
  case "$file" in
  .claude/hooks/*.sh) HOOK_CHANGED=1 ;;
  esac
done <<EOF2
$CHANGED_FILES
EOF2
if [ "$CODE_CHANGED" -eq 0 ] && [ "$HOOK_CHANGED" -eq 0 ]; then
  exit 0
fi

FAILED=0
REPORT=""
append_report() { REPORT="${REPORT}$1"$'\n'; }
run_step() {
  local label="$1"
  shift
  local output rc=0
  echo "→ [stop-hook] $label" >&2
  output="$("$@" 2>&1)" || rc=$?
  if [ "$rc" -ne 0 ]; then
    FAILED=1
    append_report ""
    append_report "FAIL: $label (rc=$rc)"
    append_report "Command: $*"
    append_report "$output"
  fi
}

# 公式インストーラは ~/.moon/bin に入れるが、PATH 追記はシェル設定依存なので補う。
PATH="$HOME/.moon/bin:$PATH"
export PATH

if [ "$CODE_CHANGED" -eq 1 ]; then
  if ! command -v moon >/dev/null 2>&1; then
    {
      echo "Stop hook: moon is unavailable; validation was not run."
      echo "  Set TIMELINE_LAYOUT_LAB_SKIP_STOP_HOOK=1 only to bypass this temporarily."
    } >&2
    exit 2
  fi
  run_step "moon check" moon check --deny-warn
  run_step "moon fmt --check" moon fmt --check
  run_step "moon test (js)" moon test --target js
  run_step "moon test (native)" moon test --target native --package username/timeline-layout-lab
fi
if [ "$HOOK_CHANGED" -eq 1 ]; then
  if command -v shellcheck >/dev/null 2>&1; then
    run_step "shellcheck" shellcheck .claude/hooks/post-stop-check.sh
  else
    FAILED=1
    append_report "FAIL: shellcheck is unavailable"
  fi
fi

if [ "$FAILED" -eq 1 ]; then
  {
    echo "Stop hook: validation failed; fix the reported failures before completing."
    echo "  To bypass temporarily: TIMELINE_LAYOUT_LAB_SKIP_STOP_HOOK=1"
    echo "$REPORT"
  } >&2
  exit 2
fi

exit 0
