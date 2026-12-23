#!/usr/bin/env bash
# Package only after successful offline route and simulation.
set -euo pipefail
cd "$(dirname "$0")"
src=${E04_SOURCE:-/mnt/d/develop/智能芯片/e203/e203_peripheral_example}
export PYTHONPATH="$src/sim/e04/build/fpga-tools/packages"
export PATH="$PYTHONPATH/bin:$PATH"
export PYTHONDONTWRITEBYTECODE=1
python3 check_route.py
grep -q 'PASS E203 UART' build/uart-check.log
grep -q 'PASS E203 32 blocks CRC32' build/pin-check.log
cmp build/noise.edges build/pins/build/soc.edges
gowin_pack -d GW5A-25A --sspi_as_gpio -o build/canny_25k.fs build/route.json
python3 bundle.py
python3 build/ready/acceptance.py
sha256sum build/ready/canny_25k.fs build/canny_25k.zip
