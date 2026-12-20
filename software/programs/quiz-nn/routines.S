// SPDX-License-Identifier: MIT
// quiz-nn: write the routines of Problem E of the quiz here, in RV32I assembly.
// The contracts are in quiz-nn.h; the checks in main.c say what each routine
// must compute, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); a0 and a1 carry the arguments and the results; s0 to s11 and sp
// must come back as they were; a routine may call another one of this file.
// quiz_states (the array of states) is defined by main.c: use
// lui/addi with %hi(quiz_states) and %lo(quiz_states). The tables of the network
// come in through the pointer in a1 of quiz_net.

    .text

    .globl quiz_rank
    .type quiz_rank, @function
quiz_rank:                      # a0 = p * 1197 + o, p = a0, o = a1
    // 1197 = 9 * 133, 9 = 8 + 1 and 133 = 128 + 4 + 1.
    slli    t0, a0, 3
    add     t0, t0, a0          # t0 = 9p
    slli    t1, t0, 7           # t1 = 1152p
    slli    t2, t0, 2           # t2 = 36p
    add     a0, t1, t2
    add     a0, a0, t0          # a0 = 1197p
    add     a0, a0, a1
    ret
    .size quiz_rank, .-quiz_rank

    .globl quiz_slot
    .type quiz_slot, @function
quiz_slot:                      # a0 = quiz_states + 130 * i, i = a0
    // 130 = 128 + 2.
    slli    t0, a0, 7
    slli    a0, a0, 1
    add     a0, a0, t0          # a0 = 130i
    lui     t1, %hi(quiz_states)
    addi    t1, t1, %lo(quiz_states)
    add     a0, a0, t1
    ret
    .size quiz_slot, .-quiz_slot

    .globl quiz_state_copy
    .type quiz_state_copy, @function
quiz_state_copy:                # element dst = element src, dst = a0, src = a1 (even)
    // 130 bytes = 32 words and one halfword, all unrolled. dst and src are
    // even, so 130 * index is a multiple of 4 and the words are aligned. The
    // loads go eight at a time before their stores, so no store waits on the
    // load just before it. Only caller-saved registers are used.
    slli    t0, a0, 7
    slli    a0, a0, 1
    add     a0, a0, t0          # a0 = 130 * dst
    slli    t0, a1, 7
    slli    a1, a1, 1
    add     a1, a1, t0          # a1 = 130 * src
    lui     t0, %hi(quiz_states)
    addi    t0, t0, %lo(quiz_states)
    add     a0, a0, t0          # a0 = address of dst
    add     a1, a1, t0          # a1 = address of src
    lw      t0, 0(a1)
    lw      t1, 4(a1)
    lw      t2, 8(a1)
    lw      t3, 12(a1)
    lw      t4, 16(a1)
    lw      t5, 20(a1)
    lw      t6, 24(a1)
    lw      a2, 28(a1)
    sw      t0, 0(a0)
    sw      t1, 4(a0)
    sw      t2, 8(a0)
    sw      t3, 12(a0)
    sw      t4, 16(a0)
    sw      t5, 20(a0)
    sw      t6, 24(a0)
    sw      a2, 28(a0)
    lw      t0, 32(a1)
    lw      t1, 36(a1)
    lw      t2, 40(a1)
    lw      t3, 44(a1)
    lw      t4, 48(a1)
    lw      t5, 52(a1)
    lw      t6, 56(a1)
    lw      a2, 60(a1)
    sw      t0, 32(a0)
    sw      t1, 36(a0)
    sw      t2, 40(a0)
    sw      t3, 44(a0)
    sw      t4, 48(a0)
    sw      t5, 52(a0)
    sw      t6, 56(a0)
    sw      a2, 60(a0)
    lw      t0, 64(a1)
    lw      t1, 68(a1)
    lw      t2, 72(a1)
    lw      t3, 76(a1)
    lw      t4, 80(a1)
    lw      t5, 84(a1)
    lw      t6, 88(a1)
    lw      a2, 92(a1)
    sw      t0, 64(a0)
    sw      t1, 68(a0)
    sw      t2, 72(a0)
    sw      t3, 76(a0)
    sw      t4, 80(a0)
    sw      t5, 84(a0)
    sw      t6, 88(a0)
    sw      a2, 92(a0)
    lw      t0, 96(a1)
    lw      t1, 100(a1)
    lw      t2, 104(a1)
    lw      t3, 108(a1)
    lw      t4, 112(a1)
    lw      t5, 116(a1)
    lw      t6, 120(a1)
    lw      a2, 124(a1)
    sw      t0, 96(a0)
    sw      t1, 100(a0)
    sw      t2, 104(a0)
    sw      t3, 108(a0)
    sw      t4, 112(a0)
    sw      t5, 116(a0)
    sw      t6, 120(a0)
    sw      a2, 124(a0)
    lhu     t0, 128(a1)
    sh      t0, 128(a0)
    ret
    .size quiz_state_copy, .-quiz_state_copy

    .globl quiz_mul16
    .type quiz_mul16, @function
