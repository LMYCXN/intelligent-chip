#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
src=${E04_SOURCE:-/mnt/d/develop/智能芯片/e203/e203_peripheral_example}
export PYTHONPATH="$src/sim/e04/build/fpga-tools/packages"
export PATH="$PYTHONPATH/bin:$PATH"
export YOWASP_CACHE_DIR="$PWD/../baseline/sim/e04/build/cache"
export PYTHONDONTWRITEBYTECODE=1
mkdir -p build
yowasp-yosys -q -p 'read_verilog dock_echo.v; synth_gowin -top dock_echo -family gw5a -json build/echo.json'
yowasp-nextpnr-himbaechel-gowin --device GW5A-LV25MG121NC1/I0 --vopt sspi_as_gpio --vopt family=GW5A-25A --vopt cst=dock_echo.cst --json build/echo.json --write build/routed.json -q
gowin_pack --sspi_as_gpio -d GW5A-25A -o build/dock_echo.fs build/routed.json
sha256sum build/dock_echo.fs
