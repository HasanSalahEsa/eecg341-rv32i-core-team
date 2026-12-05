# EX/MEM -> EX forwarding (producer is exactly 1 instruction ahead)
    addi x1, x0, 7       # x1 = 7
    addi x2, x1, 3       # fwd EX/MEM on A         -> x2 = 10
    add  x3, x2, x2      # fwd EX/MEM on A and B   -> x3 = 20
    add  x4, x3, x3      # fwd EX/MEM on A and B   -> x4 = 40
    addi x5, x0, 5       # x5 = 5
    sub  x6, x0, x5      # fwd EX/MEM on B only    -> x6 = -5 (0xfffffffb)
    ebreak
