// ============================================================
// core_assertions.sv - BONUS: pipeline invariant assertions and
//                      functional coverage (Verilator 5, --assert)
// ------------------------------------------------------------
// Purely observational: every port is an input, so this module can
// never change the behaviour of the processor.
//
//  * CHK_LIST : pipeline invariants. Each is  "whenever <antecedent>
//               holds, <consequent> must hold". A violation prints an
//               error and stops the simulation. The antecedent hit
//               counter shows the check was really exercised (an
//               assertion whose antecedent never fires proves nothing).
//  * COV_LIST : functional coverage points (hazards, branches,
//               exceptions, memory system). Each is a cycle counter
//               plus a  cover property  (collected by --coverage).
//
// Reports (printed when the simulation ends):
//   always            : one summary line
//   +COVREPORT        : full human-readable table
//   +COVDUMP          : machine-readable "COVPT/CHKPT" lines, used by
//                       sw/cov_regress.py to merge many test programs
// ============================================================

// ---------------- Invariants: M(name, antecedent, consequent, message) ----------------
`define CHK_LIST(M) \
  M(chk_no_double_retire, \
    p_ok && memwb_valid_q && p_memwb_valid, \
    memwb_pc4_q != p_memwb_pc4, \
    "the same instruction retired in two consecutive cycles") \
  M(chk_no_retire_after_mem_stall, \
    p_ok && p_mem_stall, \
    !memwb_valid_q, \
    "an instruction retired in the cycle after a MEM stall (bubble missing)") \
  M(chk_mem_stall_needs_mem_op, \
    rst_n && mem_stall, \
    exmem_valid_q && (exmem_ctrl_q.mem_read || exmem_ctrl_q.mem_write), \
    "MEM stalled although no load/store is in the MEM stage") \
  M(chk_no_redirect_while_mem_stall, \
    rst_n && mem_stall, \
    !redirect_ex, \
    "EX redirected the PC while the pipeline was frozen by a MEM stall") \
  M(chk_fwd_sel_legal, \
    rst_n, \
    (fwd_a_sel != 2'b11) && (fwd_b_sel != 2'b11), \
    "illegal forwarding select 2'b11") \
  M(chk_fwd_a_exmem_legal, \
    rst_n && (fwd_a_sel == 2'b01), \
    exmem_hit_a, \
    "operand A forwarded from EX/MEM but that slot is squashed, not a writer, x0, or the wrong register") \
  M(chk_fwd_b_exmem_legal, \
    rst_n && (fwd_b_sel == 2'b01), \
    exmem_hit_b, \
    "operand B forwarded from EX/MEM but that slot is squashed, not a writer, x0, or the wrong register") \
  M(chk_fwd_a_memwb_legal, \
    rst_n && (fwd_a_sel == 2'b10), \
    memwb_hit_a, \
    "operand A forwarded from MEM/WB but that slot is squashed, not a writer, x0, or the wrong register") \
  M(chk_fwd_b_memwb_legal, \
    rst_n && (fwd_b_sel == 2'b10), \
    memwb_hit_b, \
    "operand B forwarded from MEM/WB but that slot is squashed, not a writer, x0, or the wrong register") \
  M(chk_fwd_a_priority, \
    rst_n && (fwd_a_sel == 2'b10), \
    !exmem_hit_a, \
    "operand A took the older MEM/WB value although a newer EX/MEM value existed") \
  M(chk_fwd_b_priority, \
    rst_n && (fwd_b_sel == 2'b10), \
    !exmem_hit_b, \
    "operand B took the older MEM/WB value although a newer EX/MEM value existed") \
  M(chk_load_use_one_cycle, \
    p_ok && p_stall_if && !p_mem_stall && !p_redirect_ex, \
    !stall_if, \
    "load-use stall lasted longer than one cycle") \
  M(chk_stall_inserts_bubble, \
    p_ok && p_bubble_ex && !p_mem_stall, \
    !idex_valid_q, \
    "load-use stall did not leave a bubble in ID/EX") \
  M(chk_trap_redirects_to_vector, \
    rst_n && trap_ex, \
    redirect_ex && (redirect_target_ex == TRAP_VECTOR), \
    "exception did not redirect to TRAP_VECTOR in the same cycle") \
  M(chk_trap_fetches_handler_next_cycle, \
    p_ok && p_trap_ex, \
    if_pc == TRAP_VECTOR, \
    "PC was not TRAP_VECTOR one cycle after an exception (unbounded redirect)") \
  M(chk_trap_squashes_faulting_instr, \
    p_ok && p_trap_ex, \
    !exmem_valid_q, \
    "the faulting instruction was not squashed (it could write registers or memory)") \
  M(chk_redirect_flushes_front, \
    p_ok && p_redirect_ex, \
    !ifid_valid_q && !idex_valid_q, \
    "wrong-path instruction survived in IF/ID or ID/EX after a redirect") \
  M(chk_redirect_target_fetched, \
    p_ok && p_redirect_ex, \
    if_pc == p_redirect_target, \
    "the cycle after a redirect did not fetch from the redirect target")

// ---------------- Coverage points: M(name, condition) ----------------
`define COV_LIST(M) \
  M(hz_fwd_a_from_exmem,    rst_n && idex_valid_q && (fwd_a_sel == 2'b01)) \
  M(hz_fwd_a_from_memwb,    rst_n && idex_valid_q && (fwd_a_sel == 2'b10)) \
  M(hz_fwd_b_from_exmem,    rst_n && idex_valid_q && (fwd_b_sel == 2'b01)) \
  M(hz_fwd_b_from_memwb,    rst_n && idex_valid_q && (fwd_b_sel == 2'b10)) \
  M(hz_double_hazard,       rst_n && idex_valid_q && ((exmem_hit_a && memwb_hit_a) || (exmem_hit_b && memwb_hit_b))) \
  M(hz_x0_dependency_ignored, rst_n && idex_valid_q && exmem_valid_q && exmem_ctrl_q.reg_write && (exmem_rd_addr_q == 5'd0) && ((idex_rs1_addr_q == 5'd0) || (idex_rs2_addr_q == 5'd0))) \
  M(hz_load_use_stall,      rst_n && stall_if && !redirect_ex && !mem_stall) \
  M(hz_load_data_forwarded, rst_n && idex_valid_q && memwb_valid_q && memwb_ctrl_q.mem_read && ((fwd_a_sel == 2'b10) || (fwd_b_sel == 2'b10))) \
  M(hz_forward_into_branch, rst_n && idex_valid_q && idex_ctrl_q.is_branch && ((fwd_a_sel != 2'b00) || (fwd_b_sel != 2'b00))) \
  M(br_resolved,            rst_n && br_valid_ex && !mem_stall) \
  M(br_taken,               rst_n && br_valid_ex && !mem_stall && branch_taken_ex) \
  M(br_not_taken,           rst_n && br_valid_ex && !mem_stall && !branch_taken_ex) \
  M(br_mispredict,          rst_n && br_mispredict_ex && !mem_stall) \
  M(br_predicted_taken_ok,  rst_n && br_valid_ex && !mem_stall && idex_pred_taken_q && !br_mispredict_ex) \
  M(br_predicted_not_taken_ok, rst_n && br_valid_ex && !mem_stall && !idex_pred_taken_q && !br_mispredict_ex) \
  M(br_type_beq,            rst_n && br_valid_ex && !mem_stall && (idex_ctrl_q.branch_funct3 == 3'b000)) \
  M(br_type_bne,            rst_n && br_valid_ex && !mem_stall && (idex_ctrl_q.branch_funct3 == 3'b001)) \
  M(br_type_blt,            rst_n && br_valid_ex && !mem_stall && (idex_ctrl_q.branch_funct3 == 3'b100)) \
  M(br_type_bge,            rst_n && br_valid_ex && !mem_stall && (idex_ctrl_q.branch_funct3 == 3'b101)) \
  M(br_type_bltu,           rst_n && br_valid_ex && !mem_stall && (idex_ctrl_q.branch_funct3 == 3'b110)) \
  M(br_type_bgeu,           rst_n && br_valid_ex && !mem_stall && (idex_ctrl_q.branch_funct3 == 3'b111)) \
  M(br_jal,                 rst_n && idex_valid_q && jump_taken_ex && !mem_stall && (idex_ctrl_q.opa_sel == OP_A_PC)) \
  M(br_jalr,                rst_n && idex_valid_q && jump_taken_ex && !mem_stall && (idex_ctrl_q.opa_sel == OP_A_RS1)) \
  M(exc_illegal_instr,      rst_n && trap_ex && (trap_cause_ex == CAUSE_ILLEGAL)) \
  M(exc_ecall,              rst_n && trap_ex && (trap_cause_ex == CAUSE_ECALL)) \
  M(exc_load_misaligned,    rst_n && trap_ex && (trap_cause_ex == CAUSE_LOAD_MISALIGNED)) \
  M(exc_store_misaligned,   rst_n && trap_ex && (trap_cause_ex == CAUSE_STORE_MISALIGNED)) \
  M(exc_deferred_by_mem_stall, rst_n && trap_raw_ex && mem_stall) \
  M(mem_load,               rst_n && exmem_valid_q && exmem_ctrl_q.mem_read && !mem_stall) \
  M(mem_store,              rst_n && exmem_valid_q && exmem_ctrl_q.mem_write && !mem_stall) \
  M(mem_subword_access,     rst_n && exmem_valid_q && (exmem_ctrl_q.mem_read || exmem_ctrl_q.mem_write) && !mem_stall && (exmem_ctrl_q.mem_size != 2'b10)) \
  M(mem_stall_cycle,        rst_n && mem_stall) \
  M(cache_hit,              rst_n && cache_acc_ev && !cache_miss_ev && !cache_filling_q) \
  M(cache_miss,             rst_n && cache_miss_ev) \
  M(tlb_hit,                rst_n && tlb_acc_ev && !tlb_walked_q) \
  M(tlb_miss_walk_started,  rst_n && tlb_walk_ev) \
  M(tlb_miss_serviced,      rst_n && tlb_acc_ev && tlb_walked_q)

