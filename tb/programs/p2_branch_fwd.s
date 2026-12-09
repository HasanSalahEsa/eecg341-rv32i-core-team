# ============================================================
# p2_branch_fwd.s - branch operands that need forwarding/stall.
# The branch comparator must see the NEWEST register values.
# ============================================================
    addi x1, x0, 5
    addi x2, x0, 5
    beq  x1, x2, a_t          # x1,x2 forwarded from EX/MEM and MEM/WB
    addi x10, x0, 1           # must NOT retire
a_t:
    addi x3, x0, 9            # produce x3 right before the branch
    bne  x3, x0, b_t          # EX/MEM forward on rs1 (x3 != 0 -> taken)
    addi x11, x0, 2           # must NOT retire
b_t:
    addi x4, x0, 3
    addi x5, x0, 3
    beq  x4, x5, c_t          # A: MEM/WB (x4), B: EX/MEM (x5)
    addi x12, x0, 3           # must NOT retire
c_t:
    # ---- double hazard on a branch operand: EX/MEM must win ----
    addi x6, x0, 1
    addi x6, x0, 2
    addi x6, x0, 3
    addi x7, x0, 3
    beq  x6, x7, d_t          # x6 has two older writers in flight
    addi x13, x0, 4           # must NOT retire
d_t:
    # ---- load -> branch : load-use stall + MEM/WB forward ----
    addi x8, x0, 42
    sw   x8, 0(x0)
    lw   x9, 0(x0)
    beq  x9, x8, e_t          # STALL 1 cycle, then x9 forwarded
    addi x14, x0, 5           # must NOT retire
e_t:
    lw   x9, 0(x0)
    bne  x9, x8, f_n          # load -> bne, NOT taken (equal)
    addi x15, x0, 6           # retires
f_n:
    ebreak
