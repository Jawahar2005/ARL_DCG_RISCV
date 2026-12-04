
package rv32i_encoder_pkg;

    typedef logic [31:0] instr_t;
    typedef logic [4:0]  reg_t;

    // ==========================================
    // RV32I OPCODES
    // ==========================================

    localparam logic [6:0] OP_R      = 7'b0110011;
    localparam logic [6:0] OP_I      = 7'b0010011;
    localparam logic [6:0] OP_LOAD   = 7'b0000011;
    localparam logic [6:0] OP_STORE  = 7'b0100011;
    localparam logic [6:0] OP_BRANCH = 7'b1100011;
    localparam logic [6:0] OP_LUI    = 7'b0110111;
    localparam logic [6:0] OP_AUIPC  = 7'b0010111;
    localparam logic [6:0] OP_JAL    = 7'b1101111;
    localparam logic [6:0] OP_JALR   = 7'b1100111;

    // ==========================================
    // GENERIC INSTRUCTION ENCODERS
    // ==========================================

    function automatic instr_t encode_r(
        input logic [6:0] funct7,
        input reg_t rs2,
        input reg_t rs1,
        input logic [2:0] funct3,
        input reg_t rd,
        input logic [6:0] opcode
    );
        return {
            funct7, rs2, rs1,
            funct3, rd, opcode
        };
    endfunction

    function automatic instr_t encode_i(
        input logic [11:0] imm,
        input reg_t rs1,
        input logic [2:0] funct3,
        input reg_t rd,
        input logic [6:0] opcode
    );
        return {
            imm, rs1, funct3, rd, opcode
        };
    endfunction

    function automatic instr_t encode_s(
        input logic [11:0] imm,
        input reg_t rs2,
        input reg_t rs1,
        input logic [2:0] funct3,
        input logic [6:0] opcode
    );
        return {
            imm[11:5], rs2, rs1,
            funct3, imm[4:0], opcode
        };
    endfunction

    function automatic instr_t encode_b(
        input logic [12:0] imm,
        input reg_t rs2,
        input reg_t rs1,
        input logic [2:0] funct3,
        input logic [6:0] opcode
    );
        return {
            imm[12],
            imm[10:5],
            rs2,
            rs1,
            funct3,
            imm[4:1],
            imm[11],
            opcode
        };
    endfunction

    function automatic instr_t encode_u(
        input logic [19:0] imm,
        input reg_t rd,
        input logic [6:0] opcode
    );
        return {imm, rd, opcode};
    endfunction

    function automatic instr_t encode_j(
        input logic [20:0] imm,
        input reg_t rd,
        input logic [6:0] opcode
    );
        return {
            imm[20],
            imm[10:1],
            imm[11],
            imm[19:12],
            rd,
            opcode
        };
    endfunction

    // ==========================================
    // R-TYPE INSTRUCTIONS (10)
    // ==========================================

    function automatic instr_t rv_add(
        input reg_t rd, rs1, rs2
    );
        return encode_r(
            7'h00, rs2, rs1, 3'h0, rd, OP_R
        );
    endfunction

    function automatic instr_t rv_sub(
        input reg_t rd, rs1, rs2
    );
        return encode_r(
            7'h20, rs2, rs1, 3'h0, rd, OP_R
        );
    endfunction

    function automatic instr_t rv_sll(
        input reg_t rd, rs1, rs2
    );
        return encode_r(
            7'h00, rs2, rs1, 3'h1, rd, OP_R
        );
    endfunction

    function automatic instr_t rv_slt(
        input reg_t rd, rs1, rs2
    );
        return encode_r(
            7'h00, rs2, rs1, 3'h2, rd, OP_R
        );
    endfunction

    function automatic instr_t rv_sltu(
        input reg_t rd, rs1, rs2
    );
        return encode_r(
            7'h00, rs2, rs1, 3'h3, rd, OP_R
        );
    endfunction

    function automatic instr_t rv_xor(
        input reg_t rd, rs1, rs2
    );
        return encode_r(
            7'h00, rs2, rs1, 3'h4, rd, OP_R
        );
    endfunction

    function automatic instr_t rv_srl(
        input reg_t rd, rs1, rs2
    );
        return encode_r(
            7'h00, rs2, rs1, 3'h5, rd, OP_R
        );
    endfunction

    function automatic instr_t rv_sra(
        input reg_t rd, rs1, rs2
    );
        return encode_r(
            7'h20, rs2, rs1, 3'h5, rd, OP_R
        );
    endfunction

    function automatic instr_t rv_or(
        input reg_t rd, rs1, rs2
    );
        return encode_r(
            7'h00, rs2, rs1, 3'h6, rd, OP_R
        );
    endfunction

    function automatic instr_t rv_and(
        input reg_t rd, rs1, rs2
    );
        return encode_r(
            7'h00, rs2, rs1, 3'h7, rd, OP_R
        );
    endfunction

    // ==========================================
    // I-TYPE INSTRUCTIONS (9)
    // ==========================================

    function automatic instr_t rv_addi(
        input reg_t rd, rs1,
        input int imm
    );
        return encode_i(
            imm[11:0], rs1, 3'h0, rd, OP_I
        );
    endfunction

    function automatic instr_t rv_slti(
        input reg_t rd, rs1,
        input int imm
    );
        return encode_i(
            imm[11:0], rs1, 3'h2, rd, OP_I
        );
    endfunction

    function automatic instr_t rv_sltiu(
        input reg_t rd, rs1,
        input int imm
    );
        return encode_i(
            imm[11:0], rs1, 3'h3, rd, OP_I
        );
    endfunction

    function automatic instr_t rv_xori(
        input reg_t rd, rs1,
        input int imm
    );
        return encode_i(
            imm[11:0], rs1, 3'h4, rd, OP_I
        );
    endfunction

    function automatic instr_t rv_ori(
        input reg_t rd, rs1,
        input int imm
    );
        return encode_i(
            imm[11:0], rs1, 3'h6, rd, OP_I
        );
    endfunction

    function automatic instr_t rv_andi(
        input reg_t rd, rs1,
        input int imm
    );
        return encode_i(
            imm[11:0], rs1, 3'h7, rd, OP_I
        );
    endfunction

    function automatic instr_t rv_slli(
        input reg_t rd, rs1,
        input logic [4:0] shamt
    );
        return encode_i(
            {7'h00, shamt},
            rs1, 3'h1, rd, OP_I
        );
    endfunction

    function automatic instr_t rv_srli(
        input reg_t rd, rs1,
        input logic [4:0] shamt
    );
        return encode_i(
            {7'h00, shamt},
            rs1, 3'h5, rd, OP_I
        );
    endfunction

    function automatic instr_t rv_srai(
        input reg_t rd, rs1,
        input logic [4:0] shamt
    );
        return encode_i(
            {7'h20, shamt},
            rs1, 3'h5, rd, OP_I
        );
    endfunction

    // ==========================================
    // LOAD INSTRUCTIONS (5)
    // ==========================================

    function automatic instr_t rv_lb(
        input reg_t rd, rs1,
        input int imm
    );
        return encode_i(
            imm[11:0], rs1, 3'h0, rd, OP_LOAD
        );
    endfunction

    function automatic instr_t rv_lh(
        input reg_t rd, rs1,
        input int imm
    );
        return encode_i(
            imm[11:0], rs1, 3'h1, rd, OP_LOAD
        );
    endfunction

    function automatic instr_t rv_lw(
        input reg_t rd, rs1,
        input int imm
    );
        return encode_i(
            imm[11:0], rs1, 3'h2, rd, OP_LOAD
        );
    endfunction

    function automatic instr_t rv_lbu(
        input reg_t rd, rs1,
        input int imm
    );
        return encode_i(
            imm[11:0], rs1, 3'h4, rd, OP_LOAD
        );
    endfunction

    function automatic instr_t rv_lhu(
        input reg_t rd, rs1,
        input int imm
    );
        return encode_i(
            imm[11:0], rs1, 3'h5, rd, OP_LOAD
        );
    endfunction

    // ==========================================
    // STORE INSTRUCTIONS (3)
    // Argument order: rs2, rs1, offset
    // ==========================================

    function automatic instr_t rv_sb(
        input reg_t rs2, rs1,
        input int imm
    );
        return encode_s(
            imm[11:0], rs2, rs1, 3'h0, OP_STORE
        );
    endfunction

    function automatic instr_t rv_sh(
        input reg_t rs2, rs1,
        input int imm
    );
        return encode_s(
            imm[11:0], rs2, rs1, 3'h1, OP_STORE
        );
    endfunction

    function automatic instr_t rv_sw(
        input reg_t rs2, rs1,
        input int imm
    );
        return encode_s(
            imm[11:0], rs2, rs1, 3'h2, OP_STORE
        );
    endfunction

    // ==========================================
    // BRANCH INSTRUCTIONS (6)
    // Offset is in bytes, relative to current PC
    // ==========================================

    function automatic instr_t rv_beq(
        input reg_t rs1, rs2,
        input int offset
    );
        return encode_b(
            offset[12:0], rs2, rs1,
            3'h0, OP_BRANCH
        );
    endfunction

    function automatic instr_t rv_bne(
        input reg_t rs1, rs2,
        input int offset
    );
        return encode_b(
            offset[12:0], rs2, rs1,
            3'h1, OP_BRANCH
        );
    endfunction

    function automatic instr_t rv_blt(
        input reg_t rs1, rs2,
        input int offset
    );
        return encode_b(
            offset[12:0], rs2, rs1,
            3'h4, OP_BRANCH
        );
    endfunction

    function automatic instr_t rv_bge(
        input reg_t rs1, rs2,
        input int offset
    );
        return encode_b(
            offset[12:0], rs2, rs1,
            3'h5, OP_BRANCH
        );
    endfunction

    function automatic instr_t rv_bltu(
        input reg_t rs1, rs2,
        input int offset
    );
        return encode_b(
            offset[12:0], rs2, rs1,
            3'h6, OP_BRANCH
        );
    endfunction

    function automatic instr_t rv_bgeu(
        input reg_t rs1, rs2,
        input int offset
    );
        return encode_b(
            offset[12:0], rs2, rs1,
            3'h7, OP_BRANCH
        );
    endfunction

    // ==========================================
    // U-TYPE INSTRUCTIONS (2)
    // ==========================================

    function automatic instr_t rv_lui(
        input reg_t rd,
        input logic [19:0] imm
    );
        return encode_u(imm, rd, OP_LUI);
    endfunction

    function automatic instr_t rv_auipc(
        input reg_t rd,
        input logic [19:0] imm
    );
        return encode_u(imm, rd, OP_AUIPC);
    endfunction

    // ==========================================
    // JUMP INSTRUCTIONS (2)
    // ==========================================

    function automatic instr_t rv_jal(
        input reg_t rd,
        input int offset
    );
        return encode_j(
            offset[20:0], rd, OP_JAL
        );
    endfunction

    function automatic instr_t rv_jalr(
        input reg_t rd, rs1,
        input int imm
    );
        return encode_i(
            imm[11:0], rs1, 3'h0, rd, OP_JALR
        );
    endfunction

    // ==========================================
    // SPECIAL VERIFICATION INSTRUCTIONS
    // ==========================================

    function automatic instr_t rv_nop();
        return 32'h00000013;
    endfunction

    function automatic instr_t rv_illegal();
        return 32'hFFFFFFFF;
    endfunction

endpackage

