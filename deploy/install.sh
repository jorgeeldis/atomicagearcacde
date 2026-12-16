#!/usr/bin/env bash
# Sets up ~/arcade (game library + media) and the launcher's autostart entry.
# Usage:  GODOT_BIN=/path/to/godot ./deploy/install.sh
set -euo pipefail

LAUNCHER_DIR="$(cd "$(dirname "$0")/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-$HOME/godot/godot}"

if [[ ! -x "$GODOT_BIN" ]]; then
  echo "Godot not found at $GODOT_BIN — download the Linux ARM64 build and set GODOT_BIN." >&2
  exit 1
fi

chmod +x "$LAUNCHER_DIR"/deploy/*.sh "$LAUNCHER_DIR"/deploy/*.py

# python3-evdev: Start + Coin quit combo. python3-smbus2: UPS battery gauge (I2C).
need=()
python3 -c "import evdev" 2>/dev/null || need+=(python3-evdev)
python3 -c "import smbus2" 2>/dev/null || python3 -c "import smbus" 2>/dev/null || need+=(python3-smbus2)
if ((${#need[@]})); then
  echo "Installing ${need[*]}..."
  sudo apt install -y "${need[@]}"
fi
mkdir -p "$HOME/arcade/media" "$HOME/.config/autostart"

if [[ -f "$HOME/arcade/games.json" ]]; then
  cp "$LAUNCHER_DIR/data/games.json" "$HOME/arcade/games.example.json"
  echo "Kept your ~/arcade/games.json; the new example is ~/arcade/games.example.json."
else
  cp "$LAUNCHER_DIR/data/games.json" "$HOME/arcade/games.json"
  echo "Created ~/arcade/games.json (edit this to add games)."
fi

# Skip the XDG entry when the launcher is already started from labwc's autostart.
if grep -qs "atomic-launcher" "$HOME/.config/labwc/autostart"; then
  rm -f "$HOME/.config/autostart/atomic-launcher.desktop"
  echo "Launcher starts from ~/.config/labwc/autostart."
else
  cat > "$HOME/.config/autostart/atomic-launcher.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Atomic Age Arcade
Exec=sh -c 'sleep 2; "$GODOT_BIN" --path "$LAUNCHER_DIR" --rendering-driver opengl3'
X-GNOME-Autostart-enabled=true
EOF
  echo "Autostart installed."
fi

if [[ -f "$HOME/.config/autostart/antimicrox.desktop" ]]; then
  echo "NOTE: the launcher now loads each game's AntiMicroX profile itself."
  echo "      Remove ~/.config/autostart/antimicrox.desktop so they don't fight."
fi

echo "Test now with:"
echo "  \"$GODOT_BIN\" --path \"$LAUNCHER_DIR\" --rendering-driver opengl3"
