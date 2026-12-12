#!/usr/bin/env bash
# Installs the launcher's autostart entry and a starter game library.
# Usage:  GODOT_BIN=/path/to/godot ./deploy/install.sh
set -euo pipefail

LAUNCHER_DIR="$(cd "$(dirname "$0")/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-$HOME/godot/godot}"

if [[ ! -x "$GODOT_BIN" ]]; then
  echo "Godot not found at $GODOT_BIN — download the Linux ARM64 build and set GODOT_BIN." >&2
  exit 1
fi

mkdir -p "$HOME/arcade" "$HOME/.config/autostart"

if [[ ! -f "$HOME/arcade/games.json" ]]; then
  cp "$LAUNCHER_DIR/data/games.json" "$HOME/arcade/games.json"
  echo "Created ~/arcade/games.json (edit this to add games)."
fi

cat > "$HOME/.config/autostart/atomic-launcher.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Atomic Age Arcade
Exec=sh -c 'sleep 2; "$GODOT_BIN" --path "$LAUNCHER_DIR" --rendering-driver opengl3'
X-GNOME-Autostart-enabled=true
EOF

echo "Autostart installed. Test now with:"
echo "  \"$GODOT_BIN\" --path \"$LAUNCHER_DIR\" --rendering-driver opengl3"
