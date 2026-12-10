// ============================================================
// tlb.sv - Phase 3: fully-associative TLB with FIFO replacement
// ------------------------------------------------------------
//  * Lookup is combinational: tlb_hit / paddr valid in the same cycle.
//  * A miss is serviced by the page walker in mem_stage.sv, which
//    pulses refill_en with the VPN -> PPN translation it read from
//    the page table. The new entry overwrites the FIFO victim.
// ============================================================
module tlb #(
    parameter int ENTRIES   = 8,
    parameter int PAGE_BITS = 12  // 4 KB pages
) (
    input  logic        clk,
    input  logic        rst_n,

    // Translation lookup
    input  logic        lookup_valid,
    input  logic [31:0] vaddr,
    output logic        tlb_hit,
    output logic [31:0] paddr,

    // Refill interface (from hardware page walker)
    input  logic        refill_en,
    input  logic [31-PAGE_BITS:0] refill_vpn,
    input  logic [31-PAGE_BITS:0] refill_ppn
);

  localparam int VPN_W = 32 - PAGE_BITS;
  localparam int PTR_W = (ENTRIES > 1) ? $clog2(ENTRIES) : 1;

  logic              valid_q [ENTRIES];
  logic [VPN_W-1:0]  vpn_q   [ENTRIES];
  logic [VPN_W-1:0]  ppn_q   [ENTRIES];
  logic [PTR_W-1:0]  fifo_q;

  logic [VPN_W-1:0] lookup_vpn;
  assign lookup_vpn = vaddr[31:PAGE_BITS];

  logic match;
  int   match_idx;

  always_comb begin
    match     = 1'b0;
    match_idx = 0;
    for (int i = 0; i < ENTRIES; i++) begin
      if (valid_q[i] && (vpn_q[i] == lookup_vpn)) begin
        match     = 1'b1;
        match_idx = i;
      end
    end
  end

  assign tlb_hit = lookup_valid && match;
  assign paddr   = match ? {ppn_q[match_idx], vaddr[PAGE_BITS-1:0]} : vaddr;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      for (int i = 0; i < ENTRIES; i++) begin
        valid_q[i] <= 1'b0;
        vpn_q[i]   <= '0;
        ppn_q[i]   <= '0;
      end
      fifo_q <= '0;
    end else if (refill_en) begin
      valid_q[fifo_q] <= 1'b1;
      vpn_q[fifo_q]   <= refill_vpn;
      ppn_q[fifo_q]   <= refill_ppn;
      fifo_q <= (fifo_q == PTR_W'(ENTRIES - 1)) ? '0 : fifo_q + PTR_W'(1);
    end
  end

endmodule : tlb
