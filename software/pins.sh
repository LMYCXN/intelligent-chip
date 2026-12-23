#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
div=${DIVISOR:-15}
IMAGE=pins UART_DIVISOR=$div bash build.sh
name=${1:-noise}
if [[ ! -e build/$name.gray ]]; then python3 ../pc/test_canny.py -v; fi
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
mkdir -p build/pins/build
verilator_bin --cc --exe --Mdir build/pins/obj --top-module "$top" -Wno-fatal -Wno-TIMESCALEMOD \
    -I"$rtl/core" -DE04_25K_ONLY -DCNY_UART -CFLAGS "-DDIVISOR=$div" \
    '-DE203_ITCM_INIT_FILE="../pins.hex"' "$rtl/board/$top.v" \
    "${files[@]}" "$rtl"/ip/*.v "$PWD/pins.cpp" >build/pins/verilate.log 2>&1 || { tail -40 build/pins/verilate.log; exit 1; }
make -j8 -C build/pins/obj -W "$PWD/pins.cpp" -f V$top.mk >build/pins/make.log 2>&1 || { tail -20 build/pins/make.log; exit 1; }
cd build/pins
python3 ../../vectors.py prepare ../$name.gray ../$name.edges
stdbuf -oL obj/V$top 2>uart-tx.bin | tee pins.log
python3 ../../vectors.py check ../$name.edges | tee -a pins.log
