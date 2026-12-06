#!/usr/bin/env bash
# Sourced by the hooks and scripts: prints the bin dir of the Flutter SDK pinned in <root>/.fvmrc.
# Falls back to the FVM cache when .fvm/ is missing (fresh clones and git worktrees, where .fvm/ is ignored).
fvm_sdk_bin() {
  local root="${1:-$PWD}" version cache
  [ -f "$root/.fvmrc" ] || return 1
  if [ -d "$root/.fvm/flutter_sdk/bin" ]; then
    printf '%s\n' "$root/.fvm/flutter_sdk/bin"
    return 0
  fi
  version=$(sed -n 's/.*"flutter"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$root/.fvmrc" | head -n 1)
  cache="${FVM_CACHE_PATH:-$HOME/fvm}/versions"
  [ -n "$version" ] && [ -d "$cache/$version/bin" ] || return 1
  printf '%s\n' "$cache/$version/bin"
}
