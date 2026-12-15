.DEFAULT_GOAL := test
.DELETE_ON_ERROR:
.PHONY: test rtl cosim firmware fpga
.SECONDARY: build/counter.bin build/counter_sim.bin

ROOT := ../..
BSP := $(ROOT)/firmware/hello_world/src/bsp/hbird-e200
LOCAL_TOOLS := $(ROOT)/tools/riscv-ubuntu/sysroot/usr/bin
RISCV_PREFIX ?= $(if $(wildcard $(LOCAL_TOOLS)/riscv64-unknown-elf-gcc),$(LOCAL_TOOLS)/)riscv64-unknown-elf-
RISCV_ARCH ?= rv32ima
GCC := $(RISCV_PREFIX)gcc
OBJCOPY := $(RISCV_PREFIX)objcopy
SIZE := $(RISCV_PREFIX)size
IVERILOG ?= iverilog
VVP ?= vvp
PYTHON ?= python3

FPGA_PACKAGES := $(CURDIR)/build/fpga-tools/packages
ifneq ($(wildcard $(FPGA_PACKAGES)/bin/yowasp-yosys),)
export PYTHONPATH := $(FPGA_PACKAGES)$(if $(PYTHONPATH),:$(PYTHONPATH))
export YOWASP_CACHE_DIR ?= $(CURDIR)/build/fpga-tools/cache
YOSYS ?= $(FPGA_PACKAGES)/bin/yowasp-yosys
NEXTPNR ?= $(FPGA_PACKAGES)/bin/yowasp-nextpnr-himbaechel-gowin
GOWIN_PACK ?= $(FPGA_PACKAGES)/bin/gowin_pack
else
YOSYS ?= yosys
NEXTPNR ?= nextpnr-himbaechel
GOWIN_PACK ?= gowin_pack
endif

START := $(BSP)/env/start.S
LINK := $(BSP)/env/link_itcm.lds
FIRMWARE := $(ROOT)/firmware/e04_counter/main.c
HEADERS := $(wildcard $(BSP)/env/*.h $(BSP)/include/headers/*.h $(BSP)/include/headers/devices/*.h)
FW_FLAGS := -B$(RISCV_PREFIX) -march=$(RISCV_ARCH) -mabi=ilp32 -O2 -g -Wall -Wextra \
    -ffreestanding -fno-pic -fno-pie -nostdlib -DE04_FREESTANDING \
    -ffunction-sections -fdata-sections -Wl,--gc-sections -T $(LINK) \
    -I $(BSP)/env -I $(BSP)/include
RTL_CORE := $(wildcard $(ROOT)/rtl/core/*.v)
RTL_IP := $(wildcard $(ROOT)/rtl/ip/*.v)
BOARD_CORE := $(filter-out $(ROOT)/rtl/core/e203_clk_unit.v,$(RTL_CORE))
BOARD_TOP := $(ROOT)/rtl/board/e04_tang_primer_25k.v
HEXTOOL := $(ROOT)/tools/makehex64/makehex64.py
BOARD := e04_tang_primer_25k
CST := $(ROOT)/gowin_prj/$(BOARD).cst
SDC := $(ROOT)/gowin_prj/$(BOARD).sdc
FPGA_DEVICE := GW5A-LV25MG121NC1/I0
FPGA_FAMILY := GW5A-25A

test: rtl cosim

rtl: build/icb.vvp
	$(VVP) $<

cosim: build/cosim.vvp build/counter_sim.hex
	$(VVP) $<

firmware: build/counter.hex
	$(SIZE) build/counter.elf

fpga: build/$(BOARD).fs

build:
	mkdir -p $@

build/counter_sim.elf: SIM_FLAGS = -DE04_DEBOUNCE_CYCLES=512 -DE04_SCAN_CYCLES=64
build/counter.elf build/counter_sim.elf: $(START) $(FIRMWARE) $(LINK) $(HEADERS) Makefile | build
	$(GCC) $(FW_FLAGS) $(SIM_FLAGS) $(START) $(FIRMWARE) -o $@

build/%.bin: build/%.elf
	$(OBJCOPY) -O binary $< $@

build/%.hex: build/%.bin $(HEXTOOL)
	$(PYTHON) $(HEXTOOL) $< $@ --depth 2048

build/icb.vvp: tb_e04_icb.sv $(ROOT)/rtl/ip/e04_display_icb.v Makefile | build
	$(IVERILOG) -g2012 -Wall -s tb_e04_icb -o $@ $(filter-out Makefile,$^)

build/cosim.vvp: tb_e04_soc.sv $(BOARD_TOP) $(BOARD_CORE) $(RTL_IP) Makefile | build
	@echo 'Compiling the E203 SoC testbench'
	@$(IVERILOG) -g2012 -s tb_e04_soc -I $(ROOT)/rtl/core -DE04_25K_ONLY \
	    '-DE203_ITCM_INIT_FILE="build/counter_sim.hex"' -o $@ $(filter-out Makefile,$^)

build/$(BOARD).json: $(BOARD_TOP) $(BOARD_CORE) $(RTL_IP) build/counter.hex Makefile
	@echo 'Synthesizing for Tang Primer 25K'
	@$(YOSYS) -Q -qq -l build/synth.log -p 'read_verilog -sv -I$(ROOT)/rtl/core -DE04_25K_ONLY -DE203_ITCM_INIT_FILE="build/counter.hex" $(BOARD_TOP) $(BOARD_CORE) $(RTL_IP); synth_gowin -top $(BOARD) -family gw5a -nolutram -json $@'

build/$(BOARD)_pnr.json: build/$(BOARD).json $(CST) $(SDC)
	$(NEXTPNR) --device $(FPGA_DEVICE) --vopt family=$(FPGA_FAMILY) --vopt cst=$(CST) \
	    --vopt sspi_as_gpio --freq 50 --sdc $(SDC) --router router2 \
	    --json $< --write $@ --report build/timing.json --log build/pnr.log -q

build/$(BOARD).fs: build/$(BOARD)_pnr.json
	$(GOWIN_PACK) -d $(FPGA_FAMILY) --sspi_as_gpio -o $@ $<
