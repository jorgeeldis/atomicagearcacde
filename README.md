# Atomic Age Arcade — launcher

Godot 4 (4.3+) fullscreen launcher for the Raspberry Pi 5 cabinet: a 50s TV in
rosewood and gold. Each game is a "channel" with a looping preview on the tube.

## What works
- Fullscreen, mouse hidden, autostarts on boot, 1024×600 layout scaled to any screen
- Rosewood cabinet, gold bezel, plaque with pilot lamp, CHANNEL/VOLUME knobs, speaker grille
- CRT overlay (scanlines, vignette, glare, rounded tube), power-on warm-up with static and hiss
- **Game library** in `~/arcade/games.json`: DOSBox, Wine (GOG .exe + prefix) or native games
- Per channel: looping muted **preview video**, cover art as the poster, lower-third caption
- **Launch** with Start/A: loads the game's AntiMicroX profile, collapses the picture, runs the game,
  and switches the TV back on at the same channel when the game exits
- Broken entries show **OFF THE AIR: <reason>** (folder/exe/conf/prefix missing) instead of failing

Next: pause overlay (hold Coin), How to Play / Controls screens.

## Install on the Pi
1. Godot Linux **ARM64** binary at `~/godot/godot` (`chmod +x`).
2. `git clone <repo> ~/atomic-launcher && ~/atomic-launcher/deploy/install.sh`
3. Remove `~/.config/autostart/antimicrox.desktop` — the launcher now loads each game's profile itself.
4. Test: `~/godot/godot --path ~/atomic-launcher --rendering-driver opengl3`

Updates: `cd ~/atomic-launcher && git pull`.

## The library: `~/arcade/games.json`
Relative paths resolve against `~/arcade/`.

| key | meaning |
|---|---|
| `title`, `year`, `players` | shown in the caption |
| `type` | `dosbox`, `wine` or `native` |
| `cwd` | folder the game runs from |
| `exe` | `dosbox`, the GOG `.exe` (relative to `cwd`), or any program |
| `args` | list of arguments (DOSBox `-conf` files are checked) |
| `prefix` | Wine prefix, wine games only (usually `/home/admin/.wine`) |
| `virtual_desktop` | wine only, e.g. `"640x480"`: run inside a Wine virtual desktop (fixes old DirectDraw games that show nothing in fullscreen) |
| `dll_overrides` | wine only, sets `WINEDLLOVERRIDES`, e.g. `"ddraw=n,b"` for a cnc-ddraw wrapper |
| `profile` | AntiMicroX `.amgp` for this game |
| `art` | cover image, PNG/JPG (shown under the video, and alone if there's no video) |
| `preview` | looping preview, **Ogg Theora `.ogv`** |
| `how_to_play` | short text (used by the upcoming guide screen) |

Test an entry by hand before adding it:
```bash
bash ~/atomic-launcher/deploy/run_game.sh wine "/home/admin/.wine/drive_c/GOG Games/<Game>" /home/admin/.wine Game.exe
```

### Finding the right paths
The desktop shortcuts GOG/Wine created already contain them: `cat ~/Desktop/*.desktop`
and copy the folder and `.exe`/`.conf` names from each `Exec=` / `Path=` line.

### Preview videos
Godot plays Ogg Theora natively. Convert any clip (15–30 s is plenty; audio is muted):
```bash
ffmpeg -i clip.mp4 -t 25 -vf "scale=640:480:force_original_aspect_ratio=increase,crop=640:480,fps=24" \
  -an -c:v libtheora -q:v 6 ~/arcade/media/mk1.ogv
```
DOS games can record themselves: in DOSBox press **Ctrl+Alt+F5** to start/stop capture
(saved as AVI in DOSBox's `capture` folder), then convert with the line above.

## Quitting games: the Coin button
In every game's AntiMicroX profile, set Coin → Advanced → slot type **Execute**:
```
/bin/bash /home/admin/atomic-launcher/deploy/quit_game.sh
```
It closes DOSBox, Wine games (via `wineserver -k`) or native games, and the launcher comes back.

## Controls
| Input | Action |
|---|---|
| Stick / d-pad left-right, ← → | change channel |
| A / Start, Enter | tune in (launch) |
| F3 | show raw input |
| Ctrl+Q | quit the launcher |

The launcher reads the raw joypad, not keys, so AntiMicroX's letter keys never double-trigger it.
Dev: `godot --path . -- --autotest` launches channel 1, then flips once it returns.
