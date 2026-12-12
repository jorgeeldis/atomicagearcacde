# Atomic Age Arcade — launcher skeleton

Godot 4 (4.3+) fullscreen launcher for the Raspberry Pi 5 cabinet: a 50s TV
in rosewood and gold. Each game is a "channel".

## What works now
- Fullscreen, mouse hidden, 1024×600 base layout scaled to any screen (letterboxed)
- Procedural rosewood cabinet, gold bezel, plaque with pilot lamp, CHANNEL/VOLUME knobs, speaker grille
- CRT overlay: scanlines, vignette, glass glare, rounded tube corners
- Power-on warm-up (line opens, then fills) with static and hiss
- Channel flipping through the library with static burst; the CHANNEL knob turns with it
- Library read from `~/arcade/games.json` (falls back to the bundled `data/games.json`)

Not yet: launching games (`_tune_in` is a stub), pause overlay, guide/controls screens.

## Run on the Pi
1. Download the **Linux ARM64** Godot build from godotengine.org, unzip it, and put the binary at `~/godot/godot` (`chmod +x`).
2. Copy this folder to `~/atomic-launcher`.
3. Test: `~/godot/godot --path ~/atomic-launcher --rendering-driver opengl3`
4. Autostart on boot: `~/atomic-launcher/deploy/install.sh` (creates `~/.config/autostart/atomic-launcher.desktop` and `~/arcade/games.json`), then reboot.

## Controls
| Input | Action |
|---|---|
| Stick / d-pad left-right, ← → | change channel |
| A / Start, Enter | tune in (stub) |
| F3 | show raw input (use it to see what your encoder sends) |
| Ctrl+Q | quit (kiosk escape hatch) |

The launcher reads the **raw joypad**, not letter keys, so the AntiMicroX MK1
profile running at boot (which sends S/X/Z/C, U, J…) doesn't double-trigger it.
If the stick doesn't flip channels, press F3 and move it: the line shows whether
the encoder reports an axis or a d-pad/hat.

## Adding a game
Add an entry to `~/arcade/games.json` — `title`, `year`, `players`, `launch`
(cwd/cmd/args), `profile` (.amgp), `controls`, `how_to_play`. No rebuild needed.
The MK II entry has a placeholder conf name to fix.

## Deploying with git
On the PC: commit and push to your remote (GitHub, etc.).
On the Pi, first time:
```bash
git clone <your-remote-url> ~/atomic-launcher
chmod +x ~/atomic-launcher/deploy/install.sh
~/atomic-launcher/deploy/install.sh
```
Updates afterwards: `cd ~/atomic-launcher && git pull`, then reboot or relaunch.
`.gitattributes` forces LF line endings so `install.sh` runs on the Pi even when committed from Windows.
