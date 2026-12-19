# ============================================================
# Makefile — RV32I Pipelined Core (Verilator 5+)
# ============================================================
VERILATOR  = verilator
PYTHON     ?= python3
TOP_MODULE ?= tb_core
# ---- Build-time options (each combination gets its own build dir) ----
# PRED=dynamic (default): 2-bit BHT + BTB.  PRED=static: always not-taken.
# CACHE=on (default): TLB + D-cache.        CACHE=off: no TLB/cache, every
#                                           load/store pays MEM_LAT cycles.
# MEM_LAT   : extra cycles per backing-memory access (0 + CACHE=off = ideal memory)
# SETS/ASSOC: cache geometry (ASSOC 1 = direct-mapped, 2 = 2-way)
# TLB       : TLB entries     PAGE_BITS: log2(page size)
PRED      ?= dynamic
CACHE     ?= on
MEM_LAT   ?= 3
SETS      ?= 16
ASSOC     ?= 1
TLB       ?= 8
PAGE_BITS ?= 8
# COV=on : build with Verilator --coverage (writes coverage.dat, see sw/cov_regress.py)
COV       ?= off

VDEFS = +define+MEM_LATENCY=$(MEM_LAT) +define+CACHE_SETS=$(SETS) \
        +define+CACHE_ASSOC=$(ASSOC) +define+TLB_ENTRIES=$(TLB) +define+PAGE_BITS=$(PAGE_BITS)
ifeq ($(PRED),static)
  VDEFS += +define+STATIC_BP
endif
ifeq ($(CACHE),off)
  VDEFS += +define+NO_CACHE
endif
BUILD_DIR = obj_$(PRED)_$(CACHE)_L$(MEM_LAT)_S$(SETS)_A$(ASSOC)_T$(TLB)_P$(PAGE_BITS)
COVFLAGS =
MAINFLAGS = --binary
ifeq ($(COV),on)
  # Verilator 5.020's generated main() never writes coverage.dat, so use ours
  COVFLAGS  = --coverage
  MAINFLAGS = --cc --exe --build
  COVSRC    = sw/sim_main.cpp
  BUILD_DIR := $(BUILD_DIR)_COV
endif
SIM_BIN    = $(BUILD_DIR)/V$(TOP_MODULE)

PROGRAM    ?= tb/programs/sample_hazards.s
MAX_CYCLES ?= 1000
TRAP_VECTOR ?= 0x4

# List rv32i_pkg.sv first so all modules see shared types
RTL_SRCS = rtl/rv32i_pkg.sv \
           rtl/regfile.sv \
           rtl/alu.sv \
           rtl/imem.sv \
           rtl/dmem.sv \
           rtl/if_stage.sv \
           rtl/id_stage.sv \
           rtl/ex_stage.sv \
           rtl/mem_stage.sv \
           rtl/wb_stage.sv \
           rtl/hazard_unit.sv \
           rtl/branch_predictor.sv \
           rtl/cache.sv \
           rtl/tlb.sv \
           rtl/core_assertions.sv \
           rtl/core_top.sv

TB_SRCS  = tb/tb_core.sv

# Verilator 5 flags
VFLAGS = $(MAINFLAGS) --timing --trace --assert -Wall \
         --timescale 1ns/1ps \
         -Wno-DECLFILENAME -Wno-UNUSEDSIGNAL -Wno-UNUSEDPARAM \
         --top-module $(TOP_MODULE) \
         --Mdir $(BUILD_DIR) $(VDEFS) $(COVFLAGS)

.PHONY: all build test assemble clean print-bin

all: test

build: $(SIM_BIN)

$(SIM_BIN): $(RTL_SRCS) $(TB_SRCS) $(COVSRC)
	$(VERILATOR) $(VFLAGS) $(RTL_SRCS) $(TB_SRCS) $(COVSRC)

test: build
	$(PYTHON) sw/run_test.py $(PROGRAM) --sim $(SIM_BIN) --max-cycles $(MAX_CYCLES) --trap-vector $(TRAP_VECTOR)

assemble:
	$(PYTHON) sw/asm.py $(PROGRAM)

print-bin:
	@echo $(SIM_BIN)

clean:
	rm -rf obj_dir obj_* *.vcd retire_log.txt golden_log.txt coverage.dat coverage_report.md cov_annotate cov_runs
