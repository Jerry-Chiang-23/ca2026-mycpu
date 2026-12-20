// SPDX-License-Identifier: MIT
// quiz-sine: write the routines of Problem D of the quiz here, in RV32I
// assembly. The contracts are in quiz-sine.h; the checks in main.c say what each
// routine must compute, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); a0 and a1 carry the arguments and the results; s0 to s11 and sp
// must come back as they were; a routine may call another one of this file.
// The harness gives no table: the coefficients A, B and C of quiz_sinq are yours
// to derive and to place (quiz-sine.h says how), and so is Q = 1024.
//
// No routine touches the stack: each uses only caller-saved registers, and
// the steps of the multiply return through a5, not ra, so ra, sp and s0-s11
// keep their values.
//
// The multiplies of quiz_mulq15 and quiz_sinq go two bits of the multiplier
// m at a time, from the top: p = 4p + digit * c, with 2c and 3c ready. m is
// first shifted so that its top digit sits at bits 31:30, and a binary search
// on the bit length finds how many steps that leaves, then jumps into the
// steps unrolled. A step reads its digit by comparing m (unsigned) with
// K1 = 0x40000000 and K3 = 0xC0000000, and the sign test: m < 0 means the
// digit is 2 or 3. The first step needs no add: its digit is not zero, so it
// sets p to c, 2c or 3c.

    .text

    .globl quiz_f32_to_bf16
    .type quiz_f32_to_bf16, @function
quiz_f32_to_bf16:               # a0 = the BF16 pattern of the binary32 pattern a0 (no NaN)
    // Round to nearest, a tie to even: add 0x7FFF plus bit 16 (the lowest
    // bit that is kept), then drop the low 16 bits. A pattern that is not a
    // NaN is at most 0xFF800000, so the sum does not overflow.
    srli    t0, a0, 16
    andi    t0, t0, 1           # t0 = the lowest kept bit
    add     a0, a0, t0
    lui     t1, 0x8
    addi    t1, t1, -1          # t1 = 0x7FFF
    add     a0, a0, t1
    srli    a0, a0, 16
    ret
    .size quiz_f32_to_bf16, .-quiz_f32_to_bf16

    .globl quiz_fold
    .type quiz_fold, @function
quiz_fold:                      # a0 = r (0 to Q), a1 = 1 when the sine of the angle a0 is negative
    // neg is bit 11 of the angle. p = angle & 0x7FF; when bit 10 is set
    // (p >= Q), r = 2Q - p = (p ^ 0x7FF) + 1, which is also right for p = Q.
    // s = 0 or -1 from bit 10, and r = ((angle ^ s) & 0x7FF) - s does both
    // cases without a branch.
    srli    a1, a0, 11
    andi    a1, a1, 1           # neg = bit 11
    slli    t0, a0, 21
    srai    t0, t0, 31          # s = -(bit 10)
    xor     a0, a0, t0
    andi    a0, a0, 0x7FF
    sub     a0, a0, t0          # r
    ret
    .size quiz_fold, .-quiz_fold

    .globl quiz_mulq15
    .type quiz_mulq15, @function
quiz_mulq15:                    # a0 = (a0 * a1) >> 15, unsigned, the product below 2^32
    // The smaller operand is the multiplier m (a1), so there are fewer
    // steps. The steps below (.Lmq_F and .Lmq_S) are shared with quiz_sinq:
    // they take c in a0, m in a1 with its top digit at bits 31:30, 2c in t3,
    // 3c in t4, K1 in t5, K3 in t6, leave p in t0 and return through a5, so
    // a caller links with jal a5 and keeps ra as it is.
    bgeu    a0, a1, 1f
    mv      t0, a0              // swap a0 and a1
    mv      a0, a1
    mv      a1, t0
1:  slli    t3, a0, 1
    add     t4, t3, a0
    lui     t5, 0x40000
    lui     t6, 0xC0000
.Lmq_t:
    srli    t1, a1, 6
    bnez    t1, .Lmq_th            # 4 steps or more
.Lmq_tl:
    srli    t1, a1, 2
    bnez    t1, .Lmq_tlh            # 2 steps or more
.Lmq_tll:
    srli    t1, a1, 0
    bnez    t1, .Lmq_tllh            # 1 steps or more
.Lmq_tlll:
    li      a0, 0               // m == 0
    ret
.Lmq_tllh:
    slli    a1, a1, 30            // top digit of m to bits 31:30
    jal     a5, .Lmq_F7
    srli    a0, t0, 15
    ret
.Lmq_tlh:
    srli    t1, a1, 4
    bnez    t1, .Lmq_tlhh            # 3 steps or more
