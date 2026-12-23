#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
bash build.sh
python3 ../pc/test_canny.py -v
name=${1:-noise}
python3 vectors.py prepare build/$name.gray build/$name.edges
if [[ -x build/vtools/usr/bin/verilator_bin ]]; then
    export VERILATOR_ROOT=$PWD/build/vtools/usr/share/verilator
    export PATH=$PWD/build/vtools/usr/bin:$PATH
fi
rtl=../baseline/rtl
files=()
for f in "$rtl"/core/*.v; do
    [[ $f == */e203_clk_unit.v ]] || files+=("$f")
done
top=e04_tang_primer_25k
verilator_bin --cc --exe --Mdir build/obj --top-module "$top" -Wno-fatal -Wno-TIMESCALEMOD \
    -I"$rtl/core" -DE04_25K_ONLY -DCNY_UART -DCNY_SIM_IO \
    '-DE203_ITCM_INIT_FILE="build/canny.hex"' "$rtl/board/$top.v" \
    "${files[@]}" "$rtl"/ip/*.v sim_io.v "$PWD/full.cpp" >build/verilate.log 2>&1 || { tail -40 build/verilate.log; exit 1; }
make -j8 -C build/obj -f V$top.mk >build/make.log 2>&1 || { tail -20 build/make.log; exit 1; }
stdbuf -oL build/obj/V$top | tee build/full.log
python3 vectors.py check build/$name.edges | tee -a build/full.log
