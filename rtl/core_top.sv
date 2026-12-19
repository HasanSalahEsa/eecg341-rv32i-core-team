// ============================================================
// core_top.sv — 5-stage in-order RV32I pipeline top level.
//
// Retirement is observed by tb/tb_core.sv via hierarchical
// references into the MEM/WB registers (memwb_*_q). Do not
// rename those signals without updating tb/tb_core.sv.
// ============================================================
module core_top import rv32i_pkg::*; (
    input logic clk,
    input logic rst_n
);

  // ================= IF =================
  logic [31:0] if_pc, if_instr;
  logic        stall_if, stall_id, bubble_ex;
  logic        jump_taken_ex;
  logic [31:0] jump_target_ex;
  logic        branch_taken_ex;
  logic [31:0] branch_target_ex;
  logic        redirect_ex;          // any EX-stage PC redirect (jump / branch mispredict)
  logic [31:0] redirect_target_ex;
  logic        ex_misaligned;
  logic        if_pred_taken;        // prediction for the PC being fetched
  logic [31:0] if_pred_target;
  logic        mem_stall;            // Phase 3: MEM stage waiting on TLB walk / cache fill
  logic [31:0] ex_fwd_a_val, ex_fwd_b_val; // operands after forwarding (EX stage view)

  if_stage if_stage_inst (
      .clk           (clk),
      .rst_n         (rst_n),
      .stall         (stall_if || mem_stall),
      .pc_sel_jump   (redirect_ex),
      .pc_jump_target(redirect_target_ex),
      .pred_taken    (if_pred_taken),
      .pred_target   (if_pred_target),
      .pc_out        (if_pc),
      .instr_out     (if_instr)
  );

  // ============== IF/ID register ==============
  logic        ifid_valid_q;
  logic [31:0] ifid_pc_q, ifid_instr_q;
  logic        ifid_pred_taken_q;
  logic [31:0] ifid_pred_target_q;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      ifid_valid_q <= 1'b0;
      ifid_pc_q    <= 32'd0;
      ifid_instr_q <= 32'h0000_0013; // NOP
      ifid_pred_taken_q  <= 1'b0;
      ifid_pred_target_q <= 32'd0;
    end else if (redirect_ex) begin
      ifid_valid_q <= 1'b0;
      ifid_pc_q    <= 32'd0;
      ifid_instr_q <= 32'h0000_0013;
      ifid_pred_taken_q  <= 1'b0;
      ifid_pred_target_q <= 32'd0;
    end else if (!stall_id && !mem_stall) begin
      ifid_valid_q <= 1'b1;
      ifid_pc_q    <= if_pc;
      ifid_instr_q <= if_instr;
      ifid_pred_taken_q  <= if_pred_taken;
      ifid_pred_target_q <= if_pred_target;
    end
  end

  // ================= ID =================
  logic [4:0]  id_rs1_addr, id_rs2_addr, id_rd_addr;
  logic [31:0] id_rs1_data, id_rs2_data, id_imm;
  ctrl_t       id_ctrl;

  logic [4:0]  wb_rd_addr;
  logic [31:0] wb_rd_data;
  logic        wb_rd_we;

  id_stage id_stage_inst (
      .clk       (clk),
      .instr     (ifid_instr_q),
      .wb_rd_addr(wb_rd_addr),
      .wb_rd_data(wb_rd_data),
      .wb_rd_we  (wb_rd_we),
      .rs1_addr  (id_rs1_addr),
      .rs2_addr  (id_rs2_addr),
      .rd_addr   (id_rd_addr),
      .rs1_data  (id_rs1_data),
      .rs2_data  (id_rs2_data),
      .imm       (id_imm),
      .ctrl      (id_ctrl)
  );

  // ============== ID/EX register ==============
  logic        idex_valid_q;
  logic [31:0] idex_pc_q, idex_rs1_q, idex_rs2_q, idex_imm_q;
  logic [4:0]  idex_rs1_addr_q, idex_rs2_addr_q, idex_rd_addr_q;
  ctrl_t       idex_ctrl_q;
  logic        idex_pred_taken_q;
  logic [31:0] idex_pred_target_q;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      idex_valid_q    <= 1'b0;
      idex_ctrl_q     <= '0;
      idex_pc_q       <= 32'd0;
      idex_rs1_q      <= 32'd0;
      idex_rs2_q      <= 32'd0;
      idex_imm_q      <= 32'd0;
      idex_rs1_addr_q <= 5'd0;
      idex_rs2_addr_q <= 5'd0;
      idex_rd_addr_q  <= 5'd0;
      idex_pred_taken_q  <= 1'b0;
      idex_pred_target_q <= 32'd0;
    end else if (mem_stall) begin
      // Phase 3: freeze EX. MEM/WB turns into a bubble while we wait, so a
      // value being forwarded from it must be latched into the ID/EX operand
      // registers now, or the instruction in EX would lose it.
      idex_rs1_q      <= ex_fwd_a_val;
      idex_rs2_q      <= ex_fwd_b_val;
    end else if (redirect_ex || bubble_ex) begin
      idex_valid_q    <= 1'b0;
      idex_ctrl_q     <= '0;
      idex_pc_q       <= 32'd0;
      idex_rs1_q      <= 32'd0;
      idex_rs2_q      <= 32'd0;
      idex_imm_q      <= 32'd0;
      idex_rs1_addr_q <= 5'd0;
      idex_rs2_addr_q <= 5'd0;
      idex_rd_addr_q  <= 5'd0;
      idex_pred_taken_q  <= 1'b0;
      idex_pred_target_q <= 32'd0;
    end else begin
      idex_valid_q    <= ifid_valid_q;
      idex_ctrl_q     <= ifid_valid_q ? id_ctrl : '0;
      idex_pc_q       <= ifid_pc_q;
      idex_rs1_q      <= id_rs1_data;
      idex_rs2_q      <= id_rs2_data;
      idex_imm_q      <= id_imm;
      idex_rs1_addr_q <= id_rs1_addr;
      idex_rs2_addr_q <= id_rs2_addr;
      idex_rd_addr_q  <= id_rd_addr;
      idex_pred_taken_q  <= ifid_pred_taken_q;
      idex_pred_target_q <= ifid_pred_target_q;
    end
  end

  // ================= EX =================
  logic [31:0] ex_alu_result, ex_store_data;
  logic [1:0]  fwd_a_sel, fwd_b_sel;
  logic [31:0] exmem_alu_result_q, exmem_pc4_q, exmem_fwd_data, memwb_wb_data_q;
  ctrl_t       exmem_ctrl_q;

  // Forward PC+4 for JAL/JALR, otherwise ALU result
  assign exmem_fwd_data = (exmem_ctrl_q.wb_sel == WB_PC4) ? exmem_pc4_q : exmem_alu_result_q;

  assign ex_fwd_a_val = (fwd_a_sel == 2'b01) ? exmem_fwd_data :
                        (fwd_a_sel == 2'b10) ? memwb_wb_data_q : idex_rs1_q;
  assign ex_fwd_b_val = (fwd_b_sel == 2'b01) ? exmem_fwd_data :
                        (fwd_b_sel == 2'b10) ? memwb_wb_data_q : idex_rs2_q;

  ex_stage ex_stage_inst (
      .ctrl          (idex_ctrl_q),
      .pc            (idex_pc_q),
      .rs1_data      (idex_rs1_q),
      .rs2_data      (idex_rs2_q),
      .imm           (idex_imm_q),
      .fwd_a_sel     (fwd_a_sel),
      .fwd_b_sel     (fwd_b_sel),
      .fwd_exmem_data(exmem_fwd_data),
      .fwd_memwb_data(memwb_wb_data_q),
      .alu_result    (ex_alu_result),
      .store_data    (ex_store_data),
      .jump_target   (jump_target_ex),
      .jump_taken    (jump_taken_ex),
      .branch_taken  (branch_taken_ex),
      .branch_target (branch_target_ex),
      .misaligned    (ex_misaligned)
  );

  // ============== Branch resolution & redirect (Phase 2) ==============
  // The predictor chose the PC fetched right after this branch (its target if
  // predicted taken, else PC+4). The branch is mispredicted when its real next
  // PC differs from that (wrong direction, or wrong target).
  logic        br_valid_ex, br_mispredict_ex;
  logic [31:0] br_actual_next_ex, br_pred_next_ex;

  assign br_valid_ex       = idex_valid_q && idex_ctrl_q.is_branch;
  assign br_actual_next_ex = branch_taken_ex ? branch_target_ex : (idex_pc_q + 32'd4);
  assign br_pred_next_ex   = idex_pred_taken_q ? idex_pred_target_q : (idex_pc_q + 32'd4);
  assign br_mispredict_ex  = br_valid_ex && (br_actual_next_ex != br_pred_next_ex);

  // ============== Branch predictor (Phase 2) ==============
  // Queried at fetch with the PC being fetched; trained in EX by every
  // resolved (valid) branch.
  branch_predictor #(.ENTRIES(64)) branch_predictor_inst (
      .clk          (clk),
      .rst_n        (rst_n),
      .fetch_pc     (if_pc),
      .pred_taken   (if_pred_taken),
      .pred_target  (if_pred_target),
      .update_en    (br_valid_ex && !mem_stall),
      .update_pc    (idex_pc_q),
      .update_taken (branch_taken_ex),
      .update_target(branch_target_ex)
  );

  // ============== Exceptions (Phase 2) ==============
  // Detected in EX for the oldest non-retired instruction, so every older
  // instruction is already in MEM/WB (precise) and every younger one is in
  // IF/ID or ID/EX (flushed by redirect_ex).
  logic       trap_ex;
  logic [3:0] trap_cause_ex;

  logic trap_raw_ex;
  assign trap_raw_ex = idex_valid_q &&
                   (idex_ctrl_q.illegal || idex_ctrl_q.is_ecall || ex_misaligned);
  // EX is frozen while MEM waits, so nothing in EX may take effect yet.
  assign trap_ex = trap_raw_ex && !mem_stall;

  always_comb begin
    if      (idex_ctrl_q.illegal)   trap_cause_ex = CAUSE_ILLEGAL;
    else if (idex_ctrl_q.is_ecall)  trap_cause_ex = CAUSE_ECALL;
    else if (idex_ctrl_q.mem_write) trap_cause_ex = CAUSE_STORE_MISALIGNED;
    else                            trap_cause_ex = CAUSE_LOAD_MISALIGNED;
  end

  // Debug-only trap status (visible in the waveform; not architectural CSRs)
  logic [31:0] trap_pc_q;
  logic [3:0]  trap_cause_q;
  logic [15:0] trap_count_q;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      trap_pc_q    <= 32'd0;
      trap_cause_q <= 4'd0;
      trap_count_q <= 16'd0;
    end else if (trap_ex) begin
      trap_pc_q    <= idex_pc_q;
      trap_cause_q <= trap_cause_ex;
      trap_count_q <= trap_count_q + 16'd1;
    end
  end

  // Redirect priority: exception > branch mispredict > jump
  assign redirect_ex        = (trap_raw_ex || jump_taken_ex || br_mispredict_ex) && !mem_stall;
  assign redirect_target_ex = trap_ex          ? TRAP_VECTOR :
                              br_mispredict_ex ? br_actual_next_ex :
                                                 jump_target_ex;

  // ============== EX/MEM register ==============
  logic        exmem_valid_q;
  logic [31:0] exmem_store_data_q;
  logic [4:0]  exmem_rd_addr_q;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      exmem_valid_q      <= 1'b0;
      exmem_ctrl_q       <= '0;
      exmem_alu_result_q <= 32'd0;
      exmem_store_data_q <= 32'd0;
      exmem_pc4_q        <= 32'd0;
      exmem_rd_addr_q    <= 5'd0;
    end else if (mem_stall) begin
      // Phase 3: hold the instruction in MEM until its access completes.
    end else if (trap_ex) begin
      // Precise exception: the faulting instruction is squashed here, so it
      // never reaches MEM/WB (no register write, no memory write, no retire).
      // Older instructions (already in MEM/WB) complete normally.
      exmem_valid_q      <= 1'b0;
      exmem_ctrl_q       <= '0;
      exmem_alu_result_q <= 32'd0;
      exmem_store_data_q <= 32'd0;
      exmem_pc4_q        <= 32'd0;
      exmem_rd_addr_q    <= 5'd0;
    end else begin
      exmem_valid_q      <= idex_valid_q;
      exmem_ctrl_q       <= idex_ctrl_q;
      exmem_alu_result_q <= ex_alu_result;
      exmem_store_data_q <= ex_store_data;
      exmem_pc4_q        <= idex_pc_q + 32'd4;
      exmem_rd_addr_q    <= idex_rd_addr_q;
    end
  end

  // ================= MEM =================
  logic [31:0] mem_rdata;

  logic [31:0] perf_cache_acc, perf_cache_miss, perf_tlb_acc, perf_tlb_miss, perf_mem_stalls;

  mem_stage mem_stage_inst (
      .clk              (clk),
      .rst_n            (rst_n),
      .valid            (exmem_valid_q),
      .ctrl             (exmem_ctrl_q),
      .alu_result       (exmem_alu_result_q),
      .store_data       (exmem_store_data_q),
      .mem_rdata        (mem_rdata),
      .mem_stall        (mem_stall),
      .perf_cache_acc   (perf_cache_acc),
      .perf_cache_miss  (perf_cache_miss),
      .perf_tlb_acc     (perf_tlb_acc),
      .perf_tlb_miss    (perf_tlb_miss),
      .perf_stall_cycles(perf_mem_stalls)
  );

  // ============== MEM/WB register ==============
  logic        memwb_valid_q;
  ctrl_t       memwb_ctrl_q;
  logic [31:0] memwb_alu_result_q, memwb_mem_rdata_q, memwb_pc4_q;
  logic [31:0] memwb_store_addr_q, memwb_store_data_q;
  logic [4:0]  memwb_rd_addr_q;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      memwb_valid_q       <= 1'b0;
      memwb_ctrl_q        <= '0;
      memwb_alu_result_q  <= 32'd0;
      memwb_mem_rdata_q   <= 32'd0;
      memwb_pc4_q         <= 32'd0;
      memwb_rd_addr_q     <= 5'd0;
      memwb_store_addr_q  <= 32'd0;
      memwb_store_data_q  <= 32'd0;
    end else if (mem_stall) begin
      // Phase 3: the access in MEM is not done yet -> bubble into WB.
      memwb_valid_q       <= 1'b0;
      memwb_ctrl_q        <= '0;
      memwb_alu_result_q  <= 32'd0;
      memwb_mem_rdata_q   <= 32'd0;
      memwb_pc4_q         <= 32'd0;
      memwb_rd_addr_q     <= 5'd0;
      memwb_store_addr_q  <= 32'd0;
      memwb_store_data_q  <= 32'd0;
    end else begin
      memwb_valid_q       <= exmem_valid_q;
      memwb_ctrl_q        <= exmem_ctrl_q;
      memwb_alu_result_q  <= exmem_alu_result_q;
      memwb_mem_rdata_q   <= mem_rdata;
      memwb_pc4_q         <= exmem_pc4_q;
      memwb_rd_addr_q     <= exmem_rd_addr_q;
      memwb_store_addr_q  <= exmem_alu_result_q;
      memwb_store_data_q  <= exmem_store_data_q;
    end
  end

  // ================= WB =================
  wb_stage wb_stage_inst (
      .ctrl      (memwb_ctrl_q),
      .alu_result(memwb_alu_result_q),
      .mem_rdata (memwb_mem_rdata_q),
      .pc_plus4  (memwb_pc4_q),
      .wb_data   (memwb_wb_data_q)
  );

  assign wb_rd_addr = memwb_rd_addr_q;
  assign wb_rd_data = memwb_wb_data_q;
  assign wb_rd_we   = memwb_valid_q && memwb_ctrl_q.reg_write;

  // ================= Hazard Unit =================
  hazard_unit hazard_unit_inst (
      .id_rs1_addr    (id_rs1_addr),
      .id_rs2_addr    (id_rs2_addr),
      .idex_rs1_addr  (idex_rs1_addr_q),
      .idex_rs2_addr  (idex_rs2_addr_q),
      .idex_rd_addr   (idex_rd_addr_q),
      .idex_mem_read  (idex_valid_q && idex_ctrl_q.mem_read),
      .exmem_rd_addr  (exmem_rd_addr_q),
      .exmem_reg_write(exmem_valid_q && exmem_ctrl_q.reg_write),
      .memwb_rd_addr  (memwb_rd_addr_q),
      .memwb_reg_write(memwb_valid_q && memwb_ctrl_q.reg_write),
      .fwd_a_sel      (fwd_a_sel),
      .fwd_b_sel      (fwd_b_sel),
      .stall_if       (stall_if),
      .stall_id       (stall_id),
      .bubble_ex      (bubble_ex)
  );

  // ============== Performance counters (simulation statistics) ==============
  // Read by tb/tb_core.sv when EBREAK retires. They do not affect the datapath.
  logic [31:0] perf_retired;      // instructions that reached WB (valid)
  logic [31:0] perf_branches;     // conditional branches resolved in EX
  logic [31:0] perf_taken;        // ... of which taken
  logic [31:0] perf_mispredicts;  // ... of which mispredicted (2-cycle flush each)
  logic [31:0] perf_jumps;        // JAL / JALR (always redirect from EX, never predicted)
  logic [31:0] perf_load_stalls;  // load-use stall cycles

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      perf_retired     <= 32'd0;
      perf_branches    <= 32'd0;
      perf_taken       <= 32'd0;
      perf_mispredicts <= 32'd0;
      perf_jumps       <= 32'd0;
      perf_load_stalls <= 32'd0;
    end else begin
      if (memwb_valid_q)                  perf_retired     <= perf_retired     + 32'd1;
      if (br_valid_ex && !mem_stall)     perf_branches    <= perf_branches    + 32'd1;
      if (br_valid_ex && branch_taken_ex && !mem_stall) perf_taken <= perf_taken       + 32'd1;
      if (br_mispredict_ex && !mem_stall)  perf_mispredicts <= perf_mispredicts + 32'd1;
      if (idex_valid_q && jump_taken_ex && !mem_stall) perf_jumps <= perf_jumps       + 32'd1;
      if (stall_if && !redirect_ex && !mem_stall) perf_load_stalls <= perf_load_stalls + 32'd1; // a stall overridden by a trap flush costs nothing
    end
  end

  // ============== BONUS: pipeline invariant assertions + functional coverage ==============
  // Observation only (all ports are inputs): see rtl/core_assertions.sv.
  core_assertions core_assertions_inst (
      .clk               (clk),
      .rst_n             (rst_n),
      .if_pc             (if_pc),
      .ifid_valid_q      (ifid_valid_q),
      .idex_valid_q      (idex_valid_q),
      .idex_ctrl_q       (idex_ctrl_q),
      .idex_rs1_addr_q   (idex_rs1_addr_q),
      .idex_rs2_addr_q   (idex_rs2_addr_q),
      .idex_pred_taken_q (idex_pred_taken_q),
      .exmem_valid_q     (exmem_valid_q),
      .exmem_ctrl_q      (exmem_ctrl_q),
      .exmem_rd_addr_q   (exmem_rd_addr_q),
      .memwb_valid_q     (memwb_valid_q),
      .memwb_ctrl_q      (memwb_ctrl_q),
      .memwb_rd_addr_q   (memwb_rd_addr_q),
      .memwb_pc4_q       (memwb_pc4_q),
      .fwd_a_sel         (fwd_a_sel),
      .fwd_b_sel         (fwd_b_sel),
      .stall_if          (stall_if),
      .bubble_ex         (bubble_ex),
      .mem_stall         (mem_stall),
      .redirect_ex       (redirect_ex),
      .redirect_target_ex(redirect_target_ex),
      .trap_ex           (trap_ex),
      .trap_raw_ex       (trap_raw_ex),
      .trap_cause_ex     (trap_cause_ex),
      .br_valid_ex       (br_valid_ex),
      .branch_taken_ex   (branch_taken_ex),
      .br_mispredict_ex  (br_mispredict_ex),
      .jump_taken_ex     (jump_taken_ex),
      .perf_cache_acc    (perf_cache_acc),
      .perf_cache_miss   (perf_cache_miss),
      .perf_tlb_acc      (perf_tlb_acc),
      .perf_tlb_miss     (perf_tlb_miss)
  );

endmodule : core_top
