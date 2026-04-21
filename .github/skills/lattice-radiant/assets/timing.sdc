# ============================================================================
# Lattice Radiant Timing Constraints (.sdc)
# ============================================================================
# Template — replace {{...}} placeholders with actual values.
# SDC is Synopsys Design Constraints format, shared across vendors.
#
# LATTICE NOTE: Do NOT apply set_input_delay or set_output_delay to clock
# ports — Radiant issues warning BW295: "Forward annotation of clocks to
# input pins not allowed for this technology."
# ============================================================================

# --- Primary clock -----------------------------------------------------------
create_clock -name clk -period {{PERIOD_NS}} [get_ports clk]

# --- Generated clocks (if PLL / OSCA used) -----------------------------------
# create_generated_clock -name clk_div2 -source [get_ports clk] \
#     -divide_by 2 [get_pins pll_inst/CLKOP]

# --- Asynchronous resets — exclude from timing --------------------------------
set_false_path -from [get_ports rst_n]

# --- Input delays (data ports ONLY — not clock ports) -------------------------
# set_input_delay -clock clk -max 2.0 [get_ports wr_data[*]]
# set_input_delay -clock clk -min 0.5 [get_ports wr_data[*]]

# --- Output delays (data ports ONLY) -----------------------------------------
# set_output_delay -clock clk -max 2.0 [get_ports rd_data[*]]
# set_output_delay -clock clk -min 0.5 [get_ports rd_data[*]]

# --- Multi-clock (if applicable) ---------------------------------------------
# set_clock_groups -asynchronous \
#     -group [get_clocks clk_a] \
#     -group [get_clocks clk_b]

# --- Timing exceptions -------------------------------------------------------
# set_multicycle_path -setup 2 -from [get_pins slow_reg/Q] -to [get_pins fast_reg/D]
