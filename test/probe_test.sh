#!/usr/bin/env bash
# probe_test.sh — assert slp_probe.exs behaves on the fixture + on bad input.
# Run locally or in CI. Exit 0 = pass.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROBE="$ROOT/lib/slp_probe.exs"
FIX="$ROOT/test/fixtures/mini.slp"
fails=0
check() {  # $1=label  $2=condition-already-evaluated(0/1)
  if [ "$2" -eq 0 ]; then echo "  ok   $1"; else echo "  FAIL $1"; fails=$((fails+1)); fi
}

echo "== probe good fixture =="
out="$(elixir "$PROBE" "$FIX")"
echo "  $out"
grep -q '"ok":true' <<<"$out"; check '"ok":true' $?
grep -q '"lastFrame":11671' <<<"$out"; check "lastFrame=11671" $?
grep -q '"lengthSec":196.6' <<<"$out"; check "lengthSec=196.6" $?
grep -q '"startAt":"2026-08-06T09:06:04"' <<<"$out"; check "startAt parsed" $?
grep -q '"playedOn":"nintendont"' <<<"$out"; check "playedOn parsed" $?

echo "== probe bad input (empty + truncated) =="
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
: > "$tmp/empty.slp"
head -c 20 "$FIX" > "$tmp/trunc.slp"
bad="$(elixir "$PROBE" "$tmp/empty.slp" "$tmp/trunc.slp")"
echo "  $bad"
[ "$(grep -c '"ok":false' <<<"$bad")" -eq 2 ]; check "both bad files -> ok:false" $?
grep -q '"ok":true' <<<"$bad" && r=1 || r=0; check "no false positives" "$r"

echo
if [ "$fails" -eq 0 ]; then echo "ALL PASS"; else echo "$fails FAILED"; exit 1; fi
