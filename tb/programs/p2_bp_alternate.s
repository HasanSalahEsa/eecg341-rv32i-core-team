# ============================================================
# p2_bp_alternate.s - data-dependent branch that alternates
# taken / not-taken every iteration (worst case for a 2-bit
# counter) plus the loop branch (predictable).
# x3 counts the iterations where the low bit of i was 1.
# ============================================================
    addi x1, x0, 0            # i = 0
    addi x2, x0, 80           # limit
    addi x3, x0, 0
loop:
    andi x5, x1, 1
    beq  x5, x0, skip         # alternates: taken, not, taken, not ...
    addi x3, x3, 1
skip:
    addi x1, x1, 1
    bne  x1, x2, loop
    sw   x3, 0(x0)            # mem[0] = 40
    ebreak
