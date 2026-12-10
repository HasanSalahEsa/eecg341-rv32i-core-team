# ============================================================
# p3_conflict.s - CONFLICT misses
# A = 0x400 and B = 0x500 are 256 B apart = NUM_SETS*BLOCK_SIZE, so they
# map to the SAME set. Direct-mapped (ASSOC=1): every load evicts the other
# -> ~100% miss. 2-way (ASSOC=2): both fit -> ~100% hit after warm-up.
# Result: x6 = 50 * (0x11 + 0x22) = 1650
# ============================================================
    li   x1, 0x400
    li   x2, 0x500
    li   x3, 0x11
    li   x4, 0x22
    sw   x3, 0(x1)
    sw   x4, 0(x2)
    li   x5, 50
    li   x6, 0
loop:
    lw   x7, 0(x1)
    lw   x8, 0(x2)
    add  x6, x6, x7
    add  x6, x6, x8
    addi x5, x5, -1
    bne  x5, x0, loop
    sw   x6, 0x40(x0)
    ebreak
