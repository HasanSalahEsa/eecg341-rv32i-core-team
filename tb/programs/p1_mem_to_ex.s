# MEM/WB -> EX forwarding (producer is exactly 2 instructions ahead)
    addi x1, x0, 4       # x1 = 4
    addi x5, x0, 1       # x5 = 1 (filler)
    add  x3, x1, x1      # fwd MEM/WB on A and B   -> x3 = 8
    addi x6, x0, 2       # x6 = 2
    sub  x4, x3, x6      # A: MEM/WB (x3), B: EX/MEM (x6) -> x4 = 6
    addi x8, x0, 3       # x8 = 3 (filler)
    add  x9, x5, x4      # B: MEM/WB (x4), A: regfile -> x9 = 7
    ebreak
