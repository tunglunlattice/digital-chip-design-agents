---
name: lattice-radiant
description: >
  Generate a complete Lattice Radiant FPGA project from RTL sources — Tcl project
  creation, constraint scaffolding (.pdc/.sdc), synthesis with Synplify Pro or LSE,
  map, place-and-route, timing analysis, bitstream generation, and programming.
  Use when targeting Lattice Nexus, CertusPro-NX, CrossLink-NX, ECP5, MachXO2/3,
  or iCE40 devices via Radiant. Also covers Reveal debug insertion and Propel SoC
  integration.
argument-hint: 'Provide: design name, top module, device/package, target frequency, RTL file list, target board (optional)'
tool-references:
  - ./assets/extract_pins.tcl
  - ./assets/generate_pdc.tcl
  - ./assets/board_maps/
---

# Skill: Lattice Radiant Project Generation

## When to Use
- Creating a new Lattice Radiant FPGA project from scratch
- Porting existing RTL to a Lattice device
- Generating constraint files (.pdc, .sdc) for Lattice targets
- **Ingesting board/device pin documentation to generate validated .pdc files**
- Running the full flow from synthesis through bitstream generation
- Running Radiant synthesis, map, P&R, and bitstream from Tcl
- Adding Reveal debug probes to a Lattice design
- Integrating Propel SoC IP with user RTL in Radiant

---

## Locating `radiantc`

Radiant must be found before running. Search in order:

| OS | Default Install Path |
|---|---|
| Windows | `C:\lscc\radiant\<version>\bin\nt64\radiantc.exe` |
| Linux | `/usr/local/lscc/radiant/<version>/bin/lin64/radiantc` |
| macOS | Not supported by Lattice |

**Auto-detection strategy (implement in Tcl or shell wrapper):**
1. Check if `radiantc` is already in PATH
2. Check `RADIANT_HOME` environment variable
3. Probe `C:\lscc\radiant\*\bin\nt64\radiantc.exe` (Windows) or `/usr/local/lscc/radiant/*/bin/lin64/radiantc` (Linux)
4. If multiple versions found, use the newest (highest version directory)

**CLI usage** — `radiantc` is a Tcl shell (actual binary: `pnmainc`):
```
radiantc [<tcl_script>]              # batch mode — run script and exit
radiantc -cmd "<tcl_command>"        # single command mode
radiantc -log <logname> <script>     # batch with logging to <logname>.log.<pid>
radiantc                             # interactive Tcl shell
```

---

## Procedure

### Step 1 — Gather Inputs

Collect from the user (ask if not provided):

| Input | Required | Example |
|---|---|---|
| Design name | Yes | `my_fifo_proj` |
| Top module | Yes | `my_fifo` |
| Device string | Yes | `LIFCL-40-9BG400C` (CertusPro-NX) |
| Target frequency (MHz) | Yes | `100` |
| RTL source files | Yes | `rtl/my_fifo.sv` |
| Target board | Recommended | `crosslinknx_eval` / `certuspronx_versa` / custom |
| Pin assignments | See below | Board map CSV, pasted table, or existing `.pdc` |
| Synthesis engine | No | `synplify` (default) or `lse` |
| Propel SoC | No | `true` if integrating soft CPU |
| Full bitstream? | No | `true` = synth+map+par+bit; `false` = synth only |

### Device String Quick Reference

| Board / Device | Device String | Family |
|---|---|---|
| CertusPro-NX Versa (eval) | `LIFCL-40-9BG400C` | Nexus |
| CrossLink-NX (eval) | `LIFCL-17-8SG72C` | Nexus |
| ECP5 Versa | `LFE5U-45F-8BG381C` | ECP5 |
| ECP5-5G Versa | `LFE5UM5G-45F-8BG381C` | ECP5 |
| iCE40 UltraPlus Breakout | `iCE40UP5K-SG48I` | iCE40 |
| MachXO3LF Starter | `LCMXO3LF-6900C-5BG256C` | MachXO3 |

### Step 1b — Ingest Pin Mapping (Required for Bitstream)

**This step converts board/device documentation into a validated .pdc file.**
If the user only wants synthesis, skip to Step 2 (no .pdc needed).

#### Pin Data Sources (in order of preference)

1. **Pre-built board map file** — Use one of the included CSV maps:
   - [crosslinknx_eval_lifcl40.csv](./assets/board_maps/crosslinknx_eval_lifcl40.csv)
   - [certuspronx_versa_lfcpnx100.csv](./assets/board_maps/certuspronx_versa_lfcpnx100.csv)
   - [TEMPLATE.csv](./assets/board_maps/TEMPLATE.csv) (blank template)

