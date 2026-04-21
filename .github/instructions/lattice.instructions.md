---
applyTo: "**/*.rdf,**/*.pdc,**/*.lpf,**/*.sty,**/radiant/**,**/propel/**,**/*lattice*"
description: "Use when working with Lattice FPGA tools (Radiant, Propel), Lattice constraint files (.pdc, .lpf), or targeting Nexus/iCE40/ECP5/MachXO/CertusPro devices."
---

# Lattice FPGA Tools — Radiant & Propel

## Tool References

| Tool | CLI | Purpose |
|---|---|---|
| Radiant | `radiantc`, `synthesis`, `map`, `par`, `bitstream` | Synthesis, P&R, bitstream for Nexus/CertusPro |
| Propel | `propelc` | SoC builder — RISC-V soft cores, AXI interconnect, peripheral IP |
| Programmer | `pgmtool` | Device programming via USB/JTAG |
| Reveal | `revealc` | On-chip debug / logic analyzer insertion |
| Power Calculator | `pwrcalc` | Static + dynamic power estimation |

## Radiant Project Flow

1. **Create project** — `radiantc -cmd "prj_create -name <name> -dev <device>"`
2. **Add sources** — `prj_add_source <file.sv>`
3. **Set constraints** — `.pdc` (physical) and `.sdc` (timing) in `constraint/` folder
4. **Synthesize** — Synplify Pro or Lattice Synthesis Engine (LSE)
5. **Map + Place & Route** — `map` then `par`
6. **Bitstream** — `bitstream -format <bin|bit|mcs>`
7. **Program** — `pgmtool` with cable auto-detect

## Propel SoC Flow

1. **Create SoC design** — select soft CPU (RISC-V), add peripherals
2. **Generate** — produces RTL wrapper + address map + BSP headers
3. **Integrate** — merge generated RTL with user logic in Radiant project
4. **Build firmware** — compile C/C++ against generated BSP with RISC-V GCC

## Constraint Files

| Extension | Purpose | Example |
|---|---|---|
| `.pdc` | Physical Design Constraints (pin, I/O standard) | `ldc_set_location -site {A5} [get_ports clk]` |
| `.lpf` | Logical Preference File (legacy, ECP5/MachXO) | `LOCATE COMP "clk" SITE "A5";` |
| `.sdc` | Timing constraints (shared with Synopsys format) | `create_clock -period 10.0 [get_ports clk]` |

## Device Family Quick Reference

| Family | Architecture | Radiant Support | Open-Source Alt |
|---|---|---|---|
| Nexus (CertusPro-NX, CrossLink-NX) | 28nm FD-SOI | Yes | Partial (Project Oxide) |
| ECP5 | 40nm | Radiant or Diamond | Full (Project Trellis + nextpnr-ecp5) |
| iCE40 | 40nm | Diamond only | Full (Project IceStorm + nextpnr-ice40) |
| MachXO2/3 | 65nm/40nm | Radiant or Diamond | Partial (Project MachXO2) |

## Coding Rules for Lattice Targets

- Prefer `(* syn_ramstyle = "block_ram" *)` for BRAM inference on Nexus
- Use `GSR` module explicitly if global set/reset is needed (Nexus does not auto-infer)
- Lattice Synplify: use `syn_keep`, `syn_preserve` attributes (not Xilinx `KEEP`)
- For ECP5 open-source flow: avoid vendor primitives, use portable RTL + `nextpnr-ecp5`
- Propel-generated modules: do NOT edit generated files — override in wrapper

## Integration with Existing FPGA Skill

This instruction extends the base FPGA emulation domain. When both trigger:
- Use **this file** for Lattice-specific device targeting, constraints, and tool commands
- Use **fpga.instructions.md** for general FPGA prototyping flow, sign-off criteria, and loop-back rules

## Lattice Radiant Project Generation Skill

For full Radiant project creation (Tcl script, constraints, synthesis, bitstream):
use the **lattice-radiant** skill at `.github/skills/lattice-radiant/`.
Invoke via `/lattice-radiant` in chat or let it auto-load when asking to create
a Radiant project, generate constraints for a Lattice device, or run the Radiant flow.
