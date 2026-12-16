#!/usr/bin/env python3
"""Reports the Geekworm X120x UPS state as JSON for the launcher.

  {"percent": 87.4, "voltage": 4.02, "ac": true}

Battery: MAX1704x fuel gauge on I2C bus 1, address 0x36
         (VCELL register 0x02, SOC register 0x04).
Power:   GPIO6 high = external power OK, low = running on battery.
Missing values are null (no UPS, I2C off, ...), and the launcher then
never auto-shuts down.

Usage:
  ups_status.py                 print once
  ups_status.py --loop FILE     rewrite FILE every 10 s (the launcher uses this)
Testing: ATOMIC_FAKE_UPS="57,0" reports 57 % on battery.
"""
import json
import os
import re
import subprocess
import sys
import time

GAUGE_ADDR = 0x36
POWER_GPIO = 6
LOOP_SECONDS = 10


def _swap(word: int) -> int:
    # SMBus words are little-endian; the gauge registers are big-endian.
    return ((word & 0xFF) << 8) | (word >> 8)


def read_gauge():
    try:
        try:
            from smbus2 import SMBus
        except ImportError:
            from smbus import SMBus
        bus = SMBus(1)
        try:
            voltage = _swap(bus.read_word_data(GAUGE_ADDR, 0x02)) * 78.125e-6
            percent = _swap(bus.read_word_data(GAUGE_ADDR, 0x04)) / 256.0
        finally:
            bus.close()
        return round(min(max(percent, 0.0), 100.0), 1), round(voltage, 3)
    except Exception:
        return None, None


def read_ac():
    try:
        out = subprocess.run(["pinctrl", "get", str(POWER_GPIO)],
                             capture_output=True, text=True, timeout=2).stdout
        m = re.search(r"\|\s*(hi|lo)", out)
        return None if m is None else m.group(1) == "hi"
    except Exception:
        return None


def status() -> dict:
    fake = os.environ.get("ATOMIC_FAKE_UPS")
    if fake:
        pct, ac = fake.split(",")
        return {"percent": float(pct), "voltage": None, "ac": ac.strip() == "1"}
    percent, voltage = read_gauge()
    return {"percent": percent, "voltage": voltage, "ac": read_ac()}


def main() -> None:
    if len(sys.argv) >= 3 and sys.argv[1] == "--loop":
        path = sys.argv[2]
        os.makedirs(os.path.dirname(path), exist_ok=True)
        while True:
            tmp = path + ".tmp"
            with open(tmp, "w") as f:
                json.dump(status(), f)
            os.replace(tmp, path)  # atomic: the launcher never reads half a file
            time.sleep(LOOP_SECONDS)
    print(json.dumps(status()))


if __name__ == "__main__":
    main()
