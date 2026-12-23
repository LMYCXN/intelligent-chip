#!/usr/bin/env bash
# Offline layout only. Run synth.sh first.
set -euo pipefail
cd "$(dirname "$0")"
src=${E04_SOURCE:-/mnt/d/develop/智能芯片/e203/e203_peripheral_example}
export PYTHONPATH="$src/sim/e04/build/fpga-tools/packages"
export YOWASP_CACHE_DIR="$PWD/build/cache"
export PATH="$PYTHONPATH/bin:$PATH"
yowasp-nextpnr-himbaechel-gowin --device GW5A-LV25MG121NC1/I0 \
    --vopt family=GW5A-25A --vopt cst=build/canny.cst --vopt sspi_as_gpio \
    --freq 50 --sdc ../baseline/gowin_prj/e04_tang_primer_25k.sdc --router router2 \
    --json build/canny.json --write build/route.json --report build/timing.json \
    --log build/route.log -q
