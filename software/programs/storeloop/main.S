// SPDX-License-Identifier: MIT
// T5 Q3: stores to a device register (T5.Q3.DEVICE: a VGA palette entry)
// against stores to the RAM. Each loop runs 100 iterations of eight sw in a
// row, to eight words of the RAM in the first loop and to the eight palette
// entries 0 to 7 of the VGA in the second; the loop counter is decremented
// first, so that the branch reads it nine instructions later. The retire log
// shows the cycles of each store as the idle cycles before its record.
// main reads back one word of each target and returns 0 if both hold what
// was stored.

#define VGA_PALETTE 0x20000040

    .text
    .globl main
    .type main, @function
main:
    li      t1, 0x123456
    la      a0, buffer
    li      t0, 100
    nop
    nop
    nop
    nop
ram_loop:
    addi    t0, t0, -1
    sw      t1, 0(a0)
    sw      t1, 4(a0)
    sw      t1, 8(a0)
    sw      t1, 12(a0)
    sw      t1, 16(a0)
    sw      t1, 20(a0)
    sw      t1, 24(a0)
    sw      t1, 28(a0)
    bnez    t0, ram_loop
    nop
    nop
    nop
    nop
    li      a1, VGA_PALETTE
    li      t0, 100
    nop
    nop
    nop
    nop
vga_loop:
    addi    t0, t0, -1
    sw      t1, 0(a1)
    sw      t1, 4(a1)
    sw      t1, 8(a1)
    sw      t1, 12(a1)
    sw      t1, 16(a1)
    sw      t1, 20(a1)
    sw      t1, 24(a1)
    sw      t1, 28(a1)
    bnez    t0, vga_loop
    nop
    nop
    nop
    nop
    lw      a2, 28(a0)
    lw      a3, 28(a1)
    bne     a2, t1, fail
    bne     a3, t1, fail
    addi    sp, sp, -16
    sw      ra, 12(sp)
    la      a0, message
    call    puts
    lw      ra, 12(sp)
    addi    sp, sp, 16
    li      a0, 0
    ret
fail:
    li      a0, 1
    ret
    .size main, . - main

    .section .rodata
message:
    .string "storeloop: 800 stores to the RAM and 800 to the VGA palette"

    .bss
    .balign 4
buffer:
    .space 32
