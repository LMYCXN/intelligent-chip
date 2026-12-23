"""Refuse to package a stale, incomplete or under-frequency build."""
import json
from pathlib import Path
import sys

root = Path(__file__).resolve().parent
build = root / "build"
rtl = root.parent / "baseline/rtl"
sources = [root/f for f in ("main.c","device.h","build.sh","synth.sh")]
sources += list((rtl/"core").glob("*.v")) + list((rtl/"ip").glob("*.v"))
sources += [rtl/"board/e04_tang_primer_25k.v",build/"canny.hex"]
sdc = root.parent/"baseline/gowin_prj/e04_tang_primer_25k.sdc"
net = build/"canny.json"
route = build/"route.json"
report = build/"timing.json"
if max(p.stat().st_mtime for p in sources) > net.stat().st_mtime+1:
    sys.exit("Rebuild synthesis before packing")
if max(p.stat().st_mtime for p in [net,build/"canny.cst",sdc,root/"route.sh"]) > min(
        p.stat().st_mtime for p in [route,report])+1:
    sys.exit("Re-run route.sh before packing")
data = json.loads(report.read_text())
soc = data["fmax"]["clk_soc"]
if soc["constraint"] != 25 or not soc["achieved"] >= 25:
    sys.exit(f"clk_soc failed: {soc}")
for name, clk in data["fmax"].items():
    if not clk["achieved"] >= clk["constraint"]:
        sys.exit(f"timing failed: {name}")
log = (build/"route.log").read_text()
if "ERROR:" in log or "Routing complete" not in log or "clk_50mhz' to 50.00 MHz" not in log:
    sys.exit("Missing board clock or incomplete route")
for key in ("LUT4","DFF","BSRAM"):
    part=data["utilization"][key]
    if not 0 < part["used"] <= part["available"]:
        sys.exit(f"resource error: {key}")
    print(key,part["used"],"/",part["available"])
print(f'clk_soc {soc["achieved"]:.3f} MHz at 25 MHz target')
