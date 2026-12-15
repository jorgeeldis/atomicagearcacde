#!/usr/bin/env python3
"""Watches the arcade encoder for the quit combo and closes the running game.

The launcher starts this while a game runs. It reads the encoder directly
(no AntiMicroX involved), so the combo works in every game.

Usage:
  combo_watch.py           watch for the combo (default: hold Start + Coin 1 s)
  combo_watch.py --learn   print the code of each button you press

Config (optional): ~/arcade/combo.json
  {"device": "DragonRise", "buttons": [296, 297], "hold": 1.0}
"""
import json
import select
import subprocess
import sys
import time
from pathlib import Path

try:
    import evdev
    from evdev import ecodes
except ImportError:
    sys.exit("python3-evdev is missing: sudo apt install python3-evdev")

CONFIG = Path.home() / "arcade" / "combo.json"
QUIT_SCRIPT = Path(__file__).with_name("quit_game.sh")
DEFAULTS = {"device": "DragonRise", "buttons": [296, 297], "hold": 1.0}


def load_config() -> dict:
    cfg = dict(DEFAULTS)
    if CONFIG.exists():
        try:
            cfg.update(json.loads(CONFIG.read_text()))
        except (OSError, ValueError) as e:
            print(f"ignoring bad {CONFIG}: {e}", file=sys.stderr)
    return cfg


def find_device(name: str):
    for path in evdev.list_devices():
        dev = evdev.InputDevice(path)
        if name.lower() in dev.name.lower():
            return dev
        dev.close()
    return None


def learn(dev) -> None:
    print(f"Listening on {dev.name} ({dev.path}). Press buttons, Ctrl+C to stop.")
    for ev in dev.read_loop():
        if ev.type == ecodes.EV_KEY and ev.value == 1:
            names = ecodes.BTN.get(ev.code) or ecodes.KEY.get(ev.code) or "?"
            print(f"code {ev.code}  {names}")


def watch(dev, combo: set, hold: float) -> None:
    held: set = set()
    since = None
    while True:
        ready, _, _ = select.select([dev.fd], [], [], 0.1)
        if ready:
            for ev in dev.read():
                if ev.type != ecodes.EV_KEY:
                    continue
                if ev.value:  # 1 = press, 2 = autorepeat
                    held.add(ev.code)
                else:
                    held.discard(ev.code)
        if combo <= held:
            since = since or time.monotonic()
            if time.monotonic() - since >= hold:
                subprocess.run(["/bin/bash", str(QUIT_SCRIPT)], check=False)
                held.clear()
                since = None
                time.sleep(1.0)
        else:
            since = None


def main() -> None:
    cfg = load_config()
    while True:
        dev = find_device(cfg["device"])
        if dev is None:
            if "--learn" in sys.argv:
                sys.exit(f"No input device matching '{cfg['device']}'")
            time.sleep(2.0)  # encoder unplugged? keep trying
            continue
        try:
            if "--learn" in sys.argv:
                learn(dev)
            else:
                watch(dev, set(cfg["buttons"]), float(cfg["hold"]))
        except OSError:
            time.sleep(1.0)  # device vanished; look for it again
        except KeyboardInterrupt:
            return
        finally:
            dev.close()


if __name__ == "__main__":
    main()
