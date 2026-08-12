# tourney-upload

Zip a Melee tournament's Slippi replays off a USB stick and upload them to a
shared Google Drive folder, in the naming format your scene expects — in one
command.

```
<tag>_yeti_492.zip  ->  Drive:.../"Yeti Weekly #492"/
<tag>_d20_47.zip    ->  Drive:.../"D20 Melee #47"/
```

It handles the annoying parts: USB drive letters that reshuffle on replug,
figuring out the event number, and getting a ~50 MB zip into Drive reliably
(the browser upload / Drive API choke on archives that size — this uses rclone).

Everything scene-specific — your tag, the Drive folder, the series and their
numbering — lives in a config file, so anyone can use it.

## Install

**Nix (recommended):**
```bash
nix run github:blasphemetheus/tourney-upload -- --event yeti --dry-run
```
The flake bundles `zip`, `rclone`, and `elixir`.

**Non-Nix Linux:**
```bash
git clone https://github.com/blasphemetheus/tourney-upload
cd tourney-upload && ./install.sh      # checks deps, links to ~/.local/bin, seeds config
```
Needs `zip`, `rclone`, and `elixir` on your PATH (the installer tells you which are missing).

## Configure

Copy the example and edit it:
```bash
mkdir -p ~/.config/tourney-upload
cp config.example.sh ~/.config/tourney-upload/config.sh
$EDITOR ~/.config/tourney-upload/config.sh
```

```bash
tag="YourTag"                                  # goes in the zip name
drive_folder_id="1AbC...xyz"                   # the shared folder's ID from its URL
rclone_remote="gdrive"                         # your rclone Google Drive remote
staging_dir="$HOME/Documents/slippi_staging"
gap_hours=3                                     # gap > this starts a new session
# console_mac="0011223AABBCC"                   # optional: only match one console's files

# define_series NAME  ZIP_TOKEN  "SUBFOLDER_PATTERN"  ANCHOR_DATE  ANCHOR_NUM  CADENCE_DAYS
define_series yeti yeti "Yeti Weekly #%s" 2026-07-09 488 7
define_series d20  d20  "D20 Melee #%s"   2026-06-30 45  14
```

Each `define_series` line teaches the tool one recurring event: an `ANCHOR_DATE`
+ `ANCHOR_NUM` you know, and the `CADENCE_DAYS` (7 weekly, 14 biweekly, 30
monthly). It computes the number for a given session's date from those — and
always shows it for you to confirm, since skipped/cancelled weeks break pure
arithmetic. `--num N` overrides.

### One-time rclone remote

```bash
rclone config
```
`n` (new) → name it to match `rclone_remote` (default **`gdrive`**) → storage
**`drive`** → scope **`drive`** (NOT `drive.readonly` — readonly gives a 403 on
upload) → `root_folder_id` blank → authenticate in the browser as an account
with **write** access to the shared folder.

## Usage

```bash
tourney-upload --event yeti                 # auto: newest stick, latest session, computed #
tourney-upload --event yeti --dry-run       # zip + stage, don't upload (inspect first)
tourney-upload --event d20 --num 47         # override the event number
tourney-upload --event yeti --session 2     # pick a different session from the printed table
tourney-upload --event yeti --device /dev/sda1   # skip stick auto-detect
tourney-upload --event yeti --min-frames 1800    # drop games shorter than N frames (~30s)

# review sessions in a replay viewer (rwing etc.) — copy the last N sessions into
# per-session folders, no zip/upload; --event not needed:
tourney-upload --extract 3                       # -> ~/Documents/rwing_sessions/<date>_<n>games/
tourney-upload --extract 1 --dest ~/review       # last session, custom destination
```

It prints a session table, a game-length summary (from the Elixir probe), and
the planned zip name + Drive destination, then asks to confirm before doing
anything. `--yes` skips the prompt for scripted runs.

## How it works

1. **Find + mount the stick.** Auto-detects a USB partition with a `Slippi/`
   folder (`udisksctl mount`, no sudo). If more than one qualifies it picks the
   one with the newest replay; `--device` overrides.
2. **Cluster into sessions.** Groups `Game_<MAC>_YYYYMMDDT…​.slp` by the
   filename timestamp, splitting on gaps > `gap_hours`.
3. **Probe (Elixir).** `lib/slp_probe.exs` reads each file's trailing UBJSON
   `metadata` block for game length + timestamp, for a sanity summary. Offline
   console games carry no player tags, so the tag isn't verifiable there.
4. **Resolve the number** from the series anchors (shown for confirmation).
5. **Zip + stage.** Copies the session's `.slp` (never moves) into
   `staging_dir/<event>_<num>/` and builds the flat zip beside it.
6. **Upload (rclone).** `rclone copy` into the subfolder, targeting the shared
   folder by ID (`--drive-root-folder-id`) so "Shared with me" pathing doesn't
   matter, verified with `--checksum`.

`zip`/`rclone` run directly if on your PATH, otherwise via `nix-shell -p`.

## Development

```bash
nix develop            # shell with all deps + shellcheck
bash test/probe_test.sh
shellcheck --severity=warning -x bin/tourney-upload lib/series.sh install.sh
```
CI (GitHub Actions) runs shellcheck and the probe test on every push.

## Files

| Path | What |
|------|------|
| `bin/tourney-upload` | the pipeline (bash) |
| `lib/series.sh`      | series registry + number-from-date math |
| `lib/slp_probe.exs`  | `.slp` metadata probe (self-contained Elixir, no deps) |
| `config.example.sh`  | config template (copy to `~/.config/tourney-upload/config.sh`) |
| `flake.nix` / `install.sh` | Nix and non-Nix install paths |
| `test/`              | fixture generator + probe tests |

## License

MIT © Bradley Lewis Fargo