module core_assertions import rv32i_pkg::*; (
    input  logic        clk,
    input  logic        rst_n,

    // IF / front end
    input  logic [31:0] if_pc,
    input  logic        ifid_valid_q,

    // ID/EX
    input  logic        idex_valid_q,
    input  ctrl_t       idex_ctrl_q,
    input  logic [4:0]  idex_rs1_addr_q,
    input  logic [4:0]  idex_rs2_addr_q,
    input  logic        idex_pred_taken_q,

    // EX/MEM
    input  logic        exmem_valid_q,
    input  ctrl_t       exmem_ctrl_q,
    input  logic [4:0]  exmem_rd_addr_q,

    // MEM/WB (retirement point)
    input  logic        memwb_valid_q,
    input  ctrl_t       memwb_ctrl_q,
    input  logic [4:0]  memwb_rd_addr_q,
    input  logic [31:0] memwb_pc4_q,

    // Hazard unit
    input  logic [1:0]  fwd_a_sel,
    input  logic [1:0]  fwd_b_sel,
    input  logic        stall_if,
    input  logic        bubble_ex,

    // Memory stall, redirects, exceptions, branches
    input  logic        mem_stall,
    input  logic        redirect_ex,
    input  logic [31:0] redirect_target_ex,
    input  logic        trap_ex,
    input  logic        trap_raw_ex,
    input  logic [3:0]  trap_cause_ex,
    input  logic        br_valid_ex,
    input  logic        branch_taken_ex,
    input  logic        br_mispredict_ex,
    input  logic        jump_taken_ex,

    // Memory-system statistics (cumulative counters from mem_stage)
    input  logic [31:0] perf_cache_acc,
    input  logic [31:0] perf_cache_miss,
    input  logic [31:0] perf_tlb_acc,
    input  logic [31:0] perf_tlb_miss
);

  // ---------------- Previous-cycle copies ----------------
  logic        p_rst_n, p_memwb_valid, p_mem_stall, p_stall_if, p_bubble_ex;
  logic        p_redirect_ex, p_trap_ex;
  logic [31:0] p_memwb_pc4, p_redirect_target;
  logic [31:0] p_cache_acc, p_cache_miss, p_tlb_acc, p_tlb_miss;
  logic        tlb_walked_q, cache_filling_q;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      p_rst_n           <= 1'b0;
      p_memwb_valid     <= 1'b0;
      p_mem_stall       <= 1'b0;
      p_stall_if        <= 1'b0;
      p_bubble_ex       <= 1'b0;
      p_redirect_ex     <= 1'b0;
      p_redirect_target <= 32'd0;
      p_trap_ex         <= 1'b0;
      p_memwb_pc4       <= 32'd0;
      p_cache_acc       <= 32'd0;
      p_cache_miss      <= 32'd0;
      p_tlb_acc         <= 32'd0;
      p_tlb_miss        <= 32'd0;
    end else begin
      p_rst_n           <= rst_n;
      p_memwb_valid     <= memwb_valid_q;
      p_mem_stall       <= mem_stall;
      p_stall_if        <= stall_if;
      p_bubble_ex       <= bubble_ex;
      p_redirect_ex     <= redirect_ex;
      p_redirect_target <= redirect_target_ex;
      p_trap_ex         <= trap_ex;
      p_memwb_pc4       <= memwb_pc4_q;
      p_cache_acc       <= perf_cache_acc;
      p_cache_miss      <= perf_cache_miss;
      p_tlb_acc         <= perf_tlb_acc;
      p_tlb_miss        <= perf_tlb_miss;
    end
  end

  // "previous cycle was also out of reset" -> previous-cycle values are meaningful
  logic p_ok;
  assign p_ok = rst_n && p_rst_n;

  // ---------------- Helper terms ----------------
  // A forward source is legal only if the slot is valid (not squashed),
  // writes a register, that register is not x0 and it matches the consumer.
  logic exmem_hit_a, exmem_hit_b, memwb_hit_a, memwb_hit_b;
  assign exmem_hit_a = exmem_valid_q && exmem_ctrl_q.reg_write && (exmem_rd_addr_q != 5'd0) &&
                       (exmem_rd_addr_q == idex_rs1_addr_q);
  assign exmem_hit_b = exmem_valid_q && exmem_ctrl_q.reg_write && (exmem_rd_addr_q != 5'd0) &&
                       (exmem_rd_addr_q == idex_rs2_addr_q);
  assign memwb_hit_a = memwb_valid_q && memwb_ctrl_q.reg_write && (memwb_rd_addr_q != 5'd0) &&
                       (memwb_rd_addr_q == idex_rs1_addr_q);
  assign memwb_hit_b = memwb_valid_q && memwb_ctrl_q.reg_write && (memwb_rd_addr_q != 5'd0) &&
                       (memwb_rd_addr_q == idex_rs2_addr_q);

  // Cache / TLB events, derived from the cumulative counters in mem_stage.
  // (A TLB miss is counted when its page walk starts, the access when it completes.)
  logic cache_acc_ev, cache_miss_ev, tlb_acc_ev, tlb_walk_ev;
  assign cache_acc_ev  = (perf_cache_acc  != p_cache_acc);
  assign cache_miss_ev = (perf_cache_miss != p_cache_miss);
  assign tlb_acc_ev    = (perf_tlb_acc    != p_tlb_acc);
  assign tlb_walk_ev   = (perf_tlb_miss   != p_tlb_miss);

  // A load miss is counted when its fill starts, the access when the fill is done;
  // a store miss is counted in the same cycle as its access.
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)                              cache_filling_q <= 1'b0;
    else if (cache_acc_ev)                   cache_filling_q <= 1'b0;
    else if (cache_miss_ev)                  cache_filling_q <= 1'b1;
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)            tlb_walked_q <= 1'b0;
    else if (tlb_acc_ev)   tlb_walked_q <= 1'b0;
    else if (tlb_walk_ev)  tlb_walked_q <= 1'b1;
  end

  // ---------------- Invariant checks ----------------
`define CHK_CNT(name, ante, cons, msg) int unsigned cnt_``name;
  `CHK_LIST(`CHK_CNT)

`define CHK_RUN(name, ante, cons, msg) \
  if (ante) begin \
    cnt_``name <= cnt_``name + 1; \
    name : assert (cons) else $error("%s", msg); \
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
`define CHK_RST(name, ante, cons, msg) cnt_``name <= 0;
      `CHK_LIST(`CHK_RST)
    end else begin
      `CHK_LIST(`CHK_RUN)
    end
  end

  // ---------------- Functional coverage ----------------
`define COV_CNT(name, cond) int unsigned ccnt_``name;
  `COV_LIST(`COV_CNT)

`define COV_RUN(name, cond) \
  always_ff @(posedge clk or negedge rst_n) begin \
    if (!rst_n)      ccnt_``name <= 0; \
    else if (cond)   ccnt_``name <= ccnt_``name + 1; \
  end \
  cp_``name : cover property (@(posedge clk) (cond));
  // cover properties only observe rst_n (it is async-reset elsewhere): not a CDC problem
  /* verilator lint_off SYNCASYNCNET */
  `COV_LIST(`COV_RUN)
  /* verilator lint_on SYNCASYNCNET */

  // ---------------- End-of-simulation report ----------------
  int unsigned n_cov_hit, n_cov_tot, n_chk_hit, n_chk_tot;
  bit rep_full, rep_dump;

  initial begin
    rep_full = $test$plusargs("COVREPORT");
    rep_dump = $test$plusargs("COVDUMP");
  end

  final begin
    n_cov_hit = 0; n_cov_tot = 0; n_chk_hit = 0; n_chk_tot = 0;
`define CHK_TALLY(name, ante, cons, msg) \
    n_chk_tot = n_chk_tot + 1; \
    if (cnt_``name != 0) n_chk_hit = n_chk_hit + 1;
    `CHK_LIST(`CHK_TALLY)
`define COV_TALLY(name, cond) \
    n_cov_tot = n_cov_tot + 1; \
    if (ccnt_``name != 0) n_cov_hit = n_cov_hit + 1;
    `COV_LIST(`COV_TALLY)

    if (rep_full) begin
      $display("---- core_assertions: invariant checks (times antecedent exercised) ----");
`define CHK_PRINT(name, ante, cons, msg) \
      $display("  %-36s %10d  %s", `"name`", cnt_``name, (cnt_``name != 0) ? "exercised" : "NEVER EXERCISED");
      `CHK_LIST(`CHK_PRINT)
      $display("---- core_assertions: functional coverage (cycles each point occurred) ----");
`define COV_PRINT(name, cond) \
      $display("  %-36s %10d  %s", `"name`", ccnt_``name, (ccnt_``name != 0) ? "HIT" : "-");
      `COV_LIST(`COV_PRINT)
    end
    if (rep_dump) begin
`define CHK_DUMP(name, ante, cons, msg) $display("CHKPT %s %0d", `"name`", cnt_``name);
      `CHK_LIST(`CHK_DUMP)
`define COV_DUMP(name, cond) $display("COVPT %s %0d", `"name`", ccnt_``name);
      `COV_LIST(`COV_DUMP)
    end
    $display("core_assertions: checks exercised %0d/%0d, coverage points hit %0d/%0d (no assertion failed)",
             n_chk_hit, n_chk_tot, n_cov_hit, n_cov_tot);
  end

endmodule : core_assertions