.Lmq_tlhl:
    slli    a1, a1, 28            // top digit of m to bits 31:30
    jal     a5, .Lmq_F6
    srli    a0, t0, 15
    ret
.Lmq_tlhh:
    slli    a1, a1, 26            // top digit of m to bits 31:30
    jal     a5, .Lmq_F5
    srli    a0, t0, 15
    ret
.Lmq_th:
    srli    t1, a1, 10
    bnez    t1, .Lmq_thh            # 6 steps or more
.Lmq_thl:
    srli    t1, a1, 8
    bnez    t1, .Lmq_thlh            # 5 steps or more
.Lmq_thll:
    slli    a1, a1, 24            // top digit of m to bits 31:30
    jal     a5, .Lmq_F4
    srli    a0, t0, 15
    ret
.Lmq_thlh:
    slli    a1, a1, 22            // top digit of m to bits 31:30
    jal     a5, .Lmq_F3
    srli    a0, t0, 15
    ret
.Lmq_thh:
    srli    t1, a1, 12
    bnez    t1, .Lmq_thhh            # 7 steps or more
.Lmq_thhl:
    slli    a1, a1, 20            // top digit of m to bits 31:30
    jal     a5, .Lmq_F2
    srli    a0, t0, 15
    ret
.Lmq_thhh:
    srli    t1, a1, 14
    bnez    t1, .Lmq_thhhh            # 8 steps or more
.Lmq_thhhl:
    slli    a1, a1, 18            // top digit of m to bits 31:30
    jal     a5, .Lmq_F1
    srli    a0, t0, 15
    ret
.Lmq_thhhh:
    slli    a1, a1, 16            // top digit of m to bits 31:30
    jal     a5, .Lmq_F0
    srli    a0, t0, 15
    ret
.Lmq_F0:                     // first step, 8 steps in all
    bltz    a1, .Lmq_FH0
    mv      t0, a0            // digit 1
    slli    a1, a1, 2
    j       .Lmq_S1
.Lmq_FH0:
    bgeu    a1, t6, .Lmq_FD0
    mv      t0, t3             // digit 2
    slli    a1, a1, 2
    j       .Lmq_S1
.Lmq_FD0:
    mv      t0, t4             // digit 3
    slli    a1, a1, 2
    j       .Lmq_S1
.Lmq_F1:                     // first step, 7 steps in all
    bltz    a1, .Lmq_FH1
    mv      t0, a0            // digit 1
    slli    a1, a1, 2
    j       .Lmq_S2
.Lmq_FH1:
    bgeu    a1, t6, .Lmq_FD1
    mv      t0, t3             // digit 2
    slli    a1, a1, 2
    j       .Lmq_S2
.Lmq_FD1:
    mv      t0, t4             // digit 3
    slli    a1, a1, 2
    j       .Lmq_S2
.Lmq_F2:                     // first step, 6 steps in all
    bltz    a1, .Lmq_FH2
    mv      t0, a0            // digit 1
    slli    a1, a1, 2
    j       .Lmq_S3
.Lmq_FH2:
    bgeu    a1, t6, .Lmq_FD2
    mv      t0, t3             // digit 2
    slli    a1, a1, 2
    j       .Lmq_S3
.Lmq_FD2:
    mv      t0, t4             // digit 3
    slli    a1, a1, 2
    j       .Lmq_S3
.Lmq_F3:                     // first step, 5 steps in all
    bltz    a1, .Lmq_FH3
    mv      t0, a0            // digit 1
    slli    a1, a1, 2
    j       .Lmq_S4
.Lmq_FH3:
    bgeu    a1, t6, .Lmq_FD3
    mv      t0, t3             // digit 2
    slli    a1, a1, 2
    j       .Lmq_S4
.Lmq_FD3:
    mv      t0, t4             // digit 3
    slli    a1, a1, 2
    j       .Lmq_S4
.Lmq_F4:                     // first step, 4 steps in all
    bltz    a1, .Lmq_FH4
    mv      t0, a0            // digit 1
    slli    a1, a1, 2
    j       .Lmq_S5
.Lmq_FH4:
    bgeu    a1, t6, .Lmq_FD4
    mv      t0, t3             // digit 2
    slli    a1, a1, 2
    j       .Lmq_S5
.Lmq_FD4:
    mv      t0, t4             // digit 3
    slli    a1, a1, 2
    j       .Lmq_S5
.Lmq_F5:                     // first step, 3 steps in all
    bltz    a1, .Lmq_FH5
    mv      t0, a0            // digit 1
    slli    a1, a1, 2
    j       .Lmq_S6
.Lmq_FH5:
    bgeu    a1, t6, .Lmq_FD5
    mv      t0, t3             // digit 2
    slli    a1, a1, 2
    j       .Lmq_S6
