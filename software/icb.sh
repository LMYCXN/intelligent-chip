#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build/ip
iverilog -g2012 -s icb_tb -o build/ip/test.vvp icb_tb.sv ../baseline/rtl/ip/cny*.v
cd build/ip
for name in "${@}"; do
    mkdir -p build
    python3 ../../vectors.py prepare ../$name.gray ../$name.edges
    echo "$name"
    vvp test.vvp
    cp build/canny.vcd "../$name.vcd"
done
