#!/usr/bin/env bash
# Run the Flutter AI pipeline without an interactive session (claude -p).
#
#   scripts/ai-pipeline.sh PROJ-45 "Order list screen with pull-to-refresh and infinite scroll"
#   AUTO=1 scripts/ai-pipeline.sh PROJ-45 "..."      # skip the stop after analysis
#   STAGE=implement scripts/ai-pipeline.sh PROJ-45     # resume at a stage: analyze | implement | verify
#   STAGE=review scripts/ai-pipeline.sh PROJ-45        # review/fix loop only (the /dev-review half, without the PR)
#
# Same split as the slash commands:
#   /dev-workflow half: analyze -> (human reads plan.md) -> implement -> final check -> emulator -> stop.
#   /dev-review half:   STAGE=review runs the review/fix loop and the final check. It never pushes;
#                       open Claude Code and run /dev-review (or /dev-ship) to open the pull request.
#
# Requirements: claude, jq, git, flutter. Run from the repository root.
# Env: AUTO=0|1, STAGE=analyze|implement|verify|review, EMULATOR=1|0, MAX_FIX_ROUNDS=2, DEFAULT_BRANCH=main,
#      BUDGET_USD=<cost cap per claude call, optional>

set -euo pipefail

TASK_ID="${1:?usage: ai-pipeline.sh TASK-ID \"description\"}"
shift || true
DESC="${*:-}"
AUTO="${AUTO:-0}"
STAGE="${STAGE:-analyze}"
MAX_FIX_ROUNDS="${MAX_FIX_ROUNDS:-2}"
TASK_DIR="docs/tasks/${TASK_ID}"
LOG_DIR="${TASK_DIR}/pipeline-logs"

# Use the FVM-pinned SDK when the project has one.
if [ -f .claude/hooks/use-fvm.sh ]; then
  . .claude/hooks/use-fvm.sh
  sdk=$(fvm_sdk_bin "$PWD") && export PATH="$sdk:$PATH"
fi

for bin in claude jq git flutter node; do
  command -v "$bin" >/dev/null || { echo "Missing required command: $bin" >&2; exit 1; }
done
[ -f pubspec.yaml ] || { echo "Run this from the Flutter project root (pubspec.yaml not found)." >&2; exit 1; }

# Wait for subagents instead of running them in the background (a -p run stops
# waiting for background work after 10 minutes and drops the partial result).
export CLAUDE_CODE_DISABLE_BACKGROUND_TASKS=1
# flutter test / build_runner can take a while.
export BASH_DEFAULT_TIMEOUT_MS="${BASH_DEFAULT_TIMEOUT_MS:-600000}"

ALLOWED_TOOLS="Read,Write,Edit,Glob,Grep,Agent,Skill,\
Bash(flutter *),Bash(dart *),\
Bash(git status *),Bash(git diff *),Bash(git log *),Bash(git ls-files *),Bash(git branch *),\
Bash(git rev-parse *),Bash(mkdir *),Bash(node .claude/scripts/wf.mjs *)"

mkdir -p "$LOG_DIR"

# run_claude <log-name> <prompt> [extra claude flags...]
run_claude() {
  local name="$1" prompt="$2"
  shift 2
  local extra=()
  [ -n "${BUDGET_USD:-}" ] && extra+=(--max-budget-usd "$BUDGET_USD")
  echo "▶ ${name}…" >&2
  claude -p "$prompt" \
    --permission-mode acceptEdits \
    --allowedTools "$ALLOWED_TOOLS" \
    --output-format json \
    ${extra[@]+"${extra[@]}"} "$@" | tee "${LOG_DIR}/${name}.json"  # bash 3.2-safe empty array
}

ensure_branch() {
  local current default
  current=$(git branch --show-current)
  default="${DEFAULT_BRANCH:-}"
  if [ -z "$default" ]; then
    default=$(git symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null || true)
    default="${default#origin/}"
  fi
  default="${default:-main}"
  if [ "$current" = "$default" ]; then
    git checkout -b "feature/${TASK_ID}"
  fi
}

stage_analyze() {
  [ -n "$DESC" ] || { echo "A task description is required for the analyze stage." >&2; exit 1; }
  run_claude analyze "/analyze-task ${TASK_ID} ${DESC}" | jq -r '.result' >&2
  if [ "$AUTO" != "1" ]; then
    cat >&2 <<EOF

⏸  Analysis done. Read ${TASK_DIR}/spec.md and ${TASK_DIR}/plan.md.
   Edit them if needed, then continue with:
   STAGE=implement scripts/ai-pipeline.sh ${TASK_ID}
EOF
    exit 0
  fi
}

