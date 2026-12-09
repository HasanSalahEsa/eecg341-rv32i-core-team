# ============================================================
# p2_exc_all.s - every exception type, precise behaviour.
#
# Trap vector = 0x4. The handler counts traps in x30 and returns
# to the address held in x29 (software-managed return: the golden
# model has no CSRs / MRET). Before each faulting instruction:
#       auipc x29, 0 ; addi x29, x29, <N>   -> x29 = resume address
# The instruction right after the fault is a "poison" instruction:
# it is YOUNGER than the fault, so it must be flushed and the
# handler return skips it. If it retires, precision is broken.
# ============================================================
    j    main                 # 0x00
handler:                      # 0x04  <- TRAP_VECTOR
    addi x30, x30, 1          # trap counter
    jalr x0, 0(x29)           # return to resume address
main:
    addi x1, x0, 7
    addi x8, x0, 99
    sw   x8, 0(x0)            # mem[0] = 99
    sw   x8, 4(x0)            # mem[4] = 99

    # ---- 1: illegal R-type (MUL is not RV32I) ----
    auipc x29, 0
    addi  x29, x29, 16
    .word 0x023100b3          # mul x1,x2,x3 -> illegal
    addi  x10, x0, 111        # poison: must NOT retire
    addi  x11, x0, 1          # resume

    # ---- 2: illegal opcode ----
    auipc x29, 0
    addi  x29, x29, 16
    .word 0xffffffff
    addi  x10, x0, 111        # poison
    addi  x12, x0, 2          # resume

    # ---- 3: illegal SYSTEM (CSR instruction) ----
    auipc x29, 0
    addi  x29, x29, 16
    .word 0x30005073          # csrrw x0, mstatus, x0 -> illegal
    addi  x10, x0, 111        # poison
    addi  x13, x0, 3          # resume

    # ---- 4: illegal branch funct3 (010) ----
    auipc x29, 0
    addi  x29, x29, 16
    .word 0x00002063
    addi  x10, x0, 111        # poison
    addi  x14, x0, 4          # resume

    # ---- 5: ECALL ----
    auipc x29, 0
    addi  x29, x29, 16
    ecall
    addi  x10, x0, 111        # poison
    addi  x15, x0, 5          # resume

    # ---- 6: misaligned LW + load-use consumer right behind it ----
    addi  x5, x0, 1
    auipc x29, 0
    addi  x29, x29, 16
    lw    x6, 0(x5)           # address 1 -> misaligned load
    add   x7, x6, x6          # poison AND load-use consumer (stall vs trap)
    addi  x16, x0, 6          # resume

    # ---- 7: misaligned LH (odd address) ----
    auipc x29, 0
    addi  x29, x29, 16
    lh    x6, 1(x0)
    addi  x10, x0, 111        # poison
    addi  x17, x0, 7          # resume

    # ---- 8: misaligned LW at address 2 (half-aligned only) ----
    auipc x29, 0
    addi  x29, x29, 16
    lw    x6, 2(x0)
    addi  x10, x0, 111        # poison
    addi  x18, x0, 8          # resume

    # ---- 9: misaligned SW must NOT write memory; younger SW must NOT write ----
    auipc x29, 0
    addi  x29, x29, 16
    sw    x1, 2(x0)           # misaligned store (would corrupt mem[0..7])
    sw    x1, 8(x0)           # poison store: must NOT write
    addi  x19, x0, 9          # resume
    lw    x20, 0(x0)          # must still be 99
    lw    x21, 4(x0)          # must still be 99
    lw    x22, 8(x0)          # must still be 0

    # ---- 10: misaligned SH ----
    auipc x29, 0
    addi  x29, x29, 16
    sh    x1, 1(x0)
    sw    x1, 12(x0)          # poison store: must NOT write
    addi  x23, x0, 10         # resume
    lw    x24, 0(x0)          # still 99
    lw    x25, 12(x0)         # still 0

    # ---- 11: aligned/byte accesses must NOT trap ----
    lb    x26, 1(x0)
    lbu   x27, 3(x0)
    lhu   x28, 2(x0)
    sb    x1, 17(x0)
    sh    x1, 18(x0)

    # ---- 12: ECALL reached on the correct path after a TAKEN branch ----
    auipc x29, 0
    addi  x29, x29, 24
    beq   x0, x0, c12         # taken (mispredicted by static not-taken)
    addi  x10, x0, 111        # wrong path: must NOT retire
c12:
    ecall
    addi  x10, x0, 111        # poison
    addi  x9, x0, 12          # resume

    sw    x30, 32(x0)         # trap counter -> expect 11
    ebreak