2. **User-provided documentation** — The user pastes or uploads:
   - A board schematic PDF excerpt showing FPGA ball assignments
   - A pin table from a user guide (text, CSV, or Markdown table)
   - A datasheet pinout table
   - An existing `.pdc`, `.lpf`, or `.ucf` file from another tool

3. **IBIS package file** (device pinout without board info) — Extract all
   available I/O pins from Radiant's built-in database:
   ```
   tclsh extract_pins.tcl <RADIANT_HOME>/cae_library/ibis/<device-package>.pkg csv
   ```
   This gives all ball locations but NOT board-level connections. You still need
   to know which balls connect to LEDs, buttons, clocks, etc. on your board.

4. **Radiant Pin Planner** (GUI) — Open the project in Radiant GUI and use
   View → Pin Planner to interactively assign pins. Export with File → Export →
   Pin Planner Data.

#### Pin Map CSV Format

Board maps use a simple CSV format. Each row maps a board-level signal name to
a physical ball location:

```csv
signal,ball,io_type,bank,description
CLK_12MHZ,L13,LVCMOS33,1,12MHz oscillator
RSTN,G14,LVCMOS33,0,Push button (active low)
LED0,E17,LVCMOS33,0,User LED D5
LED1,F13,LVCMOS33,0,User LED D8
UART_TX,G15,LVCMOS33,0,FTDI UART TX
UART_RX,G14,LVCMOS33,0,FTDI UART RX
```

**Column definitions:**

| Column | Description |
|---|---|
| `signal` | Board-level signal name (arbitrary, used for cross-reference) |
| `ball` | Package ball location (e.g., `L13`, `E17`) — MUST match device package |
| `io_type` | LVCMOS33, LVCMOS25, LVCMOS18, LVCMOS12, LVDS, SSTL18, etc. |
| `bank` | I/O bank number (0-8) — all signals in same bank share VCCIO voltage |
| `description` | Human-readable description (connector, LED name, etc.) |

#### Port-to-Signal Mapping

After the board map exists, create a port list that maps RTL top-level ports to
board signals:

```csv
port,direction,board_signal
clk,input,CLK_12MHZ
rst_n,input,RSTN
led[0],output,LED0
led[1],output,LED1
tx_data,output,UART_TX
rx_data,input,UART_RX
```

#### Generating the .pdc

Use the [generate_pdc.tcl](./assets/generate_pdc.tcl) tool:
```
tclsh generate_pdc.tcl <board_map.csv> <port_list.csv> constraint/<design_name>.pdc
```

This tool:
1. Cross-references port names against the board map
2. Validates all ball locations exist in the target package
3. Checks I/O bank voltage compatibility (catches DRC 71003018 early)
4. Generates commented, production-quality `.pdc`

#### Ingesting Documentation (When No CSV Exists)

When the user provides documentation instead of a CSV, parse it into the board
map CSV format. Common patterns to extract:

| Source Format | How to Parse |
|---|---|
| Schematic excerpt | Look for net labels on FPGA symbol pins; map net name → ball |
| Markdown/text table | Extract columns: signal name, pin/ball, I/O standard |
| Existing `.pdc` file | Parse `ldc_set_location -site {BALL} [get_ports NAME]` lines |
| Existing `.lpf` file (ECP5) | Parse `LOCATE COMP "NAME" SITE "BALL"` lines |
| Existing `.ucf` file (Xilinx) | Parse `NET "NAME" LOC = "BALL"` — re-map to Lattice balls |
| Pinout spreadsheet | Map column headers to CSV columns |

**CRITICAL validation after parsing:**
1. Every ball location MUST exist in the IBIS `.pkg` file for the target package
2. Ball names are case-sensitive (e.g., `E17` not `e17`)
3. Power/ground balls (VCC*, GND*) cannot be used for user I/O
4. Dedicated pins (JTAG, CONFIG, etc.) have restricted usage

#### I/O Bank Reference (Nexus Architecture)

| Bank | Side | Typical VCCIO | Notes |
|---|---|---|---|
| 0 | Right-top | 3.3V | General purpose I/O |
| 1 | Right-bottom | 3.3V / 1.8V | General purpose / SPI config |
| 2 | Right-middle | 1.8V | Dedicated for DPHY/MIPI on some devices |
| 3 | Bottom-right | 1.2V–1.8V | HSIO (high-speed differential) |
| 4 | Bottom-left | 1.2V–1.8V | HSIO (high-speed differential) |
| 5 | Bottom-mid | 1.2V–1.8V | HSIO |
| 6 | Left-bottom | 3.3V | General purpose I/O |
| 7 | Left-top | 3.3V | General purpose I/O |
| 8 | Top | 3.3V | General purpose (smaller bank) |

