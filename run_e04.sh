#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
src=${E04_SOURCE:-/mnt/d/develop/智能芯片/e203/e203_peripheral_example}
if [[ ! -d baseline ]]; then
  mkdir baseline
  (cd "$src" && cp --parents -r LICENSE rtl firmware/e04_counter firmware/hello_world/src/bsp/hbird-e200/{env,include} tools/makehex64/makehex64.py gowin_prj/e04_tang_primer_25k.{cst,sdc} sim/e04/{Makefile,tb_e04_*.sv} "$OLDPWD/baseline/")
fi
mkdir -p logs baseline/sim/e04/build
export PYTHONDONTWRITEBYTECODE=1
export PYTHONPATH="$src/sim/e04/build/fpga-tools/packages"
export YOWASP_CACHE_DIR="$PWD/baseline/sim/e04/build/cache"
export PATH="$PYTHONPATH/bin:$PATH"
prefix="$src/tools/riscv-ubuntu/sysroot/usr/bin/riscv64-unknown-elf-"
opts=("RISCV_PREFIX=$prefix" "YOSYS=yowasp-yosys" "NEXTPNR=yowasp-nextpnr-himbaechel-gowin" "GOWIN_PACK=gowin_pack")
run() {
  echo "make -B -C baseline/sim/e04 ${opts[*]} $*"
  make -B -C baseline/sim/e04 "${opts[@]}" "$@"
}
run test firmware 2>&1 | tee logs/test.log
grep -q 'PASS E04 SoC' logs/test.log
run fpga 2>&1 | tee logs/fpga.log
cd baseline/sim/e04/build
sha256sum counter.hex e04_soc.vcd e04_tang_primer_25k.fs timing.json pnr.log > ../../../../logs/sha256.txt
