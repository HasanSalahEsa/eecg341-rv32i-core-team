# ============================================================
# p2_branch_flush.s - wrong-path instructions must never take
# effect: a store, a jump and another branch sit in the shadow
# of a taken branch.
# ============================================================
    addi x1, x0, 1
    addi x2, x0, 1
    addi x5, x0, 99
    sw   x5, 0(x0)            # mem[0] = 99 (architectural)
    beq  x1, x2, t1           # taken
    sw   x1, 0(x0)            # shadow STORE: must NOT write memory
    addi x6, x0, 1            # shadow: must NOT retire
t1:
    beq  x1, x2, t2           # taken
    jal  x7, bad              # shadow JAL: must NOT retire / must NOT jump
    addi x8, x0, 1
t2:
    beq  x1, x2, t3           # taken
    beq  x1, x2, bad          # shadow BRANCH (would be taken): must NOT execute
    addi x9, x0, 1
t3:
    lw   x10, 0(x0)           # must still read 99
    ebreak
bad:
    addi x31, x0, 255         # reached only by a bug
    ebreak
