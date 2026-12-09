// ============================================================
// branch_predictor.sv - Phase 2: 2-bit BHT + BTB (with static fallback)
// ------------------------------------------------------------
// Build-time switch (Makefile: PRED=dynamic | PRED=static):
//   default            -> dynamic: 2-bit saturating-counter BHT + BTB
//   +define+STATIC_BP  -> static "always not-taken" baseline
//
// Fetch-stage query (combinational, indexed by PC[IDX_W+1:2]):
//   pred_taken  = BTB hit (valid + full tag match) AND BHT counter >= 2
//   pred_target = BTB target when predicted taken, else PC+4
//
// Execute-stage update (one branch per cycle):
//   BHT: counter++ (saturate at 3) if taken, counter-- (saturate at 0) if not.
//   BTB: written only when the branch is taken.
//
// The BTB tag is the FULL remaining PC, so a BTB hit can only happen on a
// PC that really was a taken branch: non-branch instructions never get a
// (false) predicted-taken, and branch targets are PC-relative so they never
// go stale.
// ============================================================
module branch_predictor #(
    parameter int ENTRIES = 64
) (
    input  logic        clk,
    input  logic        rst_n,

    // Fetch-stage prediction query
    input  logic [31:0] fetch_pc,
    output logic        pred_taken,
    output logic [31:0] pred_target,

    // Execute-stage resolution update
    input  logic        update_en,
    input  logic [31:0] update_pc,
    input  logic        update_taken,
    input  logic [31:0] update_target
);

`ifdef STATIC_BP
  // ---------------- Static always-not-taken (baseline) ----------------
  /* verilator lint_off UNUSEDSIGNAL */
  assign pred_taken  = 1'b0;
  assign pred_target = fetch_pc + 32'd4;
  /* verilator lint_on UNUSEDSIGNAL */
`else
  // ---------------- Dynamic: 2-bit BHT + BTB ----------------
  localparam int IDX_W = $clog2(ENTRIES);
  localparam int TAG_W = 30 - IDX_W;            // PC[31:2] minus the index bits

  logic [ENTRIES-1:0][1:0]       bht;           // 00 SNT, 01 WNT, 10 WT, 11 ST
  logic [ENTRIES-1:0]            btb_v;
  logic [ENTRIES-1:0][TAG_W-1:0] btb_tag;
  logic [ENTRIES-1:0][31:0]      btb_tgt;

  logic [IDX_W-1:0] f_idx, u_idx;
  logic [TAG_W-1:0] f_tag, u_tag;

  assign f_idx = fetch_pc[IDX_W+1:2];
  assign f_tag = fetch_pc[31:IDX_W+2];
  assign u_idx = update_pc[IDX_W+1:2];
  assign u_tag = update_pc[31:IDX_W+2];

  logic       btb_hit;
  logic [1:0] f_cnt;                            // counter of the PC being fetched
  assign f_cnt       = bht[f_idx];
  assign btb_hit     = btb_v[f_idx] && (btb_tag[f_idx] == f_tag);
  assign pred_taken  = btb_hit && f_cnt[1];
  assign pred_target = pred_taken ? btb_tgt[f_idx] : (fetch_pc + 32'd4);

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      bht     <= {ENTRIES{2'b01}};              // weakly not-taken
      btb_v   <= '0;
      btb_tag <= '0;
      btb_tgt <= '0;
    end else if (update_en) begin
      if (update_taken) begin
        if (bht[u_idx] != 2'b11) bht[u_idx] <= bht[u_idx] + 2'b01;
        btb_v[u_idx]   <= 1'b1;
        btb_tag[u_idx] <= u_tag;
        btb_tgt[u_idx] <= update_target;
      end else begin
        if (bht[u_idx] != 2'b00) bht[u_idx] <= bht[u_idx] - 2'b01;
      end
    end
  end
`endif

endmodule : branch_predictor
