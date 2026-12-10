# ============================================================
# p3_subword.s - FUNCTIONAL check: lb/lbu/lh/lhu/sb/sh through the cache
# (hits, line merges, eviction + refill from write-through memory).
# Compared against the golden model through the retire trace.
# ============================================================
    li   x1, 0x400
    li   x2, 0x8899AABB
    sw   x2, 0(x1)            # store miss (no-write-allocate)
    lw   x3, 0(x1)            # load miss -> line fill
    lb   x4, 0(x1)            # hits below
    lb   x5, 1(x1)
    lb   x6, 2(x1)
    lb   x7, 3(x1)
    lbu  x8, 3(x1)
    lbu  x9, 0(x1)
    lh   x10, 0(x1)
    lh   x11, 2(x1)
    lhu  x12, 2(x1)
    lhu  x13, 0(x1)
    li   x14, 0x55
    sb   x14, 1(x1)           # store hit: merge one byte lane
    lw   x15, 0(x1)
    sh   x2, 2(x1)            # store hit: merge a halfword
    lw   x16, 0(x1)
    sb   x14, 7(x1)           # another word of the same line
    lw   x17, 4(x1)
    li   x20, 0x500           # same set as 0x400 (direct-mapped) -> evicts it
    lw   x21, 0(x20)
    lw   x22, 0(x1)           # refill from memory: must equal x16
    lw   x23, 4(x1)           # must equal x17
    lb   x24, 7(x1)
    ebreak
