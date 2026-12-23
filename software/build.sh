#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
gcc -std=c11 -Wall -Wextra -Werror -O2 -DHOST main.c reference.c -o build/model
src=${E04_SOURCE:-/mnt/d/develop/智能芯片/e203/e203_peripheral_example}
prefix=${RISCV_PREFIX:-$src/tools/riscv-ubuntu/sysroot/usr/bin/riscv64-unknown-elf-}
bsp=../baseline/firmware/hello_world/src/bsp/hbird-e200
image=${IMAGE:-canny}
"${prefix}gcc" -B"$prefix" -march=rv32ima -mabi=ilp32 -O2 -Wall -Wextra -Werror \
    -DUART_DIVISOR="${UART_DIVISOR:-216}" \
    -ffreestanding -fno-pic -fno-pie -nostdlib -DE04_FREESTANDING \
    -T "$bsp/env/link_itcm.lds" -I "$bsp/env" -I "$bsp/include" \
    "$bsp/env/start.S" main.c -o "build/$image.elf"
"${prefix}size" "build/$image.elf"
"${prefix}objcopy" -O binary "build/$image.elf" "build/$image.bin"
python3 ../baseline/tools/makehex64/makehex64.py "build/$image.bin" "build/$image.hex" --depth 2048
