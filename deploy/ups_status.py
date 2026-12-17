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
Testing: ATOMIC_FAKE_UPS="57,0,3.70" reports 57 % on battery at 3.70 V.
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


try:
    from smbus2 import SMBus
except ImportError:  # older python3-smbus package, or none at all
    try:
        from smbus import SMBus
    except ImportError:
        SMBus = None


def ups_status(addr: int = GAUGE_ADDR) -> tuple[float, float] | None:
    if SMBus is None:
        return None
    try:
        with SMBus(1) as b:
            v = b.read_word_data(addr, 0x02)
            s = b.read_word_data(addr, 0x04)
    except OSError:
        return None  # gauge unreachable: draw the icon without %
    volts = _swap(v) * 1.25 / 1000 / 16
    pct = min(_swap(s) / 256, 100.0)
    return volts, pct


def read_gauge():
    """(percent, voltage) for the launcher, or (None, None)."""
    r = ups_status()
    if r is None:
        return None, None
    volts, pct = r
    return round(max(pct, 0.0), 1), round(volts, 3)


# Resting Li-ion voltage -> charge, for 21700 cells (single cell / parallel pack).
_CURVE = [(3.00, 0), (3.30, 5), (3.45, 10), (3.55, 20), (3.62, 30), (3.68, 40),
          (3.73, 50), (3.79, 60), (3.86, 70), (3.93, 80), (4.03, 90), (4.15, 100)]


def percent_from_voltage(v: float) -> float:
    if v <= _CURVE[0][0]:
        return 0.0
    for (v0, p0), (v1, p1) in zip(_CURVE, _CURVE[1:]):
        if v <= v1:
            return p0 + (p1 - p0) * (v - v0) / (v1 - v0)
    return 100.0


def best_percent(gauge, voltage):
    """Display the gauge's estimate: it models charging correctly (while charging,
    cell voltage reads 0.1-0.2 V high, so a voltage curve would overstate the
    charge). Fall back to the voltage curve only when the gauge can't be read.
    The launcher's auto-shutdown uses the voltage on battery, not this number."""
    if gauge is not None:
        return gauge, "gauge"
    if voltage is not None:
        return round(percent_from_voltage(voltage), 1), "voltage"
    return None, "none"


def _pinctrl(*args: str) -> str:
    return subprocess.run(["pinctrl", *args], capture_output=True, text=True, timeout=2).stdout


def read_ac():
    try:
        out = _pinctrl("get", str(POWER_GPIO))
        if re.search(r"\|\s*--", out):
            # Pin not configured yet ("no | --"): make it an input, no pull,
            # so the UPS board's own signal decides the level. Or set it at boot
            # with "gpio=6=ip,pn" in /boot/firmware/config.txt.
            _pinctrl("set", str(POWER_GPIO), "ip", "pn")
            out = _pinctrl("get", str(POWER_GPIO))
        m = re.search(r"\|\s*(hi|lo)", out)
        return None if m is None else m.group(1) == "hi"
    except Exception:
        return None


def status() -> dict:
    fake = os.environ.get("ATOMIC_FAKE_UPS")
    if fake:
        parts = fake.split(",")  # "percent,ac[,voltage]"
        volt = float(parts[2]) if len(parts) > 2 else None
        return {"percent": float(parts[0]), "voltage": volt, "ac": parts[1].strip() == "1"}
    gauge, voltage = read_gauge()
    percent, source = best_percent(gauge, voltage)
    return {"percent": percent, "voltage": voltage, "gauge": gauge, "source": source, "ac": read_ac()}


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
