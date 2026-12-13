#!/usr/bin/env bash
# Runs one game and only returns once it has fully exited.
# Usage: run_game.sh <dosbox|native|wine> <cwd> <wineprefix|-> <exe> [args...]
# Called by the launcher; also handy for testing a games.json entry by hand.
set -u

type="$1"; cwd="$2"; prefix="$3"; shift 3

state=/tmp/atomic-arcade
mkdir -p "$state"
echo $$ > "$state/game.pid"
echo "$prefix" > "$state/game.prefix"
trap 'rm -f "$state/game.pid" "$state/game.prefix"' EXIT

cd "$cwd" || { echo "game folder not found: $cwd" >&2; exit 2; }

case "$type" in
  wine)
    export WINEPREFIX="$prefix"
    wine "$@"
    # GOG launchers often start the real exe and exit; wait for everything in the prefix.
    wineserver -w
    ;;
  *)
    "$@"
    ;;
esac
