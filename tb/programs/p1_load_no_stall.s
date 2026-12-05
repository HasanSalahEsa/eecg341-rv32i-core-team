# Cases that must NOT stall: gap of one instruction, and load to x0.
# Expect 0 stalls.
    addi x1, x0, 9       # x1 = 9
    sw   x1, 0(x0)       # mem[0] = 9
    lw   x2, 0(x0)       # x2 = 9
    addi x5, x0, 1       # independent instruction (the gap)
    add  x3, x2, x5      # NO stall, MEM/WB forward   -> x3 = 10
    lw   x0, 0(x0)       # load into x0 (discarded)
    add  x4, x0, x1      # NO stall (x0 never hazards) -> x4 = 9
    ebreak
