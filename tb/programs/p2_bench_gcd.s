# ============================================================
# p2_bench_gcd.s - Euclid by repeated subtraction over 6 pairs
# (benchmark). Data-dependent if/else branches plus JAL back-edges
# (JAL is resolved in EX and is NOT predicted by this design).
# gcds: 6 7 25 27 1 8 -> checksum x9 = 74 -> mem[100]
# ============================================================
    addi x1, x0, 48
    sw   x1, 0(x0)
    addi x1, x0, 18
    sw   x1, 4(x0)
    addi x1, x0, 35
    sw   x1, 8(x0)
    addi x1, x0, 14
    sw   x1, 12(x0)
    addi x1, x0, 100
    sw   x1, 16(x0)
    addi x1, x0, 75
    sw   x1, 20(x0)
    addi x1, x0, 81
    sw   x1, 24(x0)
    addi x1, x0, 27
    sw   x1, 28(x0)
    addi x1, x0, 17
    sw   x1, 32(x0)
    addi x1, x0, 5
    sw   x1, 36(x0)
    addi x1, x0, 64
    sw   x1, 40(x0)
    addi x1, x0, 40
    sw   x1, 44(x0)
    addi x10, x0, 0           # pointer
    addi x11, x0, 48          # end pointer (6 pairs * 8 bytes)
    addi x9, x0, 0            # checksum
next:
    lw   x1, 0(x10)
    lw   x2, 4(x10)
gcd:
    beq  x1, x2, done
    blt  x1, x2, less
    sub  x1, x1, x2
    j    gcd
less:
    sub  x2, x2, x1
    j    gcd
done:
    add  x9, x9, x1
    addi x10, x10, 8
    bne  x10, x11, next
    sw   x9, 100(x0)
    ebreak
