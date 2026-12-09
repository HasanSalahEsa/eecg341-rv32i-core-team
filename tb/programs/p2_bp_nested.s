# ============================================================
# p2_bp_nested.s - nested loops (benchmark + BHT/BTB test)
# 6 outer x 10 inner iterations ; x5 = 60 total inner iterations
# Inner BNE: taken 9 of every 10 times. Outer BNE: taken 5 of 6.
# The inner loop exit is the only "surprise" per outer iteration.
# ============================================================
    addi x1, x0, 0            # outer counter
    addi x2, x0, 6            # outer limit
    addi x5, x0, 0            # total inner iterations
outer:
    addi x3, x0, 0            # inner counter
    addi x4, x0, 10           # inner limit
inner:
    addi x5, x5, 1
    addi x3, x3, 1
    bne  x3, x4, inner
    addi x1, x1, 1
    bne  x1, x2, outer
    sw   x5, 0(x0)            # mem[0] = 60
    ebreak