quiz_mul16:                     # a0 = a * b, a = a0, b = a1 from -4096 to 4096
    // a * b = (-a) * (-b), so a negative b is made positive first. Then
    // .Lumul multiplies by m = b >= 0.
    bgez    a1, .Lumul
    neg     a0, a0
    neg     a1, a1

    // .Lumul: a0 = c * m, c = a0 (any), m = a1 (0 <= m < 2^16). A leaf: it
    // uses a0, a1, t0-t4 and nothing else, so quiz_net calls it with jal.
    // Radix 4 from the top: for each pair of bits of m, from the highest,
    // p = 4p + digit * c, with 2c and 3c ready in t3 and t4. A binary search
    // on the bit length of m finds the number of steps k, shifts the top
    // digit of m to bits 31:30, and jumps into the eight steps unrolled, so
    // no step tests whether it is the last one. A step reads its digit with
    // two sign tests (bit 31, then bit 30 after a shift of one) and shifts m
    // left by 2. t0 = p, t1 = scratch.
.Lumul:
    slli    t3, a0, 1           # t3 = 2c
    add     t4, t3, a0          # t4 = 3c
    li      t0, 0
.Lmul_t:
    srli    t1, a1, 6
    bnez    t1, .Lmul_th            # m >= 4^3: 4 steps or more
.Lmul_tl:
    srli    t1, a1, 2
    bnez    t1, .Lmul_tlh            # m >= 4^1: 2 steps or more
.Lmul_tll:
    srli    t1, a1, 0
    bnez    t1, .Lmul_tllh            # m >= 4^0: 1 steps or more
.Lmul_tlll:
    j       .Lmul_done          # m == 0
.Lmul_tllh:
    slli    a1, a1, 30            # top digit of m to bits 31:30
    j       .Lmul_s7
.Lmul_tlh:
    srli    t1, a1, 4
    bnez    t1, .Lmul_tlhh            # m >= 4^2: 3 steps or more
.Lmul_tlhl:
    slli    a1, a1, 28            # top digit of m to bits 31:30
    j       .Lmul_s6
.Lmul_tlhh:
    slli    a1, a1, 26            # top digit of m to bits 31:30
    j       .Lmul_s5
.Lmul_th:
    srli    t1, a1, 10
    bnez    t1, .Lmul_thh            # m >= 4^5: 6 steps or more
.Lmul_thl:
    srli    t1, a1, 8
    bnez    t1, .Lmul_thlh            # m >= 4^4: 5 steps or more
.Lmul_thll:
    slli    a1, a1, 24            # top digit of m to bits 31:30
    j       .Lmul_s4
.Lmul_thlh:
    slli    a1, a1, 22            # top digit of m to bits 31:30
    j       .Lmul_s3
.Lmul_thh:
    srli    t1, a1, 12
    bnez    t1, .Lmul_thhh            # m >= 4^6: 7 steps or more
.Lmul_thhl:
    slli    a1, a1, 20            # top digit of m to bits 31:30
    j       .Lmul_s2
