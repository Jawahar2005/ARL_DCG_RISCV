
.section .text
.global _start

.option norvc
.option norelax

_start:

    addi x31, x0, 0

    # ==================================
    # TEST 1: R-TYPE INSTRUCTIONS
    # ==================================

    addi x1, x0, 10
    addi x2, x0, 3

    # ADD
    add x3, x1, x2
    addi x4, x0, 13
    bne x3, x4, fail

    # SUB
    sub x3, x1, x2
    addi x4, x0, 7
    bne x3, x4, fail

    # SLL
    sll x3, x1, x2
    addi x4, x0, 80
    bne x3, x4, fail

    # SLT
    addi x5, x0, -8
    slt x3, x5, x1
    addi x4, x0, 1
    bne x3, x4, fail

    # SLTU
    sltu x3, x5, x1
    bne x3, x0, fail

    # XOR
    xor x3, x1, x2
    addi x4, x0, 9
    bne x3, x4, fail

    # SRL
    srl x3, x1, x2
    addi x4, x0, 1
    bne x3, x4, fail

    # SRA
    sra x3, x5, x2
    addi x4, x0, -1
    bne x3, x4, fail

    # OR
    or x3, x1, x2
    addi x4, x0, 11
    bne x3, x4, fail

    # AND
    and x3, x1, x2
    addi x4, x0, 2
    bne x3, x4, fail

    # ==================================
    # TEST 2: I-TYPE INSTRUCTIONS
    # ==================================

    # ADDI
    addi x3, x1, -5
    addi x4, x0, 5
    bne x3, x4, fail

    # SLTI
    slti x3, x5, 0
    addi x4, x0, 1
    bne x3, x4, fail

    # SLTIU
    sltiu x3, x5, 1
    bne x3, x0, fail

    # XORI
    xori x3, x1, 3
    addi x4, x0, 9
    bne x3, x4, fail

    # ORI
    ori x3, x1, 3
    addi x4, x0, 11
    bne x3, x4, fail

    # ANDI
    andi x3, x1, 3
    addi x4, x0, 2
    bne x3, x4, fail

    # SLLI
    slli x3, x1, 3
    addi x4, x0, 80
    bne x3, x4, fail

    # SRLI
    srli x3, x1, 1
    addi x4, x0, 5
    bne x3, x4, fail

    # SRAI
    srai x3, x5, 1
    addi x4, x0, -4
    bne x3, x4, fail

    # ==================================
    # TEST 3: LOAD AND STORE
    # ==================================

    addi x10, x0, 256

    # SW and LW
    lui x11, 0x12345
    addi x11, x11, 0x678

    sw x11, 0(x10)
    lw x12, 0(x10)
    bne x11, x12, fail

    # SB and LB: signed byte
    addi x11, x0, -128
    sb x11, 4(x10)

    lb x12, 4(x10)
    bne x11, x12, fail

    # LBU: unsigned byte
    lbu x12, 4(x10)
    addi x13, x0, 128
    bne x12, x13, fail

    # SH and LH: signed halfword
    lui x11, 0xffff8
    sh x11, 6(x10)

    lh x12, 6(x10)
    bne x11, x12, fail

    # LHU: unsigned halfword
    lhu x12, 6(x10)
    lui x13, 0x8
    bne x12, x13, fail

    # Byte-lane verification
    addi x11, x0, 85
    sb x11, 1(x10)

    lbu x12, 1(x10)
    bne x11, x12, fail

    lbu x12, 0(x10)
    addi x13, x0, 0x78
    bne x12, x13, fail

    # ==================================
    # TEST 4: BRANCH INSTRUCTIONS
    # ==================================

    addi x1, x0, 5
    addi x2, x0, 5
    addi x3, x0, 10
    addi x4, x0, -1

    # BEQ taken
    beq x1, x2, beq_pass
    jal x0, fail

beq_pass:
    # BEQ not taken
    beq x1, x3, fail

    # BNE taken
    bne x1, x3, bne_pass
    jal x0, fail

bne_pass:
    bne x1, x2, fail

    # BLT taken
    blt x4, x1, blt_pass
    jal x0, fail

blt_pass:
    blt x3, x1, fail

    # BGE taken
    bge x3, x1, bge_pass
    jal x0, fail

bge_pass:
    bge x4, x1, fail

    # BLTU taken
    bltu x1, x4, bltu_pass
    jal x0, fail

bltu_pass:
    bltu x4, x1, fail

    # BGEU taken
    bgeu x4, x1, bgeu_pass
    jal x0, fail

bgeu_pass:
    bgeu x1, x4, fail

    # ==================================
    # TEST 5: UPPER IMMEDIATE
    # ==================================

    # LUI
    lui x3, 0x12345
    srli x4, x3, 12

    lui x5, 0x12
    addi x5, x5, 0x345
    bne x4, x5, fail

    # AUIPC
auipc_test:
    auipc x3, 0
    auipc x4, 0
    sub x5, x4, x3

    addi x6, x0, 4
    bne x5, x6, fail

    # ==================================
    # TEST 6: JAL AND JALR
    # ==================================

    jal x20, subroutine

return_point:
    addi x21, x0, 77
    bne x22, x21, fail
    jal x0, jump_done

subroutine:
    addi x22, x0, 77
    jalr x0, 0(x20)

jump_done:

    # ==================================
    # TEST 7: EDGE CASES
    # ==================================

    # Signed overflow wraps around
    lui x1, 0x80000
    addi x1, x1, -1

    addi x2, x1, 1
    lui x3, 0x80000
    bne x2, x3, fail

    # Shift by 31
    addi x1, x0, 1
    slli x2, x1, 31
    bne x2, x3, fail

    srli x2, x2, 31
    bne x2, x1, fail

    # Arithmetic right shift by 31
    srai x2, x3, 31
    addi x4, x0, -1
    bne x2, x4, fail

    # ==================================
    # TEST 8: x0 AND NOP
    # ==================================

    addi x0, x0, 100
    add x0, x1, x2
    lw x0, 0(x10)

    bne x0, x0, fail

    addi x15, x0, 55

    # Canonical NOP instructions
    addi x0, x0, 0
    addi x0, x0, 0
    addi x0, x0, 0

    addi x16, x0, 55
    bne x15, x16, fail

    # ==================================
    # TEST 9: REPEATED PAYLOAD
    # ==================================

    addi x17, x0, 25
    addi x17, x0, 25
    addi x17, x0, 25
    addi x17, x0, 25

    addi x18, x0, 25
    bne x17, x18, fail

    # ==================================
    # TEST 10: FORWARDING
    # ==================================

    addi x1, x0, 10
    addi x2, x1, 20
    add x3, x2, x1
    add x4, x3, x2

    addi x5, x0, 70
    bne x4, x5, fail

    # Store-to-load dependency
    sw x4, 16(x10)
    lw x6, 16(x10)
    addi x7, x6, 1

    addi x8, x0, 71
    bne x7, x8, fail

    # ==================================
    # TEST 11: WRONG-PATH STORE
    # ==================================

    sw x0, 20(x10)

    beq x0, x0, flush_pass
    sw x4, 20(x10)

flush_pass:
    lw x6, 20(x10)
    bne x6, x0, fail

    # ==================================
    # SUCCESS
    # ==================================

pass:
    addi x31, x0, 1

pass_loop:
    jal x0, pass_loop

    # ==================================
    # FAILURE
    # ==================================

fail:
    addi x31, x0, -1

fail_loop:
    jal x0, fail_loop