.Lmq_FD5:
    mv      t0, t4             // digit 3
    slli    a1, a1, 2
    j       .Lmq_S6
.Lmq_F6:                     // first step, 2 steps in all
    bltz    a1, .Lmq_FH6
    mv      t0, a0            // digit 1
    slli    a1, a1, 2
    j       .Lmq_S7
.Lmq_FH6:
    bgeu    a1, t6, .Lmq_FD6
    mv      t0, t3             // digit 2
    slli    a1, a1, 2
    j       .Lmq_S7
.Lmq_FD6:
    mv      t0, t4             // digit 3
    slli    a1, a1, 2
    j       .Lmq_S7
.Lmq_F7:                     // first step, 1 steps in all
    bltz    a1, .Lmq_FH7
    mv      t0, a0            // digit 1
    j       .Lmq_done
.Lmq_FH7:
    bgeu    a1, t6, .Lmq_FD7
    mv      t0, t3             // digit 2
    j       .Lmq_done
.Lmq_FD7:
    mv      t0, t4             // digit 3
    j       .Lmq_done
.Lmq_S1:
    slli    t0, t0, 2
    bltz    a1, .Lmq_H1
    bltu    a1, t5, .Lmq_N1        // digit 0
    add     t0, t0, a0         // digit 1
    j       .Lmq_N1
.Lmq_H1:
    bgeu    a1, t6, .Lmq_D1
    add     t0, t0, t3         // digit 2
    j       .Lmq_N1
.Lmq_D1:
    add     t0, t0, t4         // digit 3
.Lmq_N1:
    slli    a1, a1, 2
.Lmq_S2:
    slli    t0, t0, 2
    bltz    a1, .Lmq_H2
    bltu    a1, t5, .Lmq_N2        // digit 0
    add     t0, t0, a0         // digit 1
    j       .Lmq_N2
.Lmq_H2:
    bgeu    a1, t6, .Lmq_D2
    add     t0, t0, t3         // digit 2
    j       .Lmq_N2
.Lmq_D2:
    add     t0, t0, t4         // digit 3
.Lmq_N2:
    slli    a1, a1, 2
.Lmq_S3:
    slli    t0, t0, 2
    bltz    a1, .Lmq_H3
    bltu    a1, t5, .Lmq_N3        // digit 0
    add     t0, t0, a0         // digit 1
    j       .Lmq_N3
.Lmq_H3:
    bgeu    a1, t6, .Lmq_D3
    add     t0, t0, t3         // digit 2
    j       .Lmq_N3
.Lmq_D3:
    add     t0, t0, t4         // digit 3
.Lmq_N3:
    slli    a1, a1, 2
.Lmq_S4:
    slli    t0, t0, 2
    bltz    a1, .Lmq_H4
    bltu    a1, t5, .Lmq_N4        // digit 0
    add     t0, t0, a0         // digit 1
    j       .Lmq_N4
.Lmq_H4:
    bgeu    a1, t6, .Lmq_D4
    add     t0, t0, t3         // digit 2
    j       .Lmq_N4
.Lmq_D4:
    add     t0, t0, t4         // digit 3
.Lmq_N4:
    slli    a1, a1, 2
.Lmq_S5:
    slli    t0, t0, 2
    bltz    a1, .Lmq_H5
    bltu    a1, t5, .Lmq_N5        // digit 0
    add     t0, t0, a0         // digit 1
    j       .Lmq_N5
.Lmq_H5:
    bgeu    a1, t6, .Lmq_D5
    add     t0, t0, t3         // digit 2
    j       .Lmq_N5
.Lmq_D5:
    add     t0, t0, t4         // digit 3
.Lmq_N5:
    slli    a1, a1, 2
.Lmq_S6:
    slli    t0, t0, 2
    bltz    a1, .Lmq_H6
    bltu    a1, t5, .Lmq_N6        // digit 0
    add     t0, t0, a0         // digit 1
    j       .Lmq_N6
.Lmq_H6:
    bgeu    a1, t6, .Lmq_D6
    add     t0, t0, t3         // digit 2
    j       .Lmq_N6
.Lmq_D6:
    add     t0, t0, t4         // digit 3
.Lmq_N6:
    slli    a1, a1, 2
.Lmq_S7:
    slli    t0, t0, 2
    bltz    a1, .Lmq_H7
    bltu    a1, t5, .Lmq_N7        // digit 0
    add     t0, t0, a0         // digit 1
    j       .Lmq_N7
.Lmq_H7:
    bgeu    a1, t6, .Lmq_D7
    add     t0, t0, t3         // digit 2
    j       .Lmq_N7
.Lmq_D7:
    add     t0, t0, t4         // digit 3
