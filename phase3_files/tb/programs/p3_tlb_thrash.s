# ============================================================
# p3_tlb_thrash.s - 10 pages visited round-robin, 20 rounds.
# 10 pages > 8 TLB entries with FIFO replacement -> every access misses
# the TLB (classic cyclic-access worst case), while the cache still hits
# (the 10 addresses fall in 10 different sets).
# Address k*0x110 -> page k, set k. Result: x6 = 20 * (0+1+...+9) = 900
# ============================================================
    li   x1, 0
    li   x2, 0                # k
    li   x3, 10               # pages
init:
    sw   x2, 0(x1)
    addi x1, x1, 0x110
    addi x2, x2, 1
    bne  x2, x3, init
    li   x5, 20               # rounds
    li   x6, 0
round:
    li   x1, 0
    li   x2, 0
walk:
    lw   x4, 0(x1)
    add  x6, x6, x4
    addi x1, x1, 0x110
    addi x2, x2, 1
    bne  x2, x3, walk
    addi x5, x5, -1
    bne  x5, x0, round
    sw   x6, 0x40(x0)
    ebreak
