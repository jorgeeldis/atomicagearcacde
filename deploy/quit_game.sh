#!/usr/bin/env bash
# Closes whatever game the launcher started. Bind it to the Coin button in every
# AntiMicroX profile (Advanced -> slot type Execute):
#   /bin/bash /home/admin/atomic-launcher/deploy/quit_game.sh
state=/tmp/atomic-arcade

if [[ -f "$state/game.prefix" ]]; then
  prefix="$(cat "$state/game.prefix")"
  if [[ "$prefix" != "-" ]]; then
    WINEPREFIX="$prefix" wineserver -k 2>/dev/null
  fi
fi

pkill -x dosbox 2>/dev/null
pkill -x dosbox-x 2>/dev/null

if [[ -f "$state/game.pid" ]]; then
  pkill -P "$(cat "$state/game.pid")" 2>/dev/null
fi
exit 0
