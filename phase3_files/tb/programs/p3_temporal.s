# ============================================================
# p3_temporal.s - TEMPORAL locality: the same 4 words, 100 times
# Only the first touch of the line misses; everything else hits.
# Result: x6 = 100 * (1+2+3+4) = 1000
# ============================================================
    li   x1, 0x400
    li   x2, 1
    sw   x2, 0(x1)
    li   x2, 2
    sw   x2, 4(x1)
    li   x2, 3
    sw   x2, 8(x1)
    li   x2, 4
    sw   x2, 12(x1)
    li   x5, 100
    li   x6, 0
loop:
    lw   x7, 0(x1)
    lw   x8, 4(x1)
    lw   x9, 8(x1)
    lw   x10, 12(x1)
    add  x6, x6, x7
    add  x6, x6, x8
    add  x6, x6, x9
    add  x6, x6, x10
    addi x5, x5, -1
    bne  x5, x0, loop
    sw   x6, 0x40(x0)
    ebreak
