# Sort Block - Formal Verification Project

## Project Overview

This project contains the RTL implementation and formal verification environment for a hardware sorting block.

The block has:

- Input AXI Stream interface: ain
- Output AXI Stream interface: aout

Control and status behavior:

- sort_dir = 1: sort in ascending order
- sort_dir = 0: sort in descending order
- dup_nums: reports how many duplicate values are present in the sorted sequence

## Interface Specification

### AXI Stream Signals

Both stream interfaces use only:

- tvalid
- tready
- tdata
- tlast

### Data Format

- tdata is 32 bits wide
- Two 16-bit numbers are transferred per cycle:
- tdata[31:16]: upper 16-bit number
- tdata[15:0]: lower 16-bit number

### Input Path

The input stream provides an unsorted sequence of 1024 numbers to the hardware block.

![AXI Block Diagram](image_0.png)

![Input Interface](image_1.png)

### Output Path

The output stream provides:

- The sorted sequence
- Duplicate count indication via dup_nums

![Output Interface](image_2.png)

## Functional Requirements

The implementation must provide:

- Hardware block implementation for stream-based sorting
- Formal verification environment that proves implementation correctness

The block implementation sorts two data points simultaneously (two values per cycle).

## Sorting Algorithm

The RTL uses Odd-Even Transposition Sort.

Algorithm notes:

- N sorting passes are used
- Even and odd compare/swap passes alternate
- Adjacent pairs are processed in parallel within a pass
- For formal verification, a small N is used (default N = 8)
- For synthesis target behavior, N can be set to 1024

## Repository Structure

- sort_block.sv: RTL design
- sort_block_assertions.sv: formal assumptions, assertions, and cover properties
- sort_block_bind.sv: bind directive connecting assertions to RTL
- jasper_formal_run.tcl: JasperGold run script

## Formal Verification Run

Run JasperGold with:

```tcl
jg jasper_formal_run.tcl
```

The script performs:

- SystemVerilog analysis
- Top-level elaboration
- Clock/reset setup
- Prove of all properties
