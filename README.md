# RISC-V 2-Core Cache Coherence Verification

## Overview

This repository contains a RISC-V dual-core coherence model and a UVM-based verification environment. The design models two RISC-V cores sharing a coherent bus, an L2 stub, and a DRAM model. The verification environment exercises the design using a set of directed and constrained-random sequences that target MOESI and ACE coherence behavior.

## Key Features

- Dual-core RISC-V cache coherence system
- Shared bus arbitration and snoop protocol
- L2 cache stub with DRAM interface
- DRAM transaction model
- UVM environment with agent, monitor, driver, sequencer, scoreboard, and coverage
- Structured base test sequence that exercises coherence transitions and stress scenarios

## Top-Level Modules

- `riscv_2core_top` (in `design.sv`)
  - Instantiates two `riscv_core` instances
  - Connects cores to a shared bus (`shared_bus.v`)
  - Connects shared bus to an L2 stub (`11_l2_stub.v`)
  - Connects L2 stub to DRAM model (`12_dram_model.v`)

- `tb_top` (in `tb_top.sv`)
  - Top-level testbench module
  - Instantiates the design under test
  - Instantiates and connects `bus_if` interface
  - Starts UVM test `base_test`
  - Dumps waveform data to `dump.vcd`

## Design Files

- `01_pc.v` - Program counter logic
- `02_imem.v` - Instruction memory
- `03_decoder.v` - Instruction decoder
- `04_regfile.v` - Register file implementation
- `05_alu.v` - ALU logic
- `06_control_unit.v` - CPU control unit
- `07_l1_cache.v` - L1 cache model
- `08_risc_core_top.v` - RISC-V core wrapper and connections
- `shared_bus.v` - Shared bus and snoop logic
- `11_l2_stub.v` - Simplified L2 cache stub
- `12_dram_model.v` - DRAM request/response model
- `moesi_fsm.sv` - MOESI coherence state machine
- `ace_fsm.sv` - ACE protocol extensions
- `phantom_classifier.v` - Additional coherence classification logic

## Verification Files

- `tb_top.sv` - Top-level UVM testbench module
- `bus_if.sv` - Virtual interface used by the UVM agent
- `agent.sv` - UVM agent containing sequencer, driver, and monitor
- `environment.sv` - UVM environment instantiating the agent, scoreboard, and coverage
- `test.sv` - `base_test` UVM test definition
- `transaction.sv` - Transaction class definitions
- `sequence.sv` - Sequence definitions for coherence scenarios
- `sequencer.sv` - UVM sequencer
- `driver.sv` - UVM driver implementing bus transactions
- `monitor.sv` - UVM monitor observing bus activity
- `scoreboard.sv` - UVM scoreboard checking correctness
- `coverage.sv` - Coverage collector module
- `coherence.f` - File list for simulation compilation order

## Running Simulation

The repository includes `run.sh`, which sets up environment variables and launches a simulation using Cadence Xcelium (`xrun`). The script compiles `design.sv`, `testbench.sv`, and the UVM library.

### Typical command

```bash
./run.sh
```

### Notes

- `run.sh` is written for a Linux-like environment and depends on the `xcelium` toolchain.
- The script expects an installed UVM package and the `xrun` simulator.
- Simulation outputs include `dump.vcd`, simulator logs, and `result.zip`.

## Testbench Behavior

- Clock: 10 ns period (`#5` toggling)
- Reset: asserted for 20 ns
- UVM test started with `run_test("base_test")`
- UVM configuration sets the `bus_if` virtual interface
- Waveforms are dumped with `$dumpfile("dump.vcd")` and `$dumpvars(0, tb_top);`

## Design Notes

- The dual-core topology is driven by a UVM interface that can enable UVM-driven memory operations for either core.
- The `shared_bus` module arbitrates requests and forwards snoop signals to both cores.
- The `l2_stub` module currently uses a simplified interface and connects to the DRAM model to emulate memory latency.
- The verification test sequence covers both directed and constrained-random scenarios to exercise coherence transitions, upgrade paths, sharing behavior, and ACE threshold conditions.

## Contact

For questions about this repository or to extend the design, inspect the UVM components and sequence definitions in `agent.sv`, `environment.sv`, and `test.sv`.
