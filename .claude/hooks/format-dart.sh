#!/usr/bin/env bash
# PostToolUse (Edit|Write): run `dart format` on the Dart file Claude just wrote.
# Never blocks: formatting problems are fixed silently, other failures are ignored.

input=$(cat)
. "$(dirname "$0")/use-fvm.sh"
sdk=$(fvm_sdk_bin "${CLAUDE_PROJECT_DIR:-$PWD}") && PATH="$sdk:$PATH"
command -v jq >/dev/null 2>&1 || exit 0
command -v dart >/dev/null 2>&1 || exit 0

file=$(printf '%s' "$input" | jq -r '.tool_input.file_path // empty')

case "$file" in
  *.g.dart | *.freezed.dart | *.gr.dart | *.mocks.dart) exit 0 ;; # generated files
  *.dart) ;;
  *) exit 0 ;;
esac

[ -f "$file" ] && dart format "$file" >/dev/null 2>&1
exit 0
