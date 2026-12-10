// ============================================================
// cache.sv - Phase 3: direct-mapped / 2-way set-associative cache
// ------------------------------------------------------------
//  * Write-through, no-write-allocate (the backing memory is always
//    up to date, so the cache never holds the only copy of a word).
//  * Read hit : data returned in the same cycle (resp_ready = 1).
//  * Read miss: FSM IDLE -> FILL -> IDLE. FILL fetches BLOCK_SIZE/4
//               words from the backing memory, one word per request.
//               resp_ready stays 0 until the line is installed.
//  * Store    : always goes to the backing memory (resp_ready follows
//               mem_resp_ready); a store hit also updates the line.
//  * Replacement: LRU (1 bit per set) when ASSOC = 2.
//  * ASSOC must be 1 or 2.
// ============================================================
module cache #(
    parameter int NUM_SETS   = 16,
    parameter int BLOCK_SIZE = 16, // bytes per cache line
    parameter int ASSOC      = 1   // 1 = direct-mapped, 2 = 2-way
) (
    input  logic        clk,
    input  logic        rst_n,

    // CPU-side request interface
    input  logic        req_valid,
    input  logic        req_we,
    input  logic [31:0] req_addr,
    input  logic [31:0] req_wdata,
    input  logic [1:0]  req_size,      // 00 byte, 01 half, 10 word
    input  logic        req_unsigned,  // zero-extend sub-word loads
    output logic [31:0] resp_rdata,
    output logic        resp_ready,

    // Backing-memory interface
    output logic        mem_req_valid,
    output logic        mem_req_we,
    output logic [31:0] mem_req_addr,
    output logic [31:0] mem_req_wdata,
    output logic [1:0]  mem_req_size,
    input  logic [31:0] mem_resp_rdata,
    input  logic        mem_resp_ready,

    // Statistics (completed accesses, and misses among them)
    output logic [31:0] perf_accesses,
    output logic [31:0] perf_misses
);

  localparam int WORDS  = BLOCK_SIZE / 4;
  localparam int OFF_W  = $clog2(BLOCK_SIZE);
  localparam int WOFF_W = $clog2(WORDS);
  localparam int IDX_W  = $clog2(NUM_SETS);
  localparam int TAG_W  = 32 - IDX_W - OFF_W;

  // ---------------- storage ----------------
  logic [31:0]      data_q  [ASSOC][NUM_SETS][WORDS];
  logic [TAG_W-1:0] tag_q   [ASSOC][NUM_SETS];
  logic             valid_q [ASSOC][NUM_SETS];
  logic             lru_q   [NUM_SETS];     // index of the LRU way (2-way only)

  typedef enum logic {S_IDLE, S_FILL} state_e;
  state_e            state_q;
  int                fill_way_q;
  logic [WOFF_W-1:0] beat_q;

  // ---------------- address decode ----------------
  logic [IDX_W-1:0]  idx;
  logic [TAG_W-1:0]  tag;
  logic [WOFF_W-1:0] woff;
  logic [1:0]        boff;

  assign idx  = req_addr[OFF_W+IDX_W-1:OFF_W];
  assign tag  = req_addr[31:OFF_W+IDX_W];
  assign woff = req_addr[OFF_W-1:2];
  assign boff = req_addr[1:0];

  // ---------------- hit / victim ----------------
  logic hit;
  int   hit_way;
  int   victim;

  always_comb begin
    hit     = 1'b0;
    hit_way = 0;
    for (int w = 0; w < ASSOC; w++) begin
      if (valid_q[w][idx] && (tag_q[w][idx] == tag)) begin
        hit     = 1'b1;
        hit_way = w;
      end
    end
  end

  always_comb begin
    victim = 0;
    if (ASSOC > 1) begin
      victim = int'(lru_q[idx]);
      for (int w = ASSOC - 1; w >= 0; w--) begin
        if (!valid_q[w][idx]) victim = w;   // prefer an empty way
      end
    end
  end

  // ---------------- read data extraction ----------------
  logic [31:0] line_word, shifted;

  always_comb begin
    line_word = data_q[hit_way][idx][woff];
    shifted   = line_word >> {boff, 3'b000};
    unique case (req_size)
      2'b00:   resp_rdata = req_unsigned ? {24'd0, shifted[7:0]}
                                         : {{24{shifted[7]}}, shifted[7:0]};
      2'b01:   resp_rdata = req_unsigned ? {16'd0, shifted[15:0]}
                                         : {{16{shifted[15]}}, shifted[15:0]};
      default: resp_rdata = line_word;
    endcase
  end

  // ---------------- request / response control ----------------
  logic idle;
  assign idle = (state_q == S_IDLE);

  always_comb begin
    mem_req_valid = 1'b0;
    mem_req_we    = 1'b0;
    mem_req_addr  = req_addr;
    mem_req_wdata = req_wdata;
    mem_req_size  = req_size;
    resp_ready    = 1'b1;               // nothing pending -> ready

    if (state_q == S_FILL) begin
      mem_req_valid = 1'b1;
      mem_req_addr  = {req_addr[31:OFF_W], beat_q, 2'b00};
      mem_req_size  = 2'b10;            // line fills are word reads
      resp_ready    = 1'b0;
    end else if (req_valid) begin
      if (req_we) begin                 // write-through store
        mem_req_valid = 1'b1;
        mem_req_we    = 1'b1;
        resp_ready    = mem_resp_ready;
      end else begin
        resp_ready    = hit;            // miss -> not ready, start FILL
      end
    end
  end

  logic load_hit_done, store_done, start_fill, fill_beat_done, fill_last;
  assign load_hit_done  = idle && req_valid && !req_we && hit;
  assign store_done     = idle && req_valid &&  req_we && mem_resp_ready;
  assign start_fill     = idle && req_valid && !req_we && !hit;
  assign fill_beat_done = (state_q == S_FILL) && mem_resp_ready;
  assign fill_last      = fill_beat_done && (beat_q == WOFF_W'(WORDS - 1));

  // ---------------- store-hit merge ----------------
  logic [31:0] merged;
  always_comb begin
    merged = data_q[hit_way][idx][woff];
    for (int b = 0; b < 4; b++) begin
      if (req_size == 2'b10) begin
        merged[b*8 +: 8] = req_wdata[b*8 +: 8];
      end else if (req_size == 2'b01) begin
        if (b == int'(boff))          merged[b*8 +: 8] = req_wdata[7:0];
        else if (b == int'(boff) + 1) merged[b*8 +: 8] = req_wdata[15:8];
      end else begin
        if (b == int'(boff))          merged[b*8 +: 8] = req_wdata[7:0];
      end
    end
  end

  // ---------------- data / tag arrays (no reset) ----------------
  always_ff @(posedge clk) begin
    if (fill_beat_done) data_q[fill_way_q][idx][beat_q] <= mem_resp_rdata;
    if (fill_last)      tag_q[fill_way_q][idx]          <= tag;
    if (store_done && hit) data_q[hit_way][idx][woff]   <= merged;
  end

  // ---------------- control state (reset) ----------------
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      for (int w = 0; w < ASSOC; w++)
        for (int s = 0; s < NUM_SETS; s++) valid_q[w][s] <= 1'b0;
      for (int s = 0; s < NUM_SETS; s++) lru_q[s] <= 1'b0;
      state_q       <= S_IDLE;
      fill_way_q    <= 0;
      beat_q        <= '0;
      perf_accesses <= 32'd0;
      perf_misses   <= 32'd0;
    end else begin
      // ---- statistics ----
      if (load_hit_done || store_done) perf_accesses <= perf_accesses + 32'd1;
      if (start_fill)                  perf_misses   <= perf_misses   + 32'd1;
      if (store_done && !hit)          perf_misses   <= perf_misses   + 32'd1;

      // ---- LRU on hits ----
      if (ASSOC > 1) begin
        if (load_hit_done || (store_done && hit)) lru_q[idx] <= (hit_way == 0);
      end

      // ---- fill FSM ----
      unique case (state_q)
        S_IDLE: begin
          if (start_fill) begin
            state_q    <= S_FILL;
            fill_way_q <= victim;
            beat_q     <= '0;
            valid_q[victim][idx] <= 1'b0;   // old line is being replaced
          end
        end
        S_FILL: begin
          if (fill_beat_done) begin
            if (fill_last) begin
              valid_q[fill_way_q][idx] <= 1'b1;
              if (ASSOC > 1) lru_q[idx] <= (fill_way_q == 0);
              state_q <= S_IDLE;
            end else begin
              beat_q <= beat_q + WOFF_W'(1);
            end
          end
        end
        default: state_q <= S_IDLE;
      endcase
    end
  end

endmodule : cache
