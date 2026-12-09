# Load-use stall with a store as the consumer.
# Expect 2 stalls.
    addi x1, x0, 16      # x1 = 16
    sw   x1, 0(x0)       # mem[0] = 16
    lw   x2, 0(x0)       # x2 = 16
    sw   x2, 4(x0)       # STALL, load result is the store DATA (rs2) -> mem[4] = 16
    addi x4, x0, 77      # x4 = 77
    lw   x3, 4(x0)       # x3 = 16
    sw   x4, 0(x3)       # STALL, load result is the store ADDRESS (rs1) -> mem[16] = 77
    lw   x5, 16(x0)      # x5 = 77
    ebreak
