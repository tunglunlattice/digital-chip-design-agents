`default_nettype none

module my_fifo #(
  parameter int DATA_WIDTH = 8,
  parameter int DEPTH      = 16
) (
  input  logic                    clk,
  input  logic                    rst_n,

  // Write interface
  input  logic                    wr_en,
  input  logic [DATA_WIDTH-1:0]   wr_data,

  // Read interface
  input  logic                    rd_en,
  output logic [DATA_WIDTH-1:0]   rd_data,

  // Status flags
  output logic                    full,
  output logic                    empty,
  output logic [$clog2(DEPTH):0]  count
);

  // --------------------------------------------------------------------------
  // Local parameters
  // --------------------------------------------------------------------------
  localparam int ADDR_WIDTH = $clog2(DEPTH);

  // --------------------------------------------------------------------------
  // Internal signals
  // --------------------------------------------------------------------------
  logic [ADDR_WIDTH-1:0] wr_ptr_q;
  logic [ADDR_WIDTH-1:0] wr_ptr_d;
  logic [ADDR_WIDTH-1:0] rd_ptr_q;
  logic [ADDR_WIDTH-1:0] rd_ptr_d;
  logic [$clog2(DEPTH):0] count_q;
  logic [$clog2(DEPTH):0] count_d;

  logic wr_valid;
  logic rd_valid;

  // --------------------------------------------------------------------------
  // Memory array — coded for Lattice BRAM inference (Synplify Pro / LSE)
  // --------------------------------------------------------------------------
  (* syn_ramstyle = "block_ram" *) logic [DATA_WIDTH-1:0] mem [DEPTH];

  // --------------------------------------------------------------------------
  // Write and read qualification
  // --------------------------------------------------------------------------
  assign wr_valid = wr_en & ~full;
  assign rd_valid = rd_en & ~empty;

  // --------------------------------------------------------------------------
  // Pointer next-state logic
  // --------------------------------------------------------------------------
  always_comb begin
    wr_ptr_d = wr_ptr_q;
    rd_ptr_d = rd_ptr_q;

    if (wr_valid) begin
      wr_ptr_d = wr_ptr_q + ADDR_WIDTH'(1);
    end

    if (rd_valid) begin
      rd_ptr_d = rd_ptr_q + ADDR_WIDTH'(1);
    end
  end

  // --------------------------------------------------------------------------
  // Count next-state logic
  // --------------------------------------------------------------------------
  always_comb begin
    count_d = count_q;

    unique case ({wr_valid, rd_valid})
      2'b10:   count_d = count_q + ($clog2(DEPTH) + 1)'(1);
      2'b01:   count_d = count_q - ($clog2(DEPTH) + 1)'(1);
      default: count_d = count_q; // 2'b00 or 2'b11 — no net change
    endcase
  end

  // --------------------------------------------------------------------------
  // Registers
  // --------------------------------------------------------------------------
  always_ff @(posedge clk) begin
    if (!rst_n) begin
      wr_ptr_q <= '0;
      rd_ptr_q <= '0;
      count_q  <= '0;
    end else begin
      wr_ptr_q <= wr_ptr_d;
      rd_ptr_q <= rd_ptr_d;
      count_q  <= count_d;
    end
  end

  // --------------------------------------------------------------------------
  // Memory write (synchronous, no reset — Lattice EBR-friendly)
  // --------------------------------------------------------------------------
  always_ff @(posedge clk) begin
    if (wr_valid) begin
      mem[wr_ptr_q] <= wr_data;
    end
  end

  // --------------------------------------------------------------------------
  // Memory read (registered output — 1-cycle latency, Lattice EBR-friendly)
  // --------------------------------------------------------------------------
  always_ff @(posedge clk) begin
    if (rd_valid) begin
      rd_data <= mem[rd_ptr_q];
    end
  end

  // --------------------------------------------------------------------------
  // Status flags
  // --------------------------------------------------------------------------
  assign full  = (count_q == DEPTH[$clog2(DEPTH):0]);
  assign empty = (count_q == '0);
  assign count = count_q;

  // --------------------------------------------------------------------------
  // SVA assertions (simulation only)
  // --------------------------------------------------------------------------
  // synthesis translate_off
  initial begin
    assert (DEPTH > 0 && (DEPTH & (DEPTH - 1)) == 0)
      else $fatal(1, "DEPTH must be a power of 2, got %0d", DEPTH);
    assert (DATA_WIDTH > 0)
      else $fatal(1, "DATA_WIDTH must be > 0");
  end

  a_no_write_when_full : assert property (
    @(posedge clk) disable iff (!rst_n)
    full |-> !wr_en || !wr_valid
  ) else $error("Write attempted while FIFO full");

  a_no_read_when_empty : assert property (
    @(posedge clk) disable iff (!rst_n)
    empty |-> !rd_en || !rd_valid
  ) else $error("Read attempted while FIFO empty");

  a_count_bounded : assert property (
    @(posedge clk) disable iff (!rst_n)
    count_q <= DEPTH[$clog2(DEPTH):0]
  ) else $error("Count exceeded DEPTH");

  a_full_when_count_max : assert property (
    @(posedge clk) disable iff (!rst_n)
    (count_q == DEPTH[$clog2(DEPTH):0]) |-> full
  ) else $error("Full flag not asserted at max count");

  a_empty_when_count_zero : assert property (
    @(posedge clk) disable iff (!rst_n)
    (count_q == '0) |-> empty
  ) else $error("Empty flag not asserted at zero count");
  // synthesis translate_on

endmodule

`default_nettype wire
