# ============================================================================
# Timing Constraints — my_fifo on CertusPro-NX @ 100 MHz
# ============================================================================
# Device : LIFCL-40-9BG400C
# Clock  : 100 MHz (10.0 ns period)
# ============================================================================

# --- Primary clock (100 MHz) ------------------------------------------------
create_clock -name clk -period 10.0 [get_ports clk]

# --- Asynchronous reset — exclude from timing analysis -----------------------
set_false_path -from [get_ports rst_n]

# --- Input delays (data ports ONLY — NOT clock ports) ------------------------
# Lattice BW295: set_input_delay on clock ports causes forward-annotation warning
# Assumes 2 ns max board delay from external driver to FPGA pin
set_input_delay -clock clk -max 2.0 [get_ports wr_en]
set_input_delay -clock clk -min 0.5 [get_ports wr_en]
set_input_delay -clock clk -max 2.0 [get_ports rd_en]
set_input_delay -clock clk -min 0.5 [get_ports rd_en]
set_input_delay -clock clk -max 2.0 [get_ports {wr_data[*]}]
set_input_delay -clock clk -min 0.5 [get_ports {wr_data[*]}]

# --- Output delays (adjust to match actual board trace delays) ---------------
# Assumes 2 ns max board delay from FPGA pin to external receiver
set_output_delay -clock clk -max 2.0 [get_ports {rd_data[*]}]
set_output_delay -clock clk -min 0.5 [get_ports {rd_data[*]}]
set_output_delay -clock clk -max 2.0 [get_ports full]
set_output_delay -clock clk -min 0.5 [get_ports full]
set_output_delay -clock clk -max 2.0 [get_ports empty]
set_output_delay -clock clk -min 0.5 [get_ports empty]
set_output_delay -clock clk -max 2.0 [get_ports {count[*]}]
set_output_delay -clock clk -min 0.5 [get_ports {count[*]}]
