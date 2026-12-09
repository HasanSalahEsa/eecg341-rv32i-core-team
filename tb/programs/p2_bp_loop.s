# ============================================================
# p2_bp_loop.s - single counted loop (benchmark + BHT/BTB test)
# sum = 1 + 2 + ... + 60 = 1830 ; mem[0] = sum
# One backward BNE: taken 59 times, not-taken once (loop exit).
# ============================================================
    addi x1, x0, 1            # i = 1
    addi x2, x0, 61           # limit
    addi x3, x0, 0            # sum = 0
loop:
    add  x3, x3, x1           # sum += i
    addi x1, x1, 1            # i++
    bne  x1, x2, loop
    sw   x3, 0(x0)
    ebreak
