# ============================================================
# p2_bench_sort.s - bubble sort of 8 signed words (benchmark)
# Data-dependent compare/swap branch inside nested loops, with
# a load -> branch dependency on every iteration (load-use stall).
# Result: mem[0..28] = 1 2 3 4 5 7 8 9  (also read back into x21..x28)
# ============================================================
    addi x1, x0, 5
    sw   x1, 0(x0)
    addi x1, x0, 3
    sw   x1, 4(x0)
    addi x1, x0, 8
    sw   x1, 8(x0)
    addi x1, x0, 1
    sw   x1, 12(x0)
    addi x1, x0, 9
    sw   x1, 16(x0)
    addi x1, x0, 2
    sw   x1, 20(x0)
    addi x1, x0, 7
    sw   x1, 24(x0)
    addi x1, x0, 4
    sw   x1, 28(x0)
    addi x13, x0, 7           # passes = n-1
pass:
    addi x11, x0, 0           # byte offset of a[j]
    addi x12, x13, 0          # compares in this pass
cmp:
    lw   x5, 0(x11)           # a[j]
    lw   x6, 4(x11)           # a[j+1]
    bge  x6, x5, noswap       # load -> branch: a[j+1] >= a[j] -> already ordered
    sw   x6, 0(x11)
    sw   x5, 4(x11)
noswap:
    addi x11, x11, 4
    addi x12, x12, -1
    bne  x12, x0, cmp
    addi x13, x13, -1
    bne  x13, x0, pass
    lw   x21, 0(x0)
    lw   x22, 4(x0)
    lw   x23, 8(x0)
    lw   x24, 12(x0)
    lw   x25, 16(x0)
    lw   x26, 20(x0)
    lw   x27, 24(x0)
    lw   x28, 28(x0)
    ebreak
