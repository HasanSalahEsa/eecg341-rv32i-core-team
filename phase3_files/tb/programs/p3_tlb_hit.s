# ============================================================
# p3_tlb_hit.s - 4 different pages (256 B pages), revisited 50 times.
# 4 pages < 8 TLB entries -> only 4 compulsory TLB misses.
# Offsets 0x000/0x110/0x220/0x330 also land in different cache sets,
# so the cache hits too.
# Result: x6 = 50 * (1+2+3+4) = 500
# ============================================================
    li   x1, 0x000
    li   x2, 0x110
    li   x3, 0x220
    li   x4, 0x330
    li   x7, 1
    sw   x7, 0(x1)
    li   x7, 2
    sw   x7, 0(x2)
    li   x7, 3
    sw   x7, 0(x3)
    li   x7, 4
    sw   x7, 0(x4)
    li   x5, 50
    li   x6, 0
loop:
    lw   x8,  0(x1)
    lw   x9,  0(x2)
    lw   x10, 0(x3)
    lw   x11, 0(x4)
    add  x6, x6, x8
    add  x6, x6, x9
    add  x6, x6, x10
    add  x6, x6, x11
    addi x5, x5, -1
    bne  x5, x0, loop
    sw   x6, 0x40(x0)
    ebreak
