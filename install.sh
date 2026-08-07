#!/usr/bin/env bash
# install.sh — set up tourney-upload on a non-Nix Linux box. Idempotent.
#   - checks runtime deps (zip, rclone, elixir) and prints hints for any missing
#   - symlinks bin/tourney-upload into ~/.local/bin
#   - seeds ~/.config/tourney-upload/config.sh from the example (won't clobber)
#   - reminds you of the one-time `rclone config`
# Nix users don't need this — use `nix run github:blasphemetheus/tourney-upload`.

set -euo pipefail
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BINDIR="$HOME/.local/bin"
CONFDIR="$HOME/.config/tourney-upload"

echo "== checking runtime deps =="
missing=0
check() {  # $1=cmd  $2=hint
  if command -v "$1" >/dev/null 2>&1; then
    echo "  ok   $1 ($(command -v "$1"))"
  else
    echo "  MISS $1 — $2"
    missing=1
  fi
}
check zip    "install via your package manager (e.g. apt install zip)"
check rclone "https://rclone.org/install/  (or apt install rclone)"
check elixir "https://elixir-lang.org/install.html  (needed for the .slp probe)"
[ "$missing" -eq 0 ] || echo "  (install the MISS items above, then re-run — the tool needs them)"

echo "== linking tourney-upload into $BINDIR =="
mkdir -p "$BINDIR"
ln -sfn "$REPO/bin/tourney-upload" "$BINDIR/tourney-upload"
echo "  $BINDIR/tourney-upload -> $REPO/bin/tourney-upload"
case ":$PATH:" in
  *":$BINDIR:"*) ;;
  *) echo "  note: $BINDIR is not on your PATH — add it in your shell rc" ;;
esac

echo "== config =="
mkdir -p "$CONFDIR"
if [ -e "$CONFDIR/config.sh" ]; then
  echo "  kept existing $CONFDIR/config.sh"
else
  cp "$REPO/config.example.sh" "$CONFDIR/config.sh"
  echo "  seeded $CONFDIR/config.sh from example — EDIT IT (tag, drive_folder_id, series)"
fi

cat <<EOF

== one-time rclone remote ==
Create the Google Drive remote named in your config (default 'gdrive'):
  rclone config
    n) new remote -> name it 'gdrive'
    storage: drive
    scope:   drive        <-- NOT drive.readonly (readonly 403s on upload)
    root_folder_id: (blank)
    then authenticate in the browser as the account with access to the folder.

Then:  tourney-upload --event <series> --dry-run
EOF
