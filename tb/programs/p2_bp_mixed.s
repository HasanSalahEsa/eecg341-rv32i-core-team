# ============================================================
# p2_bp_mixed.s - speculation corner cases inside a loop:
#   * load -> branch (load-use stall while a branch is predicted)
#   * stores in the loop (must never execute on a wrong path)
#   * an ECALL inside the loop body (trap while predictions are in flight)
#   * back-to-back branches
# Trap vector 0x4: handler counts traps in x30 and returns via x29.
# ============================================================
    j    main                 # 0x00
handler:                      # 0x04  <- TRAP_VECTOR
    addi x30, x30, 1
    jalr x0, 0(x29)
main:
    addi x1, x0, 0            # i
    addi x2, x0, 24           # limit
    addi x6, x0, 0            # accumulator
    addi x7, x0, 5
loop:
    sw   x1, 0(x0)            # mem[0] = i
    lw   x4, 0(x0)            # x4 = i
    beq  x4, x7, special      # load -> branch: taken only when i == 5
    add  x6, x6, x4
    bne  x4, x0, cont         # back-to-back branches: taken for i != 0
    addi x6, x6, 100
cont:
    andi x8, x1, 7
    bne  x8, x0, nocall       # every 8th iteration raises an ECALL
    auipc x29, 0
    addi x29, x29, 16
    ecall
    addi x6, x6, 1000         # poison: skipped by the handler return
nocall:
    addi x1, x1, 1
    bne  x1, x2, loop
    sw   x6, 4(x0)
    sw   x30, 8(x0)           # trap count = 3 (i = 0, 8, 16)
    ebreak
special:
    addi x6, x6, 7
    j    cont
