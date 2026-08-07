#!/usr/bin/env bash
# tourney-upload config — copy to ~/.config/tourney-upload/config.sh and edit.
# (Or point $TOURNEY_UPLOAD_CONFIG at it.) This file is SOURCED as bash, so it
# can use $HOME etc. It is never committed — your tag / folder ID stay local.

# Your Slippi tag — goes in the zip name: <tag>_<series>_<num>.zip
tag="YourTag"

# The shared Google Drive folder everyone uploads into. Grab the ID from its URL:
#   https://drive.google.com/drive/folders/<THIS_PART>
drive_folder_id="PUT_SHARED_FOLDER_ID_HERE"

# Name of the rclone remote pointing at your Google Drive account.
# One-time setup: `rclone config` -> new remote named this, type `drive`,
# scope `drive` (NOT drive.readonly — readonly 403s on upload).
rclone_remote="gdrive"

# Where zips + copied .slp are staged locally.
staging_dir="$HOME/Documents/slippi_staging"

# A gap larger than this (hours) between consecutive games starts a new session.
gap_hours=3

# Optional: if your stick may hold games from more than one console, set this to
# the console MAC (the middle field of Game_<MAC>_<timestamp>.slp) to only match
# that console's files. Leave unset to match every .slp.
# console_mac=""

# --- series you upload for -------------------------------------------------
# define_series NAME  ZIP_TOKEN  "SUBFOLDER_PATTERN"  ANCHOR_DATE  ANCHOR_NUM  CADENCE_DAYS
#   ANCHOR_* = one known event's date + number; CADENCE_DAYS = 7 weekly, 14 biweekly.
#   The number is computed from these and always shown for confirmation.
define_series yeti yeti "Yeti Weekly #%s" 2026-07-09 488 7
define_series d20  d20  "D20 Melee #%s"   2026-06-30 45  14
