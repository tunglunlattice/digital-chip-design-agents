#!/usr/bin/env tclsh
# ============================================================================
# Lattice Radiant Project — Auto-generated Tcl Script
# ============================================================================
# Usage:
#   radiantc <design_name>.tcl                     # full flow (synth+map+par+bit)
#   radiantc <design_name>.tcl synth_only          # synthesis only (no .pdc needed)
#
# Template variables (replace before use or let the skill fill them):
#   {{DESIGN_NAME}}     — project name (e.g., my_fifo_proj)
#   {{TOP_MODULE}}      — top-level module name (e.g., my_fifo)
#   {{DEVICE}}          — Lattice device string (e.g., LIFCL-40-9BG400C)
#   {{SYNTH_ENGINE}}    — synplify | lse
#   {{RTL_FILES}}       — one prj_add_source line per RTL file
# ============================================================================

# --- Parse arguments ---------------------------------------------------------
set synth_only 0
if {[llength $argv] > 0 && [lindex $argv 0] eq "synth_only"} {
    set synth_only 1
    puts "*** Running synthesis-only mode (no .pdc required) ***"
}

# --- Project creation -------------------------------------------------------
prj_create -name "{{DESIGN_NAME}}" -impl "impl_1" \
    -dev {{DEVICE}} \
    -synthesis "{{SYNTH_ENGINE}}"

# --- RTL sources ------------------------------------------------------------
{{RTL_FILES}}

# --- Top module --------------------------------------------------------------
prj_set_impl_opt -impl "impl_1" top "{{TOP_MODULE}}"

# --- Timing constraints (always needed) --------------------------------------
prj_add_source "constraint/{{DESIGN_NAME}}.sdc"

# --- Physical constraints (only for full flow) --------------------------------
if {!$synth_only} {
    if {[file exists "constraint/{{DESIGN_NAME}}.pdc"]} {
        prj_add_source "constraint/{{DESIGN_NAME}}.pdc"
    } else {
        puts "WARNING: No .pdc file found — map will use auto-placement."
    }
}

# --- Run flow with error checking --------------------------------------------
puts "================================================================"
puts "=== Synthesis (Synplify Pro)                                 ==="
puts "================================================================"
if {[catch {prj_run_synthesis} result]} {
    puts "ERROR: Synthesis failed — $result"
    prj_save
    prj_close
    exit 1
}
puts "  Synthesis complete."

if {$synth_only} {
    puts ""
    puts "================================================================"
    puts "=== Synthesis-Only Complete                                   ==="
    puts "================================================================"
    puts "  Check: impl_1/synlog/{{DESIGN_NAME}}_impl_1_fpga_mapper.srr"
    puts "  for resource usage and warnings."
    prj_save
    prj_close
    exit 0
}

puts "================================================================"
puts "=== Map (Lattice Backend)                                    ==="
puts "================================================================"
if {[catch {prj_run_map} result]} {
    puts "ERROR: Map failed — $result"
    puts "  Common causes:"
    puts "    - Invalid pin assignments in .pdc (error 71003010)"
    puts "    - I/O bank incompatibility (error 71003018)"
    puts "  Fix: check build_log.log.* for DRC errors, or run synth_only first."
    prj_save
    prj_close
    exit 1
}
puts "  Map complete."

puts "================================================================"
puts "=== Place & Route                                            ==="
puts "================================================================"
if {[catch {prj_run_par} result]} {
    puts "ERROR: PAR failed — $result"
    prj_save
    prj_close
    exit 1
}
puts "  PAR complete."

puts "================================================================"
puts "=== Bitstream Generation                                     ==="
puts "================================================================"
if {[catch {prj_run_bitstream} result]} {
    puts "ERROR: Bitstream failed — $result"
    prj_save
    prj_close
    exit 1
}
puts "  Bitstream complete."

# --- Report locations --------------------------------------------------------
puts ""
puts "================================================================"
puts "=== Flow Complete                                            ==="
puts "================================================================"
puts "Synthesis report : impl_1/synlog/{{DESIGN_NAME}}_impl_1_fpga_mapper.srr"
puts "Map report       : impl_1/{{DESIGN_NAME}}_impl_1_map.mrp"
puts "PAR report       : impl_1/{{DESIGN_NAME}}_impl_1_par.par"
puts "Timing report    : impl_1/{{DESIGN_NAME}}_impl_1.twr"
puts "Bitstream        : impl_1/{{DESIGN_NAME}}_impl_1.bit"

prj_save
prj_close
