#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
bash build.sh
rtl=../baseline/rtl
files=()
for f in "$rtl"/core/*.v; do
    [[ $f == */e203_clk_unit.v ]] || files+=("$f")
done
cat ../baseline/gowin_prj/e04_tang_primer_25k.cst > build/canny.cst
grep '"uart_' ../bringup/dock_echo.cst >> build/canny.cst
iverilog -g2012 -s uart_tb -I "$rtl/core" -DE04_25K_ONLY -DCNY_UART \
    '-DE203_ITCM_INIT_FILE="build/canny.hex"' -o build/uart.vvp \
    uart_tb.sv "$rtl/board/e04_tang_primer_25k.v" "${files[@]}" "$rtl"/ip/*.v
vvp build/uart.vvp
