# ============================================================
# p2_exc_shadow.s - faulting instructions on the WRONG path
# (shadow of a taken branch / jump) must NEVER raise an exception.
# The handler ends in ebreak: if it ever runs, its x30 write shows
# up in the trace and the diff against the golden model fails.
# ============================================================
    j    main                 # 0x00
handler:                      # 0x04  <- TRAP_VECTOR
    addi x30, x30, 1
    ebreak
main:
    addi x1, x0, 1
    addi x2, x0, 1
    addi x3, x0, 1
    # ---- illegal instructions in the shadow of a taken branch ----
    beq  x1, x2, s1
    .word 0xffffffff
    .word 0x023100b3
s1:
    # ---- ECALL in the shadow of a taken branch ----
    beq  x1, x2, s2
    ecall
    addi x5, x0, 1
s2:
    # ---- misaligned load / store in the shadow of a taken branch ----
    beq  x1, x2, s3
    lw   x4, 0(x3)            # address 1: misaligned, but wrong path
    sw   x4, 2(x0)            # misaligned store, wrong path
s3:
    # ---- illegal / ECALL in the shadow of a JAL ----
    jal  x0, s4
    .word 0x00000000
    ecall
s4:
    # ---- illegal / ECALL in the shadow of a JALR ----
    addi x6, x0, 0
    auipc x7, 0
    addi x7, x7, 20           # x7 = address of s5 (auipc is at s5-20)
    jalr x0, 0(x7)
    ecall
    .word 0xffffffff
s5:
    sw   x30, 0(x0)           # trap counter must be 0
    ebreak
