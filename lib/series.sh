#!/usr/bin/env bash
# series.sh — event-series registry + number-from-date math. Data-FREE: the
# actual series (Yeti, D20, or whatever your scene runs) are declared in your
# config via define_series(). Sourced by bin/tourney-upload after the config.
#
# The math assumes a fixed cadence with no skipped weeks; cancelled/skipped
# events WILL throw the computed number off — which is why tourney-upload always
# prints the guess and asks for confirmation (or takes --num). It's a hint.

# name -> fields. Requires bash 4+ (associative arrays).
declare -gA SERIES_TOKEN SERIES_PATTERN SERIES_ANCHOR_DATE SERIES_ANCHOR_NUM SERIES_CADENCE
SERIES_ORDER=()

# define_series NAME ZIP_TOKEN "SUBFOLDER_PATTERN" ANCHOR_DATE ANCHOR_NUM CADENCE_DAYS
#   NAME            key used with --event
#   ZIP_TOKEN       token in <tag>_<token>_<num>.zip
#   SUBFOLDER_PATTERN  printf pattern for the Drive subfolder, e.g. "Yeti Weekly #%s"
#   ANCHOR_DATE     YYYY-MM-DD of a known event
#   ANCHOR_NUM      that event's number
#   CADENCE_DAYS    days between events (7 weekly, 14 biweekly, ...)
define_series() {
  local name="$1" token="$2" pattern="$3" adate="$4" anum="$5" cadence="$6"
  [ -n "$name" ] && [ -n "$token" ] && [ -n "$pattern" ] \
    && [ -n "$adate" ] && [ -n "$anum" ] && [ -n "$cadence" ] \
    || { echo "define_series: bad args for '${name:-?}'" >&2; return 1; }
  SERIES_TOKEN[$name]="$token"
  SERIES_PATTERN[$name]="$pattern"
  SERIES_ANCHOR_DATE[$name]="$adate"
  SERIES_ANCHOR_NUM[$name]="$anum"
  SERIES_CADENCE[$name]="$cadence"
  SERIES_ORDER+=("$name")
}

series_exists() { [ -n "${SERIES_TOKEN[$1]+x}" ]; }
list_series() { printf '%s ' "${SERIES_ORDER[@]}"; }

event_zip_token() {  # $1=name
  series_exists "$1" || return 1
  printf '%s' "${SERIES_TOKEN[$1]}"
}

event_subfolder() {  # $1=name $2=num
  series_exists "$1" || return 1
  # shellcheck disable=SC2059  # pattern is intentionally a user-supplied printf format
  printf "${SERIES_PATTERN[$1]}" "$2"
}

# compute_event_number NAME SESSION_DATE(YYYY-MM-DD) -> integer on stdout
compute_event_number() {
  local name="$1" session_date="$2" a_date a_num step d_anchor d_sess diff_days steps
  series_exists "$name" || return 1
  a_date="${SERIES_ANCHOR_DATE[$name]}"
  a_num="${SERIES_ANCHOR_NUM[$name]}"
  step="${SERIES_CADENCE[$name]}"
  d_anchor=$(date -d "$a_date" +%s) || return 1
  d_sess=$(date -d "$session_date" +%s) || return 1
  diff_days=$(( (d_sess - d_anchor) / 86400 ))
  steps=$(( (diff_days + (step / 2)) / step ))   # round to nearest whole cadence step
  echo $(( a_num + steps ))
}
