#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
out="$PWD/../results/waveforms"
mkdir -p "$out" build/trace
work=$(mktemp -d)
trap 'rm -f "$work/build/gray.hex" "$work/build/expected.hex" "$work/build/request.hex" "$work/build/canny.vcd" "$work/trace.vvp" "$work/model" "$work/noise.gray" "$work/noise.edges"; rmdir "$work/build" "$work"' EXIT
mkdir -p "$work/build"
here=$PWD
iverilog -g2012 -DCNY_TRACE -s icb_tb -o "$work/trace.vvp" icb_tb.sv ../baseline/rtl/ip/cny*.v
gcc -std=c11 -O2 -DHOST main.c reference.c -o "$work/model"
cd "$work"
python3 -B - "$here/../pc" <<'PY'
from pathlib import Path
import random
import sys
sys.path.insert(0, sys.argv[1])
from canny import simulate

gray = random.Random(25).randbytes(512 * 512)
Path("noise.gray").write_bytes(gray)
Path("noise.edges").write_bytes(simulate(Path("model").resolve(), gray))
PY
python3 "$here/vectors.py" prepare noise.gray noise.edges
vvp trace.vvp | tee "$out/simulation.log"
vcd2fst build/canny.vcd "$out/noise.fst"
cp build/canny.vcd "$here/build/trace/noise.vcd"
cd "$here/.."
sha256sum baseline/rtl/ip/cny*.v software/{icb_tb.sv,trace.svh,trace.sh,main.c,reference.c,device.h,vectors.py} pc/canny.py results/waveforms/noise.fst > results/waveforms/SHA256SUMS
