# ============================================================
# p2_branch_types.s - all 6 branch types, taken AND not-taken.
# Each branch is followed by a "shadow" instruction that must
# retire ONLY when the branch is NOT taken. The golden-model
# trace diff proves no wrong-path instruction ever retires.
#   x1 = 5, x2 = 5, x3 = -3 (0xfffffffd), x4 = 7
# ============================================================
    addi x1, x0, 5
    addi x2, x0, 5
    addi x3, x0, -3
    addi x4, x0, 7
    # ---- BEQ ----
    beq  x1, x2, beq_t        # taken (5 == 5)
    addi x10, x0, 1           # shadow: must NOT retire
beq_t:
    beq  x1, x4, beq_n        # not taken (5 != 7)
    addi x11, x0, 2           # shadow: retires
beq_n:
    # ---- BNE ----
    bne  x1, x4, bne_t        # taken
    addi x12, x0, 3           # must NOT retire
bne_t:
    bne  x1, x2, bne_n        # not taken
    addi x13, x0, 4           # retires
bne_n:
    # ---- BLT (signed) ----
    blt  x3, x4, blt_t        # taken  (-3 < 7 signed)
    addi x14, x0, 5           # must NOT retire
blt_t:
    blt  x4, x3, blt_n        # not taken (7 < -3 false)
    addi x15, x0, 6           # retires
blt_n:
    # ---- BGE (signed) ----
    bge  x4, x3, bge_t        # taken  (7 >= -3)
    addi x16, x0, 7           # must NOT retire
bge_t:
    bge  x3, x4, bge_n        # not taken
    addi x17, x0, 8           # retires
bge_n:
    # ---- BLTU (unsigned: 0xfffffffd is huge) ----
    bltu x4, x3, bltu_t       # taken  (7 < 0xfffffffd unsigned)
    addi x18, x0, 9           # must NOT retire
bltu_t:
    bltu x3, x4, bltu_n       # not taken
    addi x19, x0, 10          # retires
bltu_n:
    # ---- BGEU ----
    bgeu x3, x4, bgeu_t       # taken  (0xfffffffd >= 7 unsigned)
    addi x20, x0, 11          # must NOT retire
bgeu_t:
    bgeu x4, x3, bgeu_n       # not taken
    addi x21, x0, 12          # retires
bgeu_n:
    # ---- equal operands: BGE taken, BLT not taken ----
    bge  x1, x2, eq_t         # taken (5 >= 5)
    addi x22, x0, 13          # must NOT retire
eq_t:
    blt  x1, x2, eq_n         # not taken (5 < 5 false)
    addi x23, x0, 14          # retires
eq_n:
    ebreak
