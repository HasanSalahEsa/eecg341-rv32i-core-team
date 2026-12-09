# x0 must never be forwarded, even when an instruction "writes" x0.
    addi x0, x0, 5       # attempt to write x0 (must be discarded)
    addi x1, x0, 3       # x0 in EX/MEM must NOT forward -> x1 = 3 (not 8)
    addi x0, x1, 9       # attempt to write x0 = 12 (discarded)
    addi x2, x0, 1       # x0 in EX/MEM, must NOT forward -> x2 = 1 (not 13)
    add  x3, x0, x1      # x0 in MEM/WB, must NOT forward -> x3 = 3 (not 15)
    ebreak
