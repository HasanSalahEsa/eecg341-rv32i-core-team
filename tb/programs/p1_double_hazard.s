# Double data hazard: same rd written by two older instructions.
# EX/MEM (newest) MUST win over MEM/WB (older).
    addi x1, x0, 1       # x1 = 1
    addi x1, x1, 2       # x1 = 3
    addi x1, x1, 4       # x1 = 7
    add  x2, x1, x1      # EX/MEM holds 7, MEM/WB holds 3 -> x2 = 14 (wrong priority gives 6)
    addi x4, x0, 100     # x4 = 100
    addi x4, x4, 1       # x4 = 101
    addi x4, x4, 1       # x4 = 102
    add  x5, x0, x4      # double hazard on B only -> x5 = 102
    ebreak
