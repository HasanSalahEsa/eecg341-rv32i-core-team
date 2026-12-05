// ============================================================
// hazard_unit.sv - Phase 1: forwarding + 1-cycle load-use stall
// ------------------------------------------------------------
// fwd_*_sel encodings (consumed by ex_stage.sv):
//   2'b00 = no forwarding (use ID/EX register value)
//   2'b01 = forward from EX/MEM  (priority over MEM/WB)
//   2'b10 = forward from MEM/WB
// ============================================================
module hazard_unit import rv32i_pkg::*; (
    input  logic [4:0] id_rs1_addr,
    input  logic [4:0] id_rs2_addr,

    input  logic [4:0] idex_rs1_addr,
    input  logic [4:0] idex_rs2_addr,
    input  logic [4:0] idex_rd_addr,
    input  logic       idex_mem_read,

    input  logic [4:0] exmem_rd_addr,
    input  logic       exmem_reg_write,

    input  logic [4:0] memwb_rd_addr,
    input  logic       memwb_reg_write,

    output logic [1:0] fwd_a_sel,
    output logic [1:0] fwd_b_sel,
    output logic       stall_if,
    output logic       stall_id,
    output logic       bubble_ex
);

  logic exmem_hit_a, exmem_hit_b;
  logic memwb_hit_a, memwb_hit_b;
  logic load_use;

  // ---------------- Forwarding ----------------
  // A hit requires: the producer writes a register, that register is
  // not x0, and it matches the source register of the instruction in EX.
  always_comb begin
    exmem_hit_a = exmem_reg_write && (exmem_rd_addr != 5'd0) &&
                  (exmem_rd_addr == idex_rs1_addr);
    exmem_hit_b = exmem_reg_write && (exmem_rd_addr != 5'd0) &&
                  (exmem_rd_addr == idex_rs2_addr);
    memwb_hit_a = memwb_reg_write && (memwb_rd_addr != 5'd0) &&
                  (memwb_rd_addr == idex_rs1_addr);
    memwb_hit_b = memwb_reg_write && (memwb_rd_addr != 5'd0) &&
                  (memwb_rd_addr == idex_rs2_addr);

    // EX/MEM has priority over MEM/WB (double data hazard -> newest value)
    if      (exmem_hit_a) fwd_a_sel = 2'b01;
    else if (memwb_hit_a) fwd_a_sel = 2'b10;
    else                  fwd_a_sel = 2'b00;

    if      (exmem_hit_b) fwd_b_sel = 2'b01;
    else if (memwb_hit_b) fwd_b_sel = 2'b10;
    else                  fwd_b_sel = 2'b00;
  end

  // ---------------- Load-use stall ----------------
  // Load in EX, consumer in ID -> freeze PC and IF/ID, bubble ID/EX.
  // Next cycle the bubble sits in ID/EX (mem_read = 0), so the stall
  // lasts exactly one cycle; the load result is then forwarded from MEM/WB.
  always_comb begin
    load_use = idex_mem_read && (idex_rd_addr != 5'd0) &&
               ((idex_rd_addr == id_rs1_addr) || (idex_rd_addr == id_rs2_addr));
    stall_if  = load_use;
    stall_id  = load_use;
    bubble_ex = load_use;
  end

endmodule : hazard_unit
