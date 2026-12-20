.section .text.init
.globl _start

_start:
    la sp, _stack_top

    la a0, __bss_start
    la a1, __bss_end
1:
    bgeu a0, a1, 2f
    sw zero, 0(a0)
    addi a0, a0, 4
    j 1b
2:
    call main
    mv a1, a0
    ecall

.section .text
.globl _exit
_exit:
    mv a1, a0       
    ecall
3:  j 3b