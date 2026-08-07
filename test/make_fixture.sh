#!/usr/bin/env bash
# make_fixture.sh — (re)generate test/fixtures/mini.slp, a tiny synthetic Slippi
# file. slp_probe.exs only reads the trailing UBJSON `metadata` block, so the
# fixture is just a few filler bytes + a hand-built metadata trailer with known
# values. No real game data / no PII. Regenerate if the expected values change.
#
# metadata block encodes (UBJSON):
#   startAt   (S) "2026-08-06T09:06:04"
#   lastFrame (l) 11671   -> lengthSec = (11671+123)/60 = 196.6
#   playedOn  (S) "nintendont"
set -euo pipefail
OUT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fixtures/mini.slp"
mkdir -p "$(dirname "$OUT")"

{
  # a little filler to stand in for the (unread) raw game block
  printf '{U\003raw[$U#l\000\000\000\004\001\002\003\004'
  # U\010metadata { ... }
  printf 'U\010metadata{'
  #   key startAt (len 7) : string len 19
  printf 'U\007startAtSU\0232026-08-06T09:06:04'
  #   key lastFrame (len 9) : int32 0x00002d97 = 11671
  printf 'U\011lastFramel\000\000\055\227'
  #   key playedOn (len 8) : string len 10
  printf 'U\010playedOnSU\012nintendont'
  printf '}}'
} > "$OUT"

echo "wrote $OUT ($(stat -c%s "$OUT") bytes)"
