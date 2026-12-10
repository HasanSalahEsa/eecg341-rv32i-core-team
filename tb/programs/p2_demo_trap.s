# ============================================================
# p2_demo_trap.s - SHORT program for the demo video (waveform):
# an ECALL and a misaligned store, each followed by a "poison"
# instruction that must be flushed. Handler @0x4 returns via x29.
# ============================================================
    j    main                 # 0x00
handler:                      # 0x04  <- TRAP_VECTOR
    addi x30, x30, 1          # 0x04  trap counter
    jalr x0, 0(x29)           # 0x08  return
main:
    addi x1, x0, 7            # 0x0c
    auipc x29, 0              # 0x10
    addi x29, x29, 16         # 0x14  resume address
    ecall                     # 0x18  EXCEPTION (cause 11)
    addi x10, x0, 111         # 0x1c  poison: must NOT retire
    addi x11, x0, 1           # 0x20  resume point
    auipc x29, 0              # 0x24
    addi x29, x29, 16         # 0x28
    sw   x1, 2(x0)            # 0x2c  EXCEPTION: misaligned store (cause 6)
    sw   x1, 8(x0)            # 0x30  poison store: must NOT write memory
    addi x12, x0, 2           # 0x34  resume point
    ebreak                    # 0x38