**Important:** Bank voltages are set by the VCCIO supply on the board, not by
the FPGA. The IO_TYPE in the `.pdc` must match the actual VCCIO voltage on your
board. Mismatches cause DRC error 71003018.

### Step 2 — Generate Project Tcl Script

Create `<design_name>.tcl` using the template at [./assets/radiant_project.tcl](./assets/radiant_project.tcl).

The Tcl script must:
1. Create the project with the target device
2. Add all RTL source files
3. Set the top module
4. Add constraint files (.pdc and .sdc) — `.pdc` is optional for synthesis-only runs
5. Select synthesis engine (Synplify Pro or LSE)
6. Run the flow stages with error checking between each

**Key Tcl commands** (Radiant Tcl console):

```tcl
# Project creation
prj_create -name "<name>" -impl "impl_1" -dev <device> -synthesis <synplify|lse>

# Add sources
prj_add_source <file.sv>

# Set top module
prj_set_impl_opt -impl "impl_1" top "<top_module>"

# Add constraints (only if pin assignments are known)
prj_add_source <timing.sdc>
prj_add_source <constraints.pdc>      ;# omit if running synthesis-only

# Run flow — check return code after each stage
prj_run_synthesis
prj_run_map
prj_run_par
prj_run_bitstream
```

**CRITICAL: Error handling between stages.** Each `prj_run_*` command can fail
silently in batch mode. Wrap each in a `catch` block or check the return value.
The Tcl template at [./assets/radiant_project.tcl](./assets/radiant_project.tcl)
includes proper error handling.

### Step 3 — Generate Physical Constraints (.pdc)

Create `constraint/<design_name>.pdc` using the template at [./assets/constraints.pdc](./assets/constraints.pdc).

**CRITICAL — Pin assignment validation rules (from real Radiant DRC):**

1. **Verify pin exists on the package.** Pin names are package-specific (BGA vs QFP
   vs WLCSP). The same device in different packages has completely different pin
   names. Error `71003010`: "port assigned to a nonexistent pin."
2. **Verify I/O bank compatibility.** Each I/O bank supports specific voltage levels.
   LVCMOS33 ports cannot go in 1.8V-only banks. Error `71003018`: "port cannot be
   placed in bank based on its IO settings."
3. **Avoid sysConfig-reserved pins.** Some pins are reserved for device
   configuration (SPI flash, JTAG, MSPI, etc.) depending on sysConfig settings.
   Error `52281034`: "Cannot lock port on pad which is taken per other location,
   sysConfig or prohibit attribute/constraint." Check the device datasheet
   "sysConfig Pins" table to identify reserved pins for your configuration mode.
4. **Use the Radiant Pin Planner** or the device datasheet pin table to get valid
   pin names. Do NOT guess pin locations.
5. **For synthesis-only or early prototyping: omit the `.pdc` entirely** and let
   Radiant auto-place. Add pin constraints only when targeting real hardware.

```tcl
# Nexus .pdc syntax — ONLY use validated pin names from the pin table
ldc_set_location -site {G15} [get_ports clk]
ldc_set_port -iobuf {IO_TYPE=LVCMOS33} [get_ports clk]
```

### Step 4 — Generate Timing Constraints (.sdc)

Create `constraint/<design_name>.sdc` using the template at [./assets/timing.sdc](./assets/timing.sdc).

**Lattice-specific SDC rules (from real Radiant warnings):**

