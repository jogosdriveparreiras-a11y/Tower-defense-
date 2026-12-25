#!/usr/bin/env bash
set -euo pipefail
GODOT_BIN="${GODOT_BIN:-godot}"
"$GODOT_BIN" --headless --path godot --editor --import --quit
run_checked(){
  local output
  output="$(mktemp)"
  if ! timeout 90 "$GODOT_BIN" "$@" >"$output" 2>&1; then cat "$output"; rm -f "$output"; return 1; fi
  cat "$output"
  if grep -q "SCRIPT ERROR\|Assertion failed\|Parse Error" "$output"; then rm -f "$output"; return 1; fi
  rm -f "$output"
}
run_checked --headless --path godot --script res://tools/test_engine.gd
run_checked --headless --path godot -- --ui-smoke