stage_implement() {
  [ -f "${TASK_DIR}/plan.md" ] || { echo "${TASK_DIR}/plan.md not found. Run the analyze stage first." >&2; exit 1; }
  run_claude implement "Task ${TASK_ID}: implement every plan item in ${TASK_DIR}/plan.md that is not DONE.
Delegate by tag, in dependency order, running each subagent in the foreground:
ARCH -> architect, API -> api-developer, LOGIC -> logic-developer, UI -> ui-developer. Do not run test-engineer or any extra test run (tests run on demand).
Tell each agent the TASK-ID and its plan item numbers; they read spec.md, plan.md and handoff.md themselves and append to handoff.md.
If an item becomes BLOCKED, stop and report the blocker. Do not commit or push." | jq -r '.result' >&2

  # Match a table cell, not the "Status values" legend line.
  if grep -Eq '\|[[:space:]]*BLOCKED[[:space:]]*\|' "${TASK_DIR}/plan.md"; then
    echo "⛔ A plan item is BLOCKED. See ${TASK_DIR}/handoff.md, answer the question, then rerun with STAGE=implement." >&2
    exit 2
  fi
}

REVIEW_SCHEMA='{
  "type": "object",
  "properties": {
    "verdict": { "type": "string", "enum": ["APPROVE", "APPROVE_WITH_COMMENTS", "REQUEST_CHANGES"] },
    "must_fix": {
      "type": "array",
      "items": {
        "type": "object",
        "properties": {
          "title": { "type": "string" },
          "severity": { "type": "string", "enum": ["BLOCKER", "MAJOR"] },
          "owner": { "type": "string", "enum": ["api-developer", "logic-developer", "ui-developer", "test-engineer", "architect"] }
        },
        "required": ["title", "severity", "owner"]
      }
    }
  },
  "required": ["verdict", "must_fix"]
}'

stage_review() {
  local round=1 out verdict findings
  while :; do
    out=$(run_claude "review-${round}" \
      "Task ${TASK_ID}: use the code-reviewer subagent (foreground) for review round ${round}. It writes ${TASK_DIR}/review.md.
Then return the verdict and every BLOCKER or MAJOR finding with the agent that owns the fix." \
      --json-schema "$REVIEW_SCHEMA")

    verdict=$(printf '%s' "$out" | jq -r '.structured_output.verdict // "UNKNOWN"')
    findings=$(printf '%s' "$out" | jq -c '.structured_output.must_fix // []')
    echo "🔎 Review round ${round}: ${verdict}" >&2

    case "$verdict" in
      APPROVE | APPROVE_WITH_COMMENTS) break ;;
      REQUEST_CHANGES) ;;
      *) echo "Could not read a verdict. See ${LOG_DIR}/review-${round}.json" >&2; exit 3 ;;
    esac

    if [ "$round" -gt "$MAX_FIX_ROUNDS" ]; then
      echo "⛔ Still REQUEST_CHANGES after ${MAX_FIX_ROUNDS} fix rounds. Remaining findings:" >&2
      printf '%s' "$findings" | jq -r '.[] | "- [\(.severity)] \(.title) (\(.owner))"' >&2
      exit 4
    fi

    run_claude "fix-${round}" "Task ${TASK_ID}: fix these review findings from ${TASK_DIR}/review.md.
Delegate each group to its owner agent in the foreground. Do not run the whole test suite.
Findings (JSON): ${findings}" | jq -r '.result' >&2
    round=$((round + 1))
  done
}

final_check() {
  echo "▶ final check…" >&2
  node .claude/scripts/wf.mjs final-check "$TASK_ID" >&2 || {
    echo "⛔ Final check failed. Fix it (or run /dev-workflow ${TASK_ID} to let the agents fix it), then rerun with STAGE=review." >&2
    exit 5
  }
}

emulator_run() {
  [ "${EMULATOR:-1}" = "1" ] || return 0
  echo "▶ emulator…" >&2
  node .claude/scripts/wf.mjs emulator "$TASK_ID" >&2 || {
    echo "⛔ The app did not build or launch on the emulator. See the output above, fix it, then rerun with STAGE=verify." >&2
    exit 6
  }
}

ensure_branch

case "$STAGE" in
  analyze) stage_analyze; stage_implement; final_check; emulator_run ;;
  implement) stage_implement; final_check; emulator_run ;;
  verify) final_check; emulator_run ;;
  review) stage_review; final_check ;;
  *) echo "Unknown STAGE: $STAGE (use analyze, implement, verify or review)" >&2; exit 1 ;;
esac

cat >&2 <<EOF

✅ Pipeline finished for ${TASK_ID}.
   Review: ${TASK_DIR}/review.md · Handoff: ${TASK_DIR}/handoff.md · Logs: ${LOG_DIR}/
   Try the app on the emulator, then open Claude Code and run: /dev-review ${TASK_ID}
EOF