1. Warning BW295 ("Forward annotation of clocks to input pins not allowed for
   this technology") is **informational and safe to ignore** — it is inherent to
   Nexus clock architecture when `create_clock` targets an input port. Radiant
   forward-annotates to driving pins automatically.
2. `set_input_delay` / `set_output_delay` are valid for data ports only — do not
   apply them to clock ports.
3. For unconstrained prototyping, a minimal `.sdc` with just `create_clock` and
   `set_false_path` for resets is sufficient.

```sdc
# Minimal SDC — works for all Lattice Nexus targets
create_clock -name clk -period 10.0 [get_ports clk]
set_false_path -from [get_ports rst_n]
```

### Step 5 — Run Radiant

Locate the `radiantc` executable (see "Locating radiantc" above), then:

```
radiantc <design_name>.tcl
```

Or step-by-step for debugging:

```
radiantc -cmd "prj_open <design_name>.rdf"
radiantc -cmd "prj_run_synthesis"
radiantc -cmd "prj_run_map"
radiantc -cmd "prj_run_par"
radiantc -cmd "prj_run_bitstream"
```

**Two-phase approach for new designs:**
1. **Phase 1 — Synthesis only:** Run with `.sdc` but without `.pdc` to validate
   RTL compiles, check EBR inference, and get utilization numbers.
2. **Phase 2 — Full flow:** Add validated `.pdc` pin assignments from Pin Planner,
   then run map → par → bitstream.

### Step 6 — Analyse Reports

After each stage, check:

| Stage | Report Location | Key Metric |
|---|---|---|
| Synthesis | `impl_1/synlog/<name>_impl_1_fpga_mapper.srr` | `@W:` and `@E:` lines, inferred RAMs, resource summary |
| Synthesis (top) | `impl_1/<name>_impl_1.srr` | Full Synplify log |
| Map | `impl_1/<name>_impl_1_map.mrp` (generated by Lattice `map` backend) | LUT/EBR/DSP/LRAM utilization, DRC errors |
| PAR | `impl_1/<name>_impl_1_par.par` | Routing completion percentage |
| Timing | `impl_1/<name>_impl_1.twr` | WNS, WHS per clock domain |
| Bitstream | `impl_1/<name>_impl_1.bit` | DRC errors from bitstream generation |
| Flow log | `impl_1/stdout.log` | Per-stage return codes, overall flow status |
| Job log | `impl_1/stdout_job.log` | JSON-structured: per-stage runtime, return codes |
| Radiant log | `build_log.log.<pid>` (if `-log` used) | Full Radiant + Synplify combined output |

**Synthesis report parsing — key patterns:**

| Pattern | Meaning |
|---|---|
| `@E:` | Error — must fix |
| `@W: FX107` | RAM read/write conflict check missing (see Known Warnings below) |
| `@W: BW295` | Clock forward-annotation not supported (fix SDC, see Step 4) |
| `Resource Usage Report` | Begins utilization summary section |
| `PDPSC16K: N` | N EBR blocks inferred (Nexus pseudo-dual-port 16K) |
| `LUT4: N` | N LUT4 primitives used |
| `FD1P3IX: N` | N flip-flops with clock enable and sync reset |
| `GSR: 1` | Global set/reset primitive inferred |
| `Mapper successful!` | Synplify map stage passed |

**Map/PAR error patterns (Lattice backend):**

| Error Code | Meaning | Fix |
|---|---|---|
| `71003010` | Pin does not exist on package | Check pin name against device datasheet/Pin Planner |
| `71003018` | I/O setting incompatible with bank | Change IO_TYPE or move to compatible bank |
| `52281034` | Pad reserved by sysConfig or other constraint | Check sysConfig mode; reassign to unreserved pin |
| `Errors found in user's design` | DRC failed — map will not produce output | Fix all errors and re-run |

### Step 7 — Program Device

```
pgmtool -cable auto -dev <device> -file impl_1/<name>.bit
```

Or for SPI flash programming:

```
pgmtool -cable auto -dev <device> -file impl_1/<name>.mcs -flashprog
```

---

## Known Synplify Warnings and Fixes

| Warning | Root Cause | Fix |
|---|---|---|
| `@W: FX107` — RAM does not have read/write conflict check | Synplify default: no simulation mismatch guard for simultaneous R/W to same address | Add `(* syn_ramstyle = "rw_check" *)` to the memory array, OR set `syn_rw_check_on_ram=1` in project Tcl. Only needed if RTL allows simultaneous R/W to the same address. |
| `@W: BW295` — Forward annotation of clocks to input pins | `create_clock` on input port — Lattice Nexus routes clocks through dedicated fabric, not annotatable from port | **Informational — safe to ignore.** This is inherent to Nexus clock architecture. Not caused by SDC error. |
| `@W: MT420` — Found inferred clock | Clock not explicitly constrained in SDC | Add `create_clock` for all clock ports |
| `@N: Can't find top module!` | Normal during VHDL syntax check pass | Informational only — ignore |

---

## Reveal Debug Insertion (Optional)

To add on-chip debug:

1. Create Reveal inserter project (`.rvl`):
   ```
   revealc -cmd "rvl_create -name debug"
   ```
2. Add probe signals (max 64 per trace group):
   ```
   rvl_add_probe -signal <signal_path> -trigger -data
   ```
3. Set sample depth (256, 512, 1024, ... up to EBR budget)
4. Re-run synthesis → map → par → bitstream (Reveal modifies the netlist)
5. Connect Reveal Analyzer GUI over JTAG to capture traces

---

## Propel SoC Integration (Optional)

When integrating Propel-generated SoC with user RTL:

1. Generate SoC in Propel → exports RTL + address map + BSP
2. In Radiant, add Propel output directory as source
3. User RTL connects to SoC AXI/Wishbone ports via wrapper
4. **Never edit Propel-generated files** — override behavior in wrapper module
5. BSP headers: `#include "bsp.h"` for register offsets in firmware

---

## Timing Closure Techniques (Lattice-Specific)

| Technique | When to Apply |
|---|---|
| Reduce clock frequency | First option when WNS < 0 |
| `(* syn_ramstyle = "block_ram" *)` | Force EBR inference for timing |
| `(* syn_keep = 1 *)` | Prevent optimization of timing-critical nets |
| `(* syn_preserve = 1 *)` | Prevent register merging/replication |
| Pipeline register insertion | Critical path > 1 logic level too deep |
| Explicit `GSR` module | Nexus: global set/reset is not auto-inferred |
| Region constraints in .pdc | Co-locate related logic |
| `par -exp parCDP=1` | Enable Concurrent Detailed Placement |

---

## Radiant Internal Flow Architecture

Understanding the real Radiant flow helps debug failures:

```
radiantc (pnmainc Tcl shell)
  └─ prj_run_synthesis
  │    └─ synpwrap → Synplify Pro (synbatch.exe)
  │         ├─ c_hdl.exe     (HDL compiler)
  │         ├─ syn_nfilter   (multi-SRS generator)
  │         ├─ m_gen_lattice (premap)
  │         └─ m_gen_lattice (fpga_mapper) → *.srr, *.udb
  └─ prj_run_map
  │    └─ map (Lattice backend) → reads *.udb + *.pdc → *_map.udb, *.mrp
  └─ prj_run_par
  │    └─ par (Lattice backend) → place + route → *.par, *.twr
  └─ prj_run_bitstream
       └─ bitgen → *.bit
```

**Key insight:** `prj_run_synthesis` invokes Synplify Pro which does its own
compile + technology mapping (fpga_mapper). This produces a `.udb` netlist
mapped to Lattice primitives. The subsequent `prj_run_map` is the Lattice
backend that reads the `.udb` plus physical constraints (`.pdc`) and performs
DRC + I/O placement. **Map fails with DRC errors if pin assignments are invalid
or missing for the target package.** When no `.pdc` is provided, map uses
auto-placement.

---

## QoR Metrics

| Metric | Target | Report Location |
|---|---|---|
| Synthesis warnings (`@W:`) | Review all; 0 unexpected | `impl_1/synlog/*_fpga_mapper.srr` |
| EBR inferred (`PDPSC16K`) | Matches expected BRAM count | Resource Usage Report in .srr |
| LUT utilization | < 70% (leave room for Reveal debug) | Resource Usage Report |
| EBR utilization | < 80% | Resource Usage Report |
| DSP utilization | < 80% | Resource Usage Report |
| Map DRC errors (`71003xxx`) | 0 | `build_log.log.*` or map report |
| WNS (worst negative slack) | ≥ 0 at target frequency | `impl_1/*.twr` |
| WHS (worst hold slack) | ≥ 0 | `impl_1/*.twr` |
| Bitstream DRC | 0 critical errors | bitstream stage output |

---

## Output Deliverables

After completing the flow, the project directory should contain:

```
<design_name>/
├── <design_name>.tcl              # Reproducible project script
├── <design_name>.rdf              # Radiant project file (generated)
├── constraint/
│   ├── <design_name>.pdc          # Physical constraints (optional for synth-only)
│   └── <design_name>.sdc          # Timing constraints
├── source/
│   └── *.sv                       # RTL sources
├── impl_1/
│   ├── <name>_impl_1.bit         # Bitstream
│   ├── <name>_impl_1.srr         # Synthesis report (Synplify)
│   ├── <name>_impl_1_map.mrp     # Map report (Lattice backend)
│   ├── <name>_impl_1_par.par     # PAR report
│   ├── <name>_impl_1.twr         # Timing report
│   ├── stdout.log                 # Flow log (stage return codes)
│   ├── stdout_job.log             # JSON job log (runtimes, status)
│   └── synlog/
│       └── *_fpga_mapper.srr      # Detailed Synplify mapper report
└── build_log.log.<pid>            # Full Radiant log (if -log used)
```