.Lmul_thhh:
    srli    t1, a1, 14
    bnez    t1, .Lmul_thhhh            # m >= 4^7: 8 steps or more
.Lmul_thhhl:
    slli    a1, a1, 18            # top digit of m to bits 31:30
    j       .Lmul_s1
.Lmul_thhhh:
    slli    a1, a1, 16            # top digit of m to bits 31:30
.Lmul_s0:
    slli    t0, t0, 2
    bltz    a1, .Lmul_h0
    slli    t1, a1, 1
    bgez    t1, .Lmul_n0            # digit 0
    add     t0, t0, a0          # digit 1
    j       .Lmul_n0
.Lmul_h0:
    slli    t1, a1, 1
    bltz    t1, .Lmul_d0
    add     t0, t0, t3          # digit 2
    j       .Lmul_n0
.Lmul_d0:
    add     t0, t0, t4          # digit 3
.Lmul_n0:
    slli    a1, a1, 2
.Lmul_s1:
    slli    t0, t0, 2
    bltz    a1, .Lmul_h1
    slli    t1, a1, 1
    bgez    t1, .Lmul_n1            # digit 0
    add     t0, t0, a0          # digit 1
    j       .Lmul_n1
.Lmul_h1:
    slli    t1, a1, 1
    bltz    t1, .Lmul_d1
    add     t0, t0, t3          # digit 2
    j       .Lmul_n1
.Lmul_d1:
    add     t0, t0, t4          # digit 3
.Lmul_n1:
    slli    a1, a1, 2
.Lmul_s2:
    slli    t0, t0, 2
    bltz    a1, .Lmul_h2
    slli    t1, a1, 1
    bgez    t1, .Lmul_n2            # digit 0
    add     t0, t0, a0          # digit 1
    j       .Lmul_n2
.Lmul_h2:
    slli    t1, a1, 1
    bltz    t1, .Lmul_d2
    add     t0, t0, t3          # digit 2
    j       .Lmul_n2
.Lmul_d2:
    add     t0, t0, t4          # digit 3
.Lmul_n2:
    slli    a1, a1, 2
.Lmul_s3:
    slli    t0, t0, 2
    bltz    a1, .Lmul_h3
    slli    t1, a1, 1
    bgez    t1, .Lmul_n3            # digit 0
    add     t0, t0, a0          # digit 1
    j       .Lmul_n3
.Lmul_h3:
    slli    t1, a1, 1
    bltz    t1, .Lmul_d3
    add     t0, t0, t3          # digit 2
    j       .Lmul_n3
.Lmul_d3:
    add     t0, t0, t4          # digit 3
.Lmul_n3:
    slli    a1, a1, 2
.Lmul_s4:
    slli    t0, t0, 2
    bltz    a1, .Lmul_h4
    slli    t1, a1, 1
    bgez    t1, .Lmul_n4            # digit 0
    add     t0, t0, a0          # digit 1
    j       .Lmul_n4
.Lmul_h4:
    slli    t1, a1, 1
    bltz    t1, .Lmul_d4
    add     t0, t0, t3          # digit 2
    j       .Lmul_n4
.Lmul_d4:
    add     t0, t0, t4          # digit 3
.Lmul_n4:
    slli    a1, a1, 2
.Lmul_s5:
    slli    t0, t0, 2
    bltz    a1, .Lmul_h5
    slli    t1, a1, 1
    bgez    t1, .Lmul_n5            # digit 0
    add     t0, t0, a0          # digit 1
    j       .Lmul_n5
.Lmul_h5:
    slli    t1, a1, 1
    bltz    t1, .Lmul_d5
    add     t0, t0, t3          # digit 2
    j       .Lmul_n5
.Lmul_d5:
    add     t0, t0, t4          # digit 3
.Lmul_n5:
    slli    a1, a1, 2
.Lmul_s6:
    slli    t0, t0, 2
    bltz    a1, .Lmul_h6
    slli    t1, a1, 1
    bgez    t1, .Lmul_n6            # digit 0
    add     t0, t0, a0          # digit 1
    j       .Lmul_n6
