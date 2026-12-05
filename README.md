# Predictive DVFS Controller (SystemVerilog)

A compact RTL demonstration of demand-aware dynamic voltage and frequency scaling (DVFS) for a memory-interface-style controller. It observes incoming work and queued backlog, selects one of three operating points, and sequences a change only after issued traffic drains.

> **Scope:** This is a behavioral controller exercise, not a production DVFS or LPDDR controller. It does not generate memory commands or clocks, control a physical voltage rail, perform PHY training, or measure power.

## What it demonstrates

- An eight-cycle observation window on a fixed reference clock.
- Demand estimation from the larger of recent accepted requests and the current queue depth.
- Three operating points: `LOW`, `MID`, and `HIGH`.
- Safe transition sequencing: drain traffic first; raise voltage before increasing frequency; lower frequency before lowering voltage.
- Handshakes that keep traffic paused until each transition step is acknowledged.

## Operating-point selection

Defaults are configurable through module parameters:

| Operating point | Selection rule (default parameters) |
| --- | --- |
| `LOW` | Demand below `MID_MIN` (3) |
| `MID` | Demand from 3 through 6 |
| `HIGH` | Demand of 7 or more (`HIGH_MIN`) |

`demand = max(arrivals_in_window, queued)`. The arrival count includes a request accepted on the final cycle of the window.

## Transition sequence

The controller pauses issue requests and waits for `drained` before changing the operating point.

- **Speed up:** `DRAIN` → voltage request / `voltage_done` → PHY request / `phy_done` → resume.
- **Slow down:** `DRAIN` → PHY request / `phy_done` → voltage request / `voltage_done` → resume.

`target_opp` holds the requested destination; `active_opp` changes only after the required acknowledgments. The testbench models these handshakes—it does not model real regulator settling time or PHY relock behavior.

## Run the simulation

Install [Icarus Verilog](https://iverilog.fandom.com/wiki/Installation_Guide), then run from the project directory:

```sh
iverilog -g2012 -s tb_dvfs_demo -o dvfs_sim dvfs_demo.sv tb_dvfs_demo.sv
vvp dvfs_sim
```

The testbench prints `PASS` messages and writes `dvfs.vcd`. Open the VCD in GTKWave and inspect `target_opp`, `active_opp`, `issue_enable`, `drained`, `voltage_req`, `voltage_done`, `phy_req`, and `phy_done`.

The testbench checks a HIGH speed-up with a final-cycle arrival, drain gating, voltage-before-clock ordering, acknowledgment waits, and a backlog-driven downshift to MID with clock-before-voltage ordering. It also has a simulation timeout.

## Project files

| File | Purpose |
| --- | --- |
| `dvfs_demo.sv` | Parameterized DVFS controller RTL |
| `tb_dvfs_demo.sv` | Self-checking SystemVerilog testbench |
| `presentation.pptx` | Editable project presentation |
| `presentation.pdf` | Shareable presentation export |

## Possible next steps

- Add timeout and fault-recovery behavior for missing acknowledgments.
- Synchronize asynchronous completion signals and define reset behavior for integrated hardware.
- Connect the controller to a protocol-aware memory/PHY transition sequence.
- Verify more threshold boundaries, parameter settings, and simultaneous traffic conditions.
- Evaluate the design with synthesis, timing analysis, and measured power/performance data.
