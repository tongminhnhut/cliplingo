#!/usr/bin/env bash
# SessionStart: when the project pins Flutter with FVM, put the pinned SDK first on PATH
# for every Bash command of the session, so plain `flutter` / `dart` use the pinned version.

cd "${CLAUDE_PROJECT_DIR:-.}" 2>/dev/null || exit 0
[ -n "${CLAUDE_ENV_FILE:-}" ] || exit 0
. "$(dirname "$0")/use-fvm.sh"
sdk=$(fvm_sdk_bin "$PWD") || exit 0

# Single quotes keep $PATH literal so it expands when the env file is sourced.
printf 'export PATH="%s:$PATH"\n' "$sdk" >>"$CLAUDE_ENV_FILE"
exit 0