.Lmul_h6:
    slli    t1, a1, 1
    bltz    t1, .Lmul_d6
    add     t0, t0, t3          # digit 2
    j       .Lmul_n6
.Lmul_d6:
    add     t0, t0, t4          # digit 3
.Lmul_n6:
    slli    a1, a1, 2
.Lmul_s7:
    slli    t0, t0, 2
    bltz    a1, .Lmul_h7
    slli    t1, a1, 1
    bgez    t1, .Lmul_n7            # digit 0
    add     t0, t0, a0          # digit 1
    j       .Lmul_n7
.Lmul_h7:
    slli    t1, a1, 1
    bltz    t1, .Lmul_d7
    add     t0, t0, t3          # digit 2
    j       .Lmul_n7
.Lmul_d7:
    add     t0, t0, t4          # digit 3
.Lmul_n7:
.Lmul_done:
    mv      a0, t0
    ret
    .size quiz_mul16, .-quiz_mul16

    .globl quiz_net
    .type quiz_net, @function
quiz_net:                       # a0 = the sine of u in Q4.12, u = a0, tables at a1
    // net of the appendix, one unit per iteration. Per unit j:
    //   z = ((W[j] * u) >> 12) + B[j], t = z + 16384 clamped to 0..32767,
    //   act = TAB[i] + (((TAB[i+1] - TAB[i]) * f) >> 10), i = t >> 10,
    //   f = t & 1023, and acc += V[j] * act; the result is acc >> 12.
    // The three products use .Lumul, the multiply of quiz_mul16 after its
    // sign test: u and f are >= 0, and V[j] * act goes through quiz_mul16.
    // u is the multiplier of W[j] * u in every unit, so the search for its
    // number of steps runs once: s3 = u with its top digit at bits 31:30,
    // s4 = the address of the step to enter, and a unit only sets 2c, 3c
    // and p = 0 and calls that address.
    // s0 = &W[j] (B[j] and V[j] are 16 and 32 bytes further), s1 = acc,
    // s2 = TAB[i] across a call, s5 = &TAB[0], s6 = &W[8].
    addi    sp, sp, -32
    sw      ra, 28(sp)
    sw      s0, 24(sp)
    sw      s1, 20(sp)
    sw      s2, 16(sp)
    sw      s3, 12(sp)
    sw      s4, 8(sp)
    sw      s5, 4(sp)
    sw      s6, 0(sp)
    mv      s0, a1
    addi    s5, a1, 50          # s5 = &TAB[0]
    lh      s1, 48(a1)          # B2
    slli    s1, s1, 12          # acc = B2 * 4096
    mv      a1, a0              # the search reads m in a1
.Lnet_t:
    srli    t1, a1, 6
    bnez    t1, .Lnet_th            # m >= 4^3: 4 steps or more
.Lnet_tl:
    srli    t1, a1, 2
    bnez    t1, .Lnet_tlh            # m >= 4^1: 2 steps or more
.Lnet_tll:
    srli    t1, a1, 0
    bnez    t1, .Lnet_tllh            # m >= 4^0: 1 steps or more
.Lnet_tlll:
    li      s3, 0
    la      s4, .Lmul_done      # u == 0: the product is 0
    j       .Lnet_units
.Lnet_tllh:
    slli    s3, a1, 30            # top digit of u to bits 31:30
    la      s4, .Lmul_s7
    j       .Lnet_units
.Lnet_tlh:
    srli    t1, a1, 4
    bnez    t1, .Lnet_tlhh            # m >= 4^2: 3 steps or more
.Lnet_tlhl:
    slli    s3, a1, 28            # top digit of u to bits 31:30
    la      s4, .Lmul_s6
    j       .Lnet_units
.Lnet_tlhh:
    slli    s3, a1, 26            # top digit of u to bits 31:30
    la      s4, .Lmul_s5
    j       .Lnet_units
.Lnet_th:
    srli    t1, a1, 10
    bnez    t1, .Lnet_thh            # m >= 4^5: 6 steps or more
