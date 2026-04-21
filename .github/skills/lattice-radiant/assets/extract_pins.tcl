# extract_pins.tcl ? Extract pin data from Lattice IBIS .pkg files
# Usage: tclsh extract_pins.tcl <pkg_file> [csv|json|pdc]
# Or:    radiantc extract_pins.tcl <pkg_file> [csv|json|pdc]
#
# The .pkg files are in: <RADIANT_HOME>/cae_library/ibis/
# Example: tclsh extract_pins.tcl lifcl-40-cabga400.pkg csv

proc extract_pins {pkg_file {format "csv"}} {
    if {![file exists $pkg_file]} {
        puts stderr "ERROR: File not found: $pkg_file"
        return
    }
    set fp [open $pkg_file r]
    set data [read $fp]
    close $fp
    
    # Parse pin entries: <ball> | <net_num> <pin_name> <ball>
    set pins [list]
    foreach line [split $data "\n"] {
        if {[regexp {^\s*(\w+)\s+\|\s+\d+\s+(P[LRTB]\d+[AB])\s+} $line -> ball pin_name]} {
            # Determine bank from pin name
            set side [string index $pin_name 1]
            regexp {P[LRTB](\d+)} $pin_name -> pin_num
            switch $side {
                L { 
                    if {$pin_num <= 15} { set bank 7 } else { set bank 6 }
                }
                R {
                    if {$pin_num <= 15} { set bank 0 } else { set bank 1 }
                }
                B {
                    if {$pin_num <= 46} { set bank 4 } else { set bank 5 }
                }
                T { set bank 8 }
            }
            # Determine differential pair
            set pair_type [string index $pin_name end]
            lappend pins [list $ball $pin_name $bank $side $pair_type]
        }
    }
    
    # Output
    switch $format {
        csv {
            puts "ball,pin_name,bank,side,pair_type"
            foreach p $pins {
                puts "[join $p ,]"
            }
        }
        json {
            puts "\["
            set first 1
            foreach p $pins {
                lassign $p ball pin_name bank side pair_type
                if {!$first} { puts "," }
                puts -nonewline "  {\"ball\":\"$ball\",\"pin_name\":\"$pin_name\",\"bank\":$bank,\"side\":\"$side\",\"pair\":\"$pair_type\"}"
                set first 0
            }
            puts "\n\]"
        }
        pdc {
            puts "# Auto-generated PDC ? all available I/O pins"
            puts "# Device: [file rootname [file tail $pkg_file]]"
            puts "# Uncomment and assign ports as needed"
            puts "#"
            set prev_bank -1
            foreach p $pins {
                lassign $p ball pin_name bank side pair_type
                if {$bank != $prev_bank} {
                    puts ""
                    puts "# --- Bank $bank (${side} side) ---"
                    set prev_bank $bank
                }
                puts "# ldc_set_location -site {$ball} \[get_ports <signal>\]  ;# $pin_name"
            }
        }
    }
}

# Main
if {$argc >= 1} {
    set fmt "csv"
    if {$argc >= 2} { set fmt [lindex $argv 1] }
    extract_pins [lindex $argv 0] $fmt
} else {
    puts "Usage: tclsh extract_pins.tcl <pkg_file> \[csv|json|pdc\]"
    puts "  pkg files: <RADIANT_HOME>/cae_library/ibis/*.pkg"
}
