// SPDX-License-Identifier: MIT
// quiz-enc: write the instruction builders of Problem A of the quiz here, in RV32I
// assembly. The contracts are in quiz-enc.h; the checks in main.c say what each
// routine must return, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); the arguments are in a0, a1, ... and the word comes back in a0; s0 to
// s11 and sp must come back as they were; a routine may call another one of this file.
//
// Method: shift every field to its place and OR the fields together.
//   * A field that ends at w[31] needs no mask: slli pushes the sign extension of
//     a negative immediate out of the word.
//   * A field placed lower in the word is masked first (andi, the mask must fit
//     in 12 signed bits, so 0x7FF at most), then shifted.
//   * A single bit: srli to bit 0, andi 1, slli to its place.
//   * Masks of B and J leave out bit 0, since off[0] is not stored.
// Only a0-a7 and t0 are used, so no register has to be saved.

    .text

    .globl quiz_mk_i
    .type quiz_mk_i, @function
quiz_mk_i:                      # a0 = opcode, a1 = funct3, a2 = rd, a3 = rs1, a4 = imm (12 bits)
    slli    a2, a2, 7           # rd        -> w[11:7]
    slli    a1, a1, 12          # funct3    -> w[14:12]
    slli    a3, a3, 15          # rs1       -> w[19:15]
    slli    a4, a4, 20          # imm[11:0] -> w[31:20], higher bits shifted out
    or      a0, a0, a2
    or      a0, a0, a1
    or      a0, a0, a3
    or      a0, a0, a4
    ret
    .size quiz_mk_i, .-quiz_mk_i

    .globl quiz_mk_s
    .type quiz_mk_s, @function
quiz_mk_s:                      # a0 = funct3, a1 = rs1, a2 = rs2, a3 = imm (-2048 to 2047)
    slli    a0, a0, 12          # funct3    -> w[14:12]
    slli    a1, a1, 15          # rs1       -> w[19:15]
    slli    a2, a2, 20          # rs2       -> w[24:20]
    srli    t0, a3, 5           # drop imm[4:0]
    slli    t0, t0, 25          # imm[11:5] -> w[31:25], higher bits shifted out
    andi    a3, a3, 0x1F        # keep imm[4:0] only
    slli    a3, a3, 7           # imm[4:0]  -> w[11:7]
    or      a0, a0, a1
    or      a0, a0, a2
    or      a0, a0, t0
    or      a0, a0, a3
    ori     a0, a0, 0x23        # opcode: store
    ret
    .size quiz_mk_s, .-quiz_mk_s

    .globl quiz_mk_b
    .type quiz_mk_b, @function
quiz_mk_b:                      # a0 = funct3, a1 = rs1, a2 = rs2, a3 = off (even, -4096 to 4094)
    slli    a0, a0, 12          # funct3    -> w[14:12]
    slli    a1, a1, 15          # rs1       -> w[19:15]
    slli    a2, a2, 20          # rs2       -> w[24:20]
    or      a0, a0, a1
    or      a0, a0, a2
    ori     a0, a0, 0x63        # opcode: branch
    srli    t0, a3, 12          # off[12] to bit 0
    slli    t0, t0, 31          # off[12]   -> w[31]
    or      a0, a0, t0
    andi    t0, a3, 0x7E0       # keep off[10:5]
    slli    t0, t0, 20          # off[10:5] -> w[30:25]
    or      a0, a0, t0
    andi    t0, a3, 0x1E        # keep off[4:1]
    slli    t0, t0, 7           # off[4:1]  -> w[11:8]
    or      a0, a0, t0
    srli    t0, a3, 11
    andi    t0, t0, 1           # off[11] at bit 0
    slli    t0, t0, 7           # off[11]   -> w[7]
    or      a0, a0, t0
    ret
    .size quiz_mk_b, .-quiz_mk_b

    .globl quiz_mk_j
    .type quiz_mk_j, @function
quiz_mk_j:                      # a0 = rd, a1 = off (even, -1048576 to 1048574)
    // In range, off[20] is the sign bit, so off[20] and off[19:12] are
    // already where the word wants them (w[31] and w[19:12]): one mask keeps
    // both. off << 20 puts off[10:1] at w[30:21], but also off[11] at w[31]:
    // that bit moves down to w[20], and w[31] of the shifted copy is cleared.
    slli    a0, a0, 7           # rd -> w[11:7]
    ori     a0, a0, 0x6F        # opcode: jal
    lui     t0, 0x800FF         # t0 = 0x800FF000
    and     t0, a1, t0          # off[20] -> w[31], off[19:12] -> w[19:12]
    slli    t1, a1, 20          # off[10:1] -> w[30:21], off[11] at bit 31
    srli    t2, t1, 31
    slli    t2, t2, 20          # off[11] -> w[20]
    slli    t1, t1, 1
    srli    t1, t1, 1           # clear bit 31 of the shifted copy
    or      a0, a0, t0
    or      a0, a0, t1
    or      a0, a0, t2
    ret
    .size quiz_mk_j, .-quiz_mk_j

    .globl quiz_mk_u
    .type quiz_mk_u, @function
quiz_mk_u:                      # a0 = opcode (lui 0x37, auipc 0x17), a1 = rd, a2 = imm20
    slli    a1, a1, 7           # rd        -> w[11:7]
    slli    a2, a2, 12          # imm20     -> w[31:12]
    or      a0, a0, a1
    or      a0, a0, a2
    ret
    .size quiz_mk_u, .-quiz_mk_u
