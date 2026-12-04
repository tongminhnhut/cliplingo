#!/usr/bin/env bash
# SubagentStop quality gate.
# When a coding subagent tries to finish, run `flutter analyze` and the tests it touched.
# If anything fails, exit 2: Claude Code keeps the subagent working and shows it the errors.
# After VERIFY_MAX_RETRIES blocked attempts the agent is allowed to stop, so it cannot loop forever.

set -uo pipefail

input=$(cat)
command -v jq >/dev/null 2>&1 || exit 0
command -v flutter >/dev/null 2>&1 || exit 0

agent=$(printf '%s' "$input" | jq -r '.agent_type // empty')
session=$(printf '%s' "$input" | jq -r '.session_id // "no-session"')

# Only gate agents that write code.
case "$agent" in
  api-developer | logic-developer | ui-developer | test-engineer | architect) ;;
  *) exit 0 ;;
esac

cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0

max="${VERIFY_MAX_RETRIES:-3}"
counter="${TMPDIR:-/tmp}/claude-verify-${session}-${agent}"
count=$(cat "$counter" 2>/dev/null || echo 0)

problems=""

if ! out=$(flutter analyze 2>&1); then
  problems+=$'### flutter analyze failed\n'"$(printf '%s\n' "$out" | tail -n 40)"$'\n\n'
fi

# Test files changed or added in the working tree (committed or not).
changed_tests=$(
  { git diff --name-only HEAD 2>/dev/null; git ls-files --others --exclude-standard 2>/dev/null; } |
    grep '_test\.dart$' | sort -u |
    while read -r f; do [ -f "$f" ] && printf '%s\n' "$f"; done
)

if [ -n "$changed_tests" ]; then
  # shellcheck disable=SC2086 # word splitting is intended: one argument per test file
  if ! out=$(flutter test $changed_tests 2>&1); then
    problems+=$'### flutter test failed\n'"$(printf '%s\n' "$out" | tail -n 60)"$'\n'
  fi
fi

if [ -z "$problems" ]; then
  rm -f "$counter"
  exit 0
fi

if [ "$count" -ge "$max" ]; then
  rm -f "$counter"
  # Exit 0 lets the agent stop; it must still report the failure in its handoff entry.
  exit 0
fi

echo $((count + 1)) >"$counter"
printf '%s\nQuality gate (attempt %s of %s): fix these problems before you finish. If you cannot fix them, mark your plan items BLOCKED in plan.md and explain why in handoff.md.\n' \
  "$problems" "$((count + 1))" "$max" >&2
exit 2