.Lnet_thl:
    srli    t1, a1, 8
    bnez    t1, .Lnet_thlh            # m >= 4^4: 5 steps or more
.Lnet_thll:
    slli    s3, a1, 24            # top digit of u to bits 31:30
    la      s4, .Lmul_s4
    j       .Lnet_units
.Lnet_thlh:
    slli    s3, a1, 22            # top digit of u to bits 31:30
    la      s4, .Lmul_s3
    j       .Lnet_units
.Lnet_thh:
    srli    t1, a1, 12
    bnez    t1, .Lnet_thhh            # m >= 4^6: 7 steps or more
.Lnet_thhl:
    slli    s3, a1, 20            # top digit of u to bits 31:30
    la      s4, .Lmul_s2
    j       .Lnet_units
.Lnet_thhh:
    slli    s3, a1, 18            # top digit of u to bits 31:30
    la      s4, .Lmul_s1
.Lnet_units:
    addi    s6, s0, 16          // s6 = &W[8], where the units end
.Lnet_unit:
    lh      a0, 0(s0)           // c = W[j]
    slli    t3, a0, 1
    add     t4, t3, a0
    li      t0, 0
    mv      a1, s3
    jalr    ra, 0(s4)           // a0 = W[j] * u
    srai    a0, a0, 12
    lh      t0, 16(s0)          // B[j]
    add     a0, a0, t0          // z
    lui     t0, 0x4
    add     a0, a0, t0          // t = z + 16384
    bltz    a0, .Lnet_lo
    srli    t1, a0, 15
    bnez    t1, .Lnet_hi
.Lnet_in:
    srli    t1, a0, 10          // i
    andi    a1, a0, 1023        // f
    slli    t1, t1, 1
    add     t1, t1, s5
    lh      s2, 0(t1)           // TAB[i]
    lh      a0, 2(t1)           // TAB[i+1]
    sub     a0, a0, s2
    jal     ra, .Lumul          // a0 = (TAB[i+1] - TAB[i]) * f
    srai    a0, a0, 10
    add     a1, a0, s2          // act
.Lnet_v:
    lh      a0, 32(s0)          // V[j]
    jal     ra, quiz_mul16      // a0 = V[j] * act
    add     s1, s1, a0
    addi    s0, s0, 2           // the next unit
    bne     s0, s6, .Lnet_unit
    srai    a0, s1, 12
    lw      ra, 28(sp)
    lw      s0, 24(sp)
    lw      s1, 20(sp)
    lw      s2, 16(sp)
    lw      s3, 12(sp)
    lw      s4, 8(sp)
    lw      s5, 4(sp)
    lw      s6, 0(sp)
    addi    sp, sp, 32
    ret
.Lnet_lo:                       // t < 0: t = 0, act = TAB[0]
    lh      a1, 0(s5)
    j       .Lnet_v
.Lnet_hi:                       // t > 32767: t = 32767
    lui     a0, 0x8
    addi    a0, a0, -1
    j       .Lnet_in
    .size quiz_net, .-quiz_net

    .globl quiz_dfs
    .type quiz_dfs, @function
quiz_dfs:                       # a0 = sum over m = n..0 of (x ^ m), n = a0, x = a1
    // One call per level, as dfs of Part 6. The sum is carried down in a2
    // instead of added on the way back, so a level keeps only ra across its
    // call: a frame of 16 bytes (the smallest the ABI allows), ra stored at
    // its lowest word. Level n adds x ^ n and calls level n - 1; level 0
    // returns the sum, and every level returns what the one below returned.
    li      a2, 0
.Ldfs:
    xor     t0, a1, a0
    add     a2, a2, t0          # sum += x ^ n
    beqz    a0, .Ldfs_leaf
    addi    sp, sp, -16
    sw      ra, 0(sp)
    addi    a0, a0, -1
    jal     ra, .Ldfs           # the level below
    lw      ra, 0(sp)
    addi    sp, sp, 16
    ret
.Ldfs_leaf:
    mv      a0, a2
    ret
    .size quiz_dfs, .-quiz_dfs
