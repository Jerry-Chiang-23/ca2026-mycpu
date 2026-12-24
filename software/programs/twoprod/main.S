// SPDX-License-Identifier: MIT
// T4 Q2: the sequence "two producers" (T4.Q2.SEQUENCE) in a loop.
//   add a1, t1, t1    first producer
//   add a2, t1, t1    second producer
//   add s0, a1, a2    consumer: a2 at distance 1, a1 at distance 2
// The loop counter is decremented first, so that the branch at the end reads
// t0 four instructions after it is written and adds no stall of its own: the
// idle cycles of the loop are the stall of the consumer and the flush of the
// taken branch. Four nops come before and after the loop.
// main prints one line and returns 0 when s0 = 28 (7 + 7 + 7 + 7).

    .text
    .globl main
    .type main, @function
main:
    addi    sp, sp, -16
    sw      ra, 12(sp)
    sw      s0, 8(sp)
    li      t1, 7
    li      t0, 100
    nop
    nop
    nop
    nop
loop:
    addi    t0, t0, -1
    add     a1, t1, t1
    add     a2, t1, t1
    add     s0, a1, a2
    bnez    t0, loop
    nop
    nop
    nop
    nop
    li      t2, 28
    bne     s0, t2, fail
    la      a0, message
    call    puts
    li      a0, 0
    j       done
fail:
    la      a0, failed
    call    puts
    li      a0, 1
done:
    lw      s0, 8(sp)
    lw      ra, 12(sp)
    addi    sp, sp, 16
    ret
    .size main, . - main

    .section .rodata
message:
    .string "twoprod: 100 loops of two producers, s0 = 28"
failed:
    .string "twoprod: wrong s0"
