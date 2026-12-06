#!/usr/bin/env bash
# Smoke tests for bin/editor-defaults.

set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "${here}/.." && pwd)"
cli="${root}/bin/editor-defaults"

pass=0
fail=0

ok() {
  pass=$((pass + 1))
}

not_ok() {
  fail=$((fail + 1))
  printf 'not ok: %s\n' "$1"
}

check_equal() {
  if [ "$2" = "$3" ]; then
    ok
  else
    not_ok "$1 (expected $2, got $3)"
  fi
}

check_contains() {
  case "$3" in
    *"$2"*) ok ;;
    *) not_ok "$1 (missing $2)" ;;
  esac
}

sections="$(bash "$cli" --list)"
check_contains "lists global" "global" "$sections"
check_contains "lists python" "python" "$sections"

ini="$(bash "$cli" --format ini)"
check_contains "ini python glob" "*.{py,pyi}" "$ini"
check_contains "ini python indent" "indent_size = 4" "$ini"

json_out="$(bash "$cli" --format json)"
if printf '%s' "$json_out" | python3 -c 'import json,sys; json.load(sys.stdin)'; then
  ok
else
  not_ok "json output parses"
fi

go_glob="$(bash "$cli" --check | sed -n 's/^go -> //p')"
check_equal "go glob" "*.go" "$go_glob"

printf '%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
