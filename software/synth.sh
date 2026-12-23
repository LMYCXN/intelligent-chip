#!/usr/bin/env bash
# Synthesis only. No programmer or USB access.
set -euo pipefail
cd "$(dirname "$0")"
bash build.sh
src=${E04_SOURCE:-/mnt/d/develop/智能芯片/e203/e203_peripheral_example}
export PYTHONPATH="$src/sim/e04/build/fpga-tools/packages"
export YOWASP_CACHE_DIR="$PWD/build/cache"
export PATH="$PYTHONPATH/bin:$PATH"
rtl=../baseline/rtl
files=()
for f in "$rtl"/core/*.v; do
    [[ $f == */e203_clk_unit.v ]] || files+=("$f")
done
top=e04_tang_primer_25k
cat ../baseline/gowin_prj/$top.cst > build/canny.cst
grep '"uart_' ../bringup/dock_echo.cst >> build/canny.cst
yowasp-yosys -Q -qq -l build/synth.log -p "read_verilog -sv -I$rtl/core -DE04_25K_ONLY -DCNY_UART -DE203_ITCM_INIT_FILE=\"build/canny.hex\" $rtl/board/$top.v ${files[*]} $rtl/ip/*.v; synth_gowin -top $top -family gw5a -nolutram -json build/canny.json"
tail -45 build/synth.log
