# Load-use stall: loaded value consumed by the very next ALU instruction.
# Expect 3 stalls (one per load-use pair).
    addi x1, x0, 21      # x1 = 21
    sw   x1, 0(x0)       # mem[0] = 21
    lw   x3, 0(x0)       # x3 = 21
    add  x4, x3, x1      # STALL, A = load result      -> x4 = 42
    lw   x5, 0(x0)       # x5 = 21
    add  x6, x1, x5      # STALL, B = load result      -> x6 = 42
    lw   x7, 0(x0)       # x7 = 21
    add  x8, x7, x7      # STALL, A and B = load result -> x8 = 42
    ebreak
