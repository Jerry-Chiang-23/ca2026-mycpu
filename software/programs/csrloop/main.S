// SPDX-License-Identifier: MIT
// T4 Q3: a loop that reads the counter mcycle (T4.Q3.COUNTER) with csrr in
// every iteration.
//   csrr a0, mcycle   serializes: it waits in ID for EX and MEM to empty
//   sub  a1, a0, a2   reads the result of csrr: the cycles since the last read
//   mv   a2, a0       keeps this read for the next iteration
// The counter is decremented first, so that the branch reads t0 four
// instructions after it is written. Only sub and mv read a value written
// close before them, the result of csrr, and they leave ID only after csrr
// has committed: the idle cycles of the loop are those of csrr and of the
// taken branch. Four nops come before and after the loop.
// main prints one line and returns 0.

    .text
    .globl main
    .type main, @function
main:
    addi    sp, sp, -16
    sw      ra, 12(sp)
    sw      s0, 8(sp)
    li      t0, 100
    li      a2, 0
    nop
    nop
    nop
    nop
loop:
    addi    t0, t0, -1
    .option push
    .option arch, +zicsr
    csrr    a0, mcycle
    .option pop
    sub     a1, a0, a2
    mv      a2, a0
    bnez    t0, loop
    nop
    nop
    nop
    nop
    la      a0, message
    call    puts
    li      a0, 0
    lw      s0, 8(sp)
    lw      ra, 12(sp)
    addi    sp, sp, 16
    ret
    .size main, . - main

    .section .rodata
message:
    .string "csrloop: 100 reads of mcycle"
