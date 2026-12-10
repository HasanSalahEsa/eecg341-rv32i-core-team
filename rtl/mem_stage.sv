// ============================================================
// mem_stage.sv - Phase 3 data-memory stage:
//
//   EX/MEM  --vaddr-->  TLB --paddr--> D-cache --> backing memory
//                        |                           (dmem + latency)
//                        +-- page walker <-- page table
//
// mem_stall is high while a load/store in this stage is waiting for
// a page walk, a line fill or a write-through. core_top freezes the
// pipeline while it is high.
//
// Build-time knobs (Makefile passes them as +define+...):
//   NO_CACHE        bypass TLB + cache (every access pays MEM_LATENCY)
//   MEM_LATENCY     extra cycles per backing-memory access   (default 3)
//   CACHE_SETS      number of cache sets                     (default 16)
//   CACHE_ASSOC     1 = direct-mapped, 2 = 2-way             (default 1)
//   TLB_ENTRIES     TLB entries                              (default 8)
//   PAGE_BITS       log2(page size); 8 -> 256 B pages        (default 8)
//   WALK_LATENCY    page-table-walk cycles                   (default MEM_LATENCY+1)
// ============================================================
`ifndef MEM_LATENCY
  `define MEM_LATENCY 3
`endif
`ifndef CACHE_SETS
  `define CACHE_SETS 16
`endif
`ifndef CACHE_ASSOC
  `define CACHE_ASSOC 1
`endif
`ifndef TLB_ENTRIES
  `define TLB_ENTRIES 8
`endif
`ifndef PAGE_BITS
  `define PAGE_BITS 8
`endif
`ifndef WALK_LATENCY
  `define WALK_LATENCY (`MEM_LATENCY + 1)
`endif

module mem_stage import rv32i_pkg::*; (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        valid,
    input  ctrl_t       ctrl,
    input  logic [31:0] alu_result,   // Virtual byte address
    input  logic [31:0] store_data,
    output logic [31:0] mem_rdata,
    output logic        mem_stall,

    // statistics
    output logic [31:0] perf_cache_acc,
    output logic [31:0] perf_cache_miss,
    output logic [31:0] perf_tlb_acc,
    output logic [31:0] perf_tlb_miss,
    output logic [31:0] perf_stall_cycles
);

  localparam int MEM_LAT  = `MEM_LATENCY;
  localparam int PAGE_B   = `PAGE_BITS;
  localparam int VPN_W    = 32 - PAGE_B;

  logic req;
  assign req = valid && (ctrl.mem_read || ctrl.mem_write);

  // ============ Backing memory: dmem + fixed access latency ============
  // A request that is held for MEM_LAT cycles is answered (bk_ready) on
  // the next cycle; a write takes effect in that cycle.
  logic        bk_req_valid, bk_req_we, bk_req_unsigned, bk_ready;
  logic [31:0] bk_req_addr, bk_req_wdata, bk_rdata;
  logic [1:0]  bk_req_size;
  logic [7:0]  bk_cnt_q;

  assign bk_ready = bk_req_valid && (bk_cnt_q == 8'(MEM_LAT));

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)                           bk_cnt_q <= 8'd0;
    else if (!bk_req_valid || bk_ready)   bk_cnt_q <= 8'd0;
    else                                  bk_cnt_q <= bk_cnt_q + 8'd1;
  end

  dmem #(.BYTES(16384)) dmem_inst (
      .clk        (clk),
      .addr       (bk_req_addr),
      .wdata      (bk_req_wdata),
      .we         (bk_req_valid && bk_req_we && bk_ready),
      .size       (bk_req_size),
      .is_unsigned(bk_req_unsigned),
      .rdata      (bk_rdata)
  );

`ifdef NO_CACHE
  // ============ Baseline: no TLB, no cache ============
  assign bk_req_valid    = req;
  assign bk_req_we       = ctrl.mem_write;
  assign bk_req_addr     = alu_result;
  assign bk_req_wdata    = store_data;
  assign bk_req_size     = ctrl.mem_size;
  assign bk_req_unsigned = ctrl.mem_unsigned;

  assign mem_rdata       = bk_rdata;
  assign mem_stall       = req && !bk_ready;

  assign perf_cache_acc  = 32'd0;
  assign perf_cache_miss = 32'd0;
  assign perf_tlb_acc    = 32'd0;
  assign perf_tlb_miss   = 32'd0;

