# Load-use stall with JALR as the consumer (stand-in for load->branch until Phase 2).
# Loaded value is the jump target; JALR must stall 1 cycle, get the value
# via MEM/WB forwarding, then redirect. The 2 wrong-path instructions
# (x9 writes) must be flushed and never retire.
    addi x1, x0, 24      # 0x00: x1 = 0x18 (jump target)
    sw   x1, 0(x0)       # 0x04: mem[0] = 24
    lw   x2, 0(x0)       # 0x08: x2 = 24
    jalr x0, 0(x2)       # 0x0c: STALL, rs1 = load result -> jump to 0x18
    addi x9, x0, 111     # 0x10: wrong path, must NOT retire
    addi x9, x0, 222     # 0x14: wrong path, must NOT retire
    addi x5, x0, 5       # 0x18: jump target -> x5 = 5
    ebreak               # 0x1c
