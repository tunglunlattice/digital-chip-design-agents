#!/usr/bin/env tclsh
# ============================================================================
# Lattice Radiant Project — my_fifo for CertusPro-NX
# ============================================================================
# Device : LIFCL-40-9BG400C (CertusPro-NX Versa Evaluation Board)
# Top    : my_fifo
# Freq   : 100 MHz
# Synth  : Synplify Pro
#
# Usage:
#   radiantc my_fifo_proj.tcl                   # full flow
#   radiantc my_fifo_proj.tcl synth_only        # synthesis only (no .pdc needed)
# ============================================================================

# --- Parse arguments ---------------------------------------------------------
set synth_only 0
if {[llength $argv] > 0 && [lindex $argv 0] eq "synth_only"} {
    set synth_only 1
    puts "*** Running synthesis-only mode ***"
}

# --- Project creation -------------------------------------------------------
prj_create -name "my_fifo_proj" -impl "impl_1" \
    -dev LIFCL-40-9BG400C \
    -synthesis "synplify"

# --- RTL sources ------------------------------------------------------------
prj_add_source "source/my_fifo.sv"

# --- Top module --------------------------------------------------------------
prj_set_impl_opt -impl "impl_1" top "my_fifo"

# --- Timing constraints (always needed) --------------------------------------
prj_add_source "constraint/my_fifo_proj.sdc"

# --- Physical constraints (only for full flow) --------------------------------
if {!$synth_only} {
    if {[file exists "constraint/my_fifo_proj.pdc"]} {
        prj_add_source "constraint/my_fifo_proj.pdc"
    } else {
        puts "WARNING: No .pdc file — map will use auto-placement."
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
    puts "  Check: impl_1/synlog/my_fifo_proj_impl_1_fpga_mapper.srr"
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
    puts "  Check build_log for DRC errors (71003010/71003018)."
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
puts "Synthesis report : impl_1/synlog/my_fifo_proj_impl_1_fpga_mapper.srr"
puts "Map report       : impl_1/my_fifo_proj_impl_1_map.mrp"
puts "PAR report       : impl_1/my_fifo_proj_impl_1_par.par"
puts "Timing report    : impl_1/my_fifo_proj_impl_1.twr"
puts "Bitstream        : impl_1/my_fifo_proj_impl_1.bit"

prj_save
prj_close