.Lmq_N7:
.Lmq_done:
    jr      a5
    .size quiz_mulq15, .-quiz_mulq15

    .globl quiz_sinq
    .type quiz_sinq, @function
quiz_sinq:                      # a0 = P(x / Q) in Q15, x = a0 from 0 to Q
    // A = 51421, and A - B + C = 2^15, A - 3B + 5C = 0 give B = 2A - 81920
    // = 20922 and C = A - 49152 = 2269.
    // u = 32x, so u2 = (u * u) >> 15 = (x * x) >> 5 and p = (u * t) >> 15
    // = (x * t) >> 10, exactly: the products are the same numbers.
    //   u2 = (x * x) >> 5                     multiply 1, m = x
    //   t  = B - ((C * u2) >> 15)             C = 2269 = 9 * 252 + 1
    //   t  = A - ((u2 * t) >> 15)             multiply 2, m = t
    //   p  = (x * t) >> 10                    multiply 3, m = x
    // The three multiplies run the steps of quiz_mulq15, linked through a5.
    // x <= 1024 has at most six digits: the search for their number runs
    // once, and its leaf keeps x shifted to its top digit (a6) and the step
    // to enter (a7) for both multiplies by x. t is from 18653 to 20922
    // (bit 14 set, bit 15 clear), so multiply 2 always has eight digits,
    // the top one 1 once t is shifted left by 16: it needs no search.
    // a2 = u2, a3 = t.
    lui     t5, 0x40000         // K1
    lui     t6, 0xC0000         // K3
.Ls_t:
    srli    t1, a0, 4
    bnez    t1, .Ls_th            # 3 steps or more
.Ls_tl:
    srli    t1, a0, 0
    bnez    t1, .Ls_tlh            # 1 steps or more
.Ls_tll:
    ret                         // x == 0: the sine is 0
.Ls_tlh:
    srli    t1, a0, 2
    bnez    t1, .Ls_tlhh            # 2 steps or more
.Ls_tlhl:
    slli    a6, a0, 30            // x with its top digit at bits 31:30
    la      a7, .Lmq_F7         // where the multiplies by x enter
    j       .Ls_go
.Ls_tlhh:
    slli    a6, a0, 28            // x with its top digit at bits 31:30
    la      a7, .Lmq_F6         // where the multiplies by x enter
    j       .Ls_go
.Ls_th:
    srli    t1, a0, 8
    bnez    t1, .Ls_thh            # 5 steps or more
.Ls_thl:
    srli    t1, a0, 6
    bnez    t1, .Ls_thlh            # 4 steps or more
.Ls_thll:
    slli    a6, a0, 26            // x with its top digit at bits 31:30
    la      a7, .Lmq_F5         // where the multiplies by x enter
    j       .Ls_go
.Ls_thlh:
    slli    a6, a0, 24            // x with its top digit at bits 31:30
    la      a7, .Lmq_F4         // where the multiplies by x enter
    j       .Ls_go
.Ls_thh:
    srli    t1, a0, 10
    bnez    t1, .Ls_thhh            # 6 steps or more
.Ls_thhl:
    slli    a6, a0, 22            // x with its top digit at bits 31:30
    la      a7, .Lmq_F3         // where the multiplies by x enter
    j       .Ls_go
.Ls_thhh:
    slli    a6, a0, 20            // x with its top digit at bits 31:30
    la      a7, .Lmq_F2         // where the multiplies by x enter
.Ls_go:
    slli    t3, a0, 1           // multiply 1: c = x, m = x
    add     t4, t3, a0
    mv      a1, a6
    jalr    a5, 0(a7)
    srli    a2, t0, 5           // u2
    slli    t1, a2, 3
    add     t1, t1, a2          // 9 * u2
    slli    t2, t1, 8
    slli    t1, t1, 2
    sub     t2, t2, t1          // 9 * 252 * u2
    add     t2, t2, a2          // C * u2 = 2269 * u2
    srli    t2, t2, 15
    lui     a3, 0x5
    addi    a3, a3, 442         // B = 20922 = 0x51BA
    sub     a3, a3, t2          // t
    mv      a0, a2              // multiply 2: c = u2, m = t
    slli    t3, a2, 1
    add     t4, t3, a2
    slli    a1, a3, 16          // top digit of t at bits 31:30
    jal     a5, .Lmq_F0
    srli    t0, t0, 15
    lui     a3, 0xd
    addi    a3, a3, -1827       // A = 51421 = 0xC8DD
    sub     a0, a3, t0          // multiply 3: c = t, m = x
    slli    t3, a0, 1
    add     t4, t3, a0
    mv      a1, a6
    jalr    a5, 0(a7)
    srli    a0, t0, 10
    ret
    .size quiz_sinq, .-quiz_sinq
