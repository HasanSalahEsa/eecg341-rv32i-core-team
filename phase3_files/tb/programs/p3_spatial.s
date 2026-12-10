# ============================================================
# p3_spatial.s - SPATIAL locality: sequential array sweeps
# Fill a[0..31] (32 words = 128 B = 8 cache lines), then sum it 4 times.
# Pass 1: 1 miss per 16-byte line (3 of 4 words hit). Passes 2-4: all hits.
# Result: x6 = 4 * (0+1+...+31) = 1984, stored at mem[0x40]
# ============================================================
    li   x3, 32               # words
    li   x1, 0x400            # base (virtual page 4)
    li   x2, 0
fill:
    sw   x2, 0(x1)
    addi x1, x1, 4
    addi x2, x2, 1
    bne  x2, x3, fill
    li   x5, 4                # passes
    li   x6, 0                # running sum
pass:
    li   x1, 0x400
    li   x2, 0
sum:
    lw   x4, 0(x1)
    add  x6, x6, x4
    addi x1, x1, 4
    addi x2, x2, 1
    bne  x2, x3, sum
    addi x5, x5, -1
    bne  x5, x0, pass
    sw   x6, 0x40(x0)
    ebreak