`else
  // ============ TLB ============
  logic        tlb_hit, refill_en;
  logic [31:0] paddr;
  logic [VPN_W-1:0] refill_vpn, refill_ppn;

  tlb #(.ENTRIES(`TLB_ENTRIES), .PAGE_BITS(PAGE_B)) tlb_inst (
      .clk         (clk),
      .rst_n       (rst_n),
      .lookup_valid(req),
      .vaddr       (alu_result),
      .tlb_hit     (tlb_hit),
      .paddr       (paddr),
      .refill_en   (refill_en),
      .refill_vpn  (refill_vpn),
      .refill_ppn  (refill_ppn)
  );

  // ============ Single-level page table + hardware walker ============
  // One PTE per virtual page, covering the 16 KB data memory.
  // Mapping used here: PPN = VPN ^ 1 (pages 0<->1, 2<->3, ... are swapped),
  // so translation is visible in waveforms but every program still works.
  // Virtual addresses must stay inside the 16 KB data memory.
  localparam int PT_ENTRIES = 16384 >> PAGE_B;
  localparam int PT_IDX_W   = $clog2(PT_ENTRIES);

  logic              pt_valid [PT_ENTRIES];
  logic [VPN_W-1:0]  pt_ppn   [PT_ENTRIES];

  initial begin
    for (int i = 0; i < PT_ENTRIES; i++) begin
      pt_valid[i] = 1'b1;
      pt_ppn[i]   = VPN_W'(i ^ 1);
    end
  end

  typedef enum logic [1:0] {W_IDLE, W_WALK, W_REFILL} walk_e;
  walk_e      walk_q;
  logic [7:0] walk_cnt_q;

  logic [PT_IDX_W-1:0] pt_idx;
  assign pt_idx     = alu_result[PAGE_B +: PT_IDX_W];
  assign refill_vpn = alu_result[31:PAGE_B];
  assign refill_ppn = pt_ppn[pt_idx];
  assign refill_en  = (walk_q == W_REFILL);

  logic walk_start;
  assign walk_start = (walk_q == W_IDLE) && req && !tlb_hit;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      walk_q     <= W_IDLE;
      walk_cnt_q <= 8'd0;
    end else begin
      unique case (walk_q)
        W_IDLE: if (walk_start) begin
          walk_q     <= W_WALK;
          walk_cnt_q <= 8'd1;
        end
        W_WALK: begin
          if (walk_cnt_q >= 8'(`WALK_LATENCY)) walk_q <= W_REFILL;
          else                                 walk_cnt_q <= walk_cnt_q + 8'd1;
        end
        W_REFILL: walk_q <= W_IDLE;
        default:  walk_q <= W_IDLE;
      endcase
    end
  end

  // ============ Data cache ============
  logic        c_ready;
  logic [31:0] c_rdata;

  cache #(.NUM_SETS(`CACHE_SETS), .BLOCK_SIZE(16), .ASSOC(`CACHE_ASSOC)) dcache_inst (
      .clk          (clk),
      .rst_n        (rst_n),
      .req_valid    (req && tlb_hit),
      .req_we       (ctrl.mem_write),
      .req_addr     (paddr),
      .req_wdata    (store_data),
      .req_size     (ctrl.mem_size),
      .req_unsigned (ctrl.mem_unsigned),
      .resp_rdata   (c_rdata),
      .resp_ready   (c_ready),
      .mem_req_valid(bk_req_valid),
      .mem_req_we   (bk_req_we),
      .mem_req_addr (bk_req_addr),
      .mem_req_wdata(bk_req_wdata),
      .mem_req_size (bk_req_size),
      .mem_resp_rdata(bk_rdata),
      .mem_resp_ready(bk_ready),
      .perf_accesses(perf_cache_acc),
      .perf_misses  (perf_cache_miss)
  );

  assign bk_req_unsigned = 1'b0;     // fills / writes never need sign handling
  assign mem_rdata       = c_rdata;
  assign mem_stall       = req && !(tlb_hit && c_ready);

  // ---- TLB statistics: an access is counted when it completes; a miss
  //      is counted when its page walk starts (so hits = acc - miss).
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      perf_tlb_acc  <= 32'd0;
      perf_tlb_miss <= 32'd0;
    end else begin
      if (req && !mem_stall) perf_tlb_acc  <= perf_tlb_acc  + 32'd1;
      if (walk_start)        perf_tlb_miss <= perf_tlb_miss + 32'd1;
    end
  end
`endif

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)         perf_stall_cycles <= 32'd0;
    else if (mem_stall) perf_stall_cycles <= perf_stall_cycles + 32'd1;
  end

endmodule : mem_stage
