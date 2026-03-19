# =============================================================================
# Sort Block - JasperGold TCL script for formal verification
# =============================================================================
#
# Runs formal verification of the sort_block design with SVA assertions.
#
# Configuration:
#   - N  = 8  (small value for FV, 1024 for synthesis)
#   - DW = 16 (data width)
#   - Odd-even transposition sort: 8 passes for 8 elements
#   - Total depth: ~17 cycles (IDLE + LOAD + SORT + CALC + OUTPUT)
#
# Usage:
#   jg jasper_formal_run.tcl
# =============================================================================

clear -all

# --- Analyze source files (SystemVerilog 2009) ---
analyze -sv09 sort_block.sv
analyze -sv09 sort_block_assertions.sv
analyze -sv09 sort_block_bind.sv

# --- Elaborate with default parameters (N=8, DW=16) ---
elaborate -top sort_block

# --- Configure clock and reset ---
clock clk
reset ~rst_n

# --- Configure proving engine ---
set_prove_time_limit 300s

# --- Run all properties (background prove) ---
prove -bg -all
