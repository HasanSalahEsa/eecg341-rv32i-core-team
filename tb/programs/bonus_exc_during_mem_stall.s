# ============================================================
# bonus_exc_during_mem_stall.s - BONUS directed test.
# A faulting instruction sits in EX while the load/store directly
# ahead of it is still waiting in MEM (cache miss -> mem_stall).
# The pipeline is frozen, so the exception must be DEFERRED until
# the stall ends, then taken precisely: the older memory access
# completes, the faulting instruction and the "poison" behind it
# never retire. (Covers exc_deferred_by_mem_stall.)
# Trap vector = 0x4; handler counts traps in x30 and returns to x29.
# ============================================================
    j    main                 # 0x00
handler:                      # 0x04  <- TRAP_VECTOR
    addi x30, x30, 1
    jalr x0, 0(x29)           # return to resume address
main:
    li   x1, 0x400
    li   x2, 0x77
    li   x3, 0x500
    li   x4, 0x600

    # ---- 1: load MISS, ECALL right behind it ----
    auipc x29, 0
    addi  x29, x29, 20
    lw    x5, 0(x1)           # miss -> MEM stalls for the line fill
    ecall                     # in EX during the stall
    addi  x10, x0, 111        # poison: must NOT retire
    addi  x11, x0, 1          # resume

    # ---- 2: store (write-through, slow) then ILLEGAL right behind it ----
    auipc x29, 0
    addi  x29, x29, 20
    sw    x2, 0(x3)
    .word 0xffffffff          # illegal instruction in EX during the stall
    addi  x10, x0, 111        # poison
    addi  x12, x0, 2          # resume

    # ---- 3: load MISS, MISALIGNED store right behind it ----
    auipc x29, 0
    addi  x29, x29, 20
    lw    x6, 0(x4)
    sw    x2, 2(x0)           # misaligned store in EX during the stall
    addi  x10, x0, 111        # poison
    addi  x13, x0, 3          # resume

    # ---- 4: the older accesses really completed ----
    lw    x7, 0(x3)           # must read back 0x77 written by case 2
    ebreak
