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

- **Hold Start + Coin** in any game to quit back to the TV
- **Program Guide** per channel: How to Play and a live Controls page
- **Battery gauge**, **menu sounds**, **safe sign-off** and **touch controls** (see below)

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
| `how_to_play` | text for the Program Guide's How to Play page |
| `controls` | panel slot → action label for the Controls page (see below) |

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

## Quitting games: hold Start + Coin
While a game runs, `deploy/combo_watch.py` reads the encoder directly. Holding
**Start + Coin for 1 second** runs `quit_game.sh` (closes DOSBox, DOSBox-X, Wine or
native games) and the TV comes back. It works in every game, whatever the
AntiMicroX profile does, so profiles no longer need a Coin quit slot.

Needs `python3-evdev` (the installer adds it). The default button codes are
296 (Coin) and 297 (Start). Check yours with:
```bash
python3 ~/atomic-launcher/deploy/combo_watch.py --learn
```
and, if they differ, create `~/arcade/combo.json`:
```json
{"device": "DragonRise", "buttons": [296, 297], "hold": 1.0}
```

## Battery, sound, power and touch
- **Battery gauge** on the nameplate (Geekworm X120x UPS: fuel gauge at I2C 0x36,
  GPIO6 = external power). Bolt = plugged in; blinks red at or below 15 % on battery;
  signs off automatically when the battery drops to 3.35 V on battery (two readings
  in a row; the voltage is used because an uncalibrated gauge can misreport %). Test with
  `python3 ~/atomic-launcher/deploy/ups_status.py`.
- **Menu sounds** are synthesized at startup: knob click, page swish, tune-in chime,
  CRT power-on/off, off-air buzz. They follow the system volume.
- **Sign off** (safe shutdown): Coin or Esc in the menu, or tap the nameplate. Choose
  SIGN OFF; the TV collapses to a dot and the Pi runs `systemctl poweroff`.
- **Touch**: CHANNEL knob left/right half = previous/next, VOLUME knob left/right half
  = quieter/louder (real speaker volume via `amixer`), grille "GUIDE" plate = guide
  pages, nameplate = power menu, the picture itself = play.

Optional `~/arcade/settings.json` (defaults shown):
```json
{"mixer_card": "wm8960soundcard", "mixer_control": "Speaker", "volume_step": 5,
 "low_battery_warn": 15, "low_battery_voltage": 3.35, "low_battery_shutdown": 5}
```

## Program Guide: How to Play + Controls
On any channel, push the stick **down** (or up) to flip pages:
channel picture → **How to Play** → **Controls**. Start launches from any page.
Text and labels come from each game's `how_to_play` and `controls` in `games.json`
(`\n` starts a new paragraph). Controls slots are the encoder names:
`stick`, `K1`–`K4` (top row), `L1`, `R1`, `L2`, `R2` (bottom row), `ST`, `SE`.

The Controls page lights up buttons as you press them. If the wrong buttons light,
press F3, note which joypad button index each one sends, and create `~/arcade/panel.json`:
```json
{"K1": 0, "K2": 1, "K3": 2, "K4": 3, "L1": 4, "R1": 5, "L2": 6, "R2": 7, "SE": 8, "ST": 9}
```

## Controls
| Input | Action |
|---|---|
| Stick / d-pad left-right, ← → | change channel |
| A / Start, Enter | tune in (launch) |
| F3 | show raw input |
| Ctrl+Q | quit the launcher |

The launcher reads the raw joypad, not keys, so AntiMicroX's letter keys never double-trigger it.
Dev: `godot --path . -- --autotest` launches channel 1, then flips once it returns.
