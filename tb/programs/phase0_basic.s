addi x1, x0, 12
addi x2, x0, 8
addi x3, x0, 5
nop
nop
nop
add x4, x1, x2
sub x5, x1, x3
and x6, x1, x2
or x7, x2, x3
nop
nop
nop
sw x4, 0(x0)
sw x5, 4(x0)
nop
nop
nop
lw x8, 0(x0)
lw x9, 4(x0)
nop
nop
nop

    lui x10, 0x12345
    ebreak
