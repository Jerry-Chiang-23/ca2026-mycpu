// SPDX-License-Identifier: MIT
// quiz-arith: write the routines of Problem C of the quiz here, in RV32I
// assembly. The contracts are in quiz-arith.h; the checks in main.c say what each
// routine must compute, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); a0 and a1 carry the arguments and the results; s0 to s11 and sp
// must come back as they were; a routine may call another one of this file.
//
// The routines use only caller-saved registers (a0-a2, t0-t4). Only
// quiz_qmul15 calls another routine, so it alone saves ra on the stack.

    .text

    .globl quiz_mulu
    .type quiz_mulu, @function
quiz_mulu:                      # a0 = a * b modulo 2^32, a = a0, b = a1
    // Shift and add: for every set bit i of the multiplier, add the
    // multiplicand shifted left by i. The smaller operand is the multiplier,
    // so the loop ends sooner. Four bits per iteration: the loop test is paid
    // once per four bits.
    // a1 = multiplier, t0 = multiplicand, a0 = product, t1 = scratch.
    bltu    a1, a0, 1f          # a1 is already the smaller one
    mv      t0, a0              # swap a0 and a1
    mv      a0, a1
    mv      a1, t0
1:  mv      t0, a0
    li      a0, 0
    beqz    a1, 3f
2:  andi    t1, a1, 1
    beqz    t1, 4f
    add     a0, a0, t0
4:  slli    t0, t0, 1
    andi    t1, a1, 2
    beqz    t1, 5f
    add     a0, a0, t0
5:  slli    t0, t0, 1
    andi    t1, a1, 4
    beqz    t1, 6f
    add     a0, a0, t0
6:  slli    t0, t0, 1
    andi    t1, a1, 8
    beqz    t1, 7f
    add     a0, a0, t0
7:  slli    t0, t0, 1
    srli    a1, a1, 4
    bnez    a1, 2b              # stop when no set bit is left
3:  ret
    .size quiz_mulu, .-quiz_mulu

    .globl quiz_qmul15
    .type quiz_qmul15, @function
quiz_qmul15:                    # a0 = a * b in Q15, rounded, a tie away from zero
    // Work on magnitudes: |a| * |b| <= 2^30 fits in 32 bits, and rounding a
    // tie away from zero is the same as rounding the magnitude half up.
    // The product comes from quiz_mulu. The call writes ra, so ra is saved
    // on the stack and sp comes back as it was; the sign mask is kept in
    // a2, which quiz_mulu does not use.
    srai    t2, a0, 31          # t2 = sign mask of a (0 or -1)
    xor     a0, a0, t2
    sub     a0, a0, t2          # a0 = |a|
    srai    t3, a1, 31          # t3 = sign mask of b
    xor     a1, a1, t3
    sub     a1, a1, t3          # a1 = |b|
    xor     a2, t2, t3          # a2 = sign mask of the product
    addi    sp, sp, -16         # keep sp 16-byte aligned
    sw      ra, 12(sp)
    jal     ra, quiz_mulu       # a0 = |a| * |b|
    lw      ra, 12(sp)
    addi    sp, sp, 16
    lui     t1, 0x4             # t1 = 0x4000 = 2^14, one half in Q15
    add     a0, a0, t1
    srli    a0, a0, 15          # round the magnitude half up
    xor     a0, a0, a2
    sub     a0, a0, a2          # put the sign back
    ret
    .size quiz_qmul15, .-quiz_qmul15

    .globl quiz_udivmod
    .type quiz_udivmod, @function
quiz_udivmod:                   # a0 = n / d, a1 = n % d (unsigned, d != 0)
    // Shift and subtract on the quotient bits only. First the divisor is
    // aligned: D = d << k with the largest k such that D <= n, found by a
    // binary search on k (d << s <= n is the same as d <= n >> s, which
    // cannot overflow). Then k + 1 steps: q = 2q, and when the remainder is
    // >= D, subtract D and set the low bit of q; D = D / 2. The steps stop
    // when D falls below d. The loop does two steps per iteration; k is odd
    // exactly when the last alignment step (s = 1) is taken, which tells
    // whether the number of steps is even or odd, so where to enter the loop.
    // a0 = remainder, a1 = D, t0 = q, t2 = d, t1 = scratch.
    bltu    a0, a1, .Ldiv_small
    mv      t2, a1
    li      t0, 0
    srli    t1, a0, 16
    bltu    t1, a1, 1f
    slli    a1, a1, 16
