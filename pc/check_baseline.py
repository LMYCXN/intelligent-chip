"""Read the elaborated E04 simulation, not text in commented-out RTL."""
from pathlib import Path
import re
import json

build = Path(__file__).resolve().parents[1] / "baseline/sim/e04/build"
vvp = (build / "cosim.vvp").read_text(errors="replace")
modules = re.findall(r'\.scope\s+module\b[^"\n]*"[^"]+"[ ,\t]+"([^"]+)"', vvp)
if "e04_display_icb" not in modules:
    raise SystemExit([line[:200] for line in vvp.splitlines() if "e04_display_icb" in line][:4])
for name in ("e04_display_icb", "sirv_flash_qspi_top", "sirv_flash_qspi"):
    print(name, modules.count(name))
print("UART instances:", sorted(m for m in modules if "uart" in m.lower()))
timing = json.loads((build / "timing.json").read_text())
ram = timing["utilization"]["BSRAM"]
print("Free BSRAM blocks:", ram["available"] - ram["used"])
bits = 512 * 512 * 8
print("Input only, 40 ms, minimum MB/s:", bits / 8 / 40000)
for lanes, mhz in [(1, 25), (4, 12.5), (4, 25)]:
    print(f"Hypothetical SDR {lanes} lanes @ {mhz} MHz: >= {bits / (lanes * mhz * 1000):.3f} ms")