1:  srli    t1, a0, 8
    bltu    t1, a1, 1f
    slli    a1, a1, 8
1:  srli    t1, a0, 4
    bltu    t1, a1, 1f
    slli    a1, a1, 4
1:  srli    t1, a0, 2
    bltu    t1, a1, 1f
    slli    a1, a1, 2
1:  srli    t1, a0, 1
    bltu    t1, a1, .Ldiv_odd   # k even: k + 1 steps, an odd number
    slli    a1, a1, 1           # k odd: an even number of steps
.Ldiv_loop:
    slli    t0, t0, 1
    bltu    a0, a1, 1f
    sub     a0, a0, a1
    ori     t0, t0, 1
1:  srli    a1, a1, 1
.Ldiv_odd:
    slli    t0, t0, 1
    bltu    a0, a1, 1f
    sub     a0, a0, a1
    ori     t0, t0, 1
1:  srli    a1, a1, 1
    bgeu    a1, t2, .Ldiv_loop
    mv      a1, a0
    mv      a0, t0
    ret
.Ldiv_small:                    // n < d: quotient 0, remainder n
    mv      a1, a0
    li      a0, 0
    ret
    .size quiz_udivmod, .-quiz_udivmod

    .globl quiz_isqrt
    .type quiz_isqrt, @function
quiz_isqrt:                     # a0 = floor(sqrt(x)), a1 = x - a0 * a0
    // Digit by digit square root, two bits of x per step. t0 = x as it is
    // reduced (it ends as the remainder), t1 = root so far, t2 = current bit.
    // The bit starts at 1 << 30, or at 1 << 14 when x < 2^16, which skips
    // eight steps of the search below for small x.
    mv      t0, a0
    li      t1, 0
    lui     t2, 0x40000         # t2 = 1 << 30, the highest even bit
    srli    t3, t0, 16
    bnez    t3, 1f
    lui     t2, 0x4             # t2 = 1 << 14
1:  bgeu    t0, t2, 2f          # lower the bit until it is <= x
    srli    t2, t2, 2
    bnez    t2, 1b
    j       4f                  # x == 0
2:  add     t3, t1, t2          # t3 = root + bit
    srli    t1, t1, 1
    bltu    t0, t3, 3f
    sub     t0, t0, t3          # x >= root + bit: take the bit
    add     t1, t1, t2
3:  srli    t2, t2, 2
    bnez    t2, 2b
4:  mv      a0, t1
    mv      a1, t0
    ret
    .size quiz_isqrt, .-quiz_isqrt

    .globl quiz_smin
    .type quiz_smin, @function
quiz_smin:                      # a0 = the smaller of a0 and a1 (signed)
    // Branchless select: mask = (a < b) - 1 is 0 when a < b and -1 otherwise,
    // and a ^ ((a ^ b) & mask) is a when the mask is 0 and b when it is -1.
    slt     t0, a0, a1
    addi    t0, t0, -1
    xor     t1, a0, a1
    and     t1, t1, t0
    xor     a0, a0, t1
    ret
    .size quiz_smin, .-quiz_smin

    .globl quiz_clz5
    .type quiz_clz5, @function
quiz_clz5:                      # a0 = the leading zeros of a0 (a0 != 0)
    // Binary search in five steps (16, 8, 4, 2, 1). In the first four, when
    // the top part of v is zero, add its width to the count and shift v left
    // by it; a branch skips that when the top part is not zero. The count
    // starts at 1 and the last step subtracts bit 31 of v, so it needs no
    // branch. t0 = count.
    li      t0, 1
    srli    t1, a0, 16
    bnez    t1, 1f
    slli    a0, a0, 16
    addi    t0, t0, 16
1:  srli    t1, a0, 24
    bnez    t1, 1f
    slli    a0, a0, 8
    addi    t0, t0, 8
1:  srli    t1, a0, 28
    bnez    t1, 1f
    slli    a0, a0, 4
    addi    t0, t0, 4
1:  srli    t1, a0, 30
    bnez    t1, 1f
    slli    a0, a0, 2
    addi    t0, t0, 2
1:  srli    t1, a0, 31          # 1 when bit 31 is set
    sub     a0, t0, t1
    ret
    .size quiz_clz5, .-quiz_clz5
