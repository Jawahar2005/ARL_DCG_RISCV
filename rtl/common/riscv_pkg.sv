
package riscv_pkg;

    // =========================================
    // Processor configuration
    // =========================================

    parameter int XLEN     = 32;
    parameter int ILEN     = 32;
    parameter int NUM_REGS = 32;
    parameter int REG_ADDR_WIDTH = 5;

    parameter logic [31:0] RESET_PC = 32'h00000000;

    // =========================================
    // RV32I instruction opcodes
    // =========================================

    localparam logic [6:0]
        OPCODE_RTYPE  = 7'b0110011,
        OPCODE_ITYPE  = 7'b0010011,
        OPCODE_LOAD   = 7'b0000011,
        OPCODE_STORE  = 7'b0100011,
        OPCODE_BRANCH = 7'b1100011,
        OPCODE_LUI    = 7'b0110111,
        OPCODE_AUIPC  = 7'b0010111,
        OPCODE_JAL    = 7'b1101111,
        OPCODE_JALR   = 7'b1100111;

    // =========================================
    // ALU operation encoding
    // =========================================

    typedef enum logic [3:0] {

        ALU_ADD    = 4'h0,
        ALU_SUB    = 4'h1,
        ALU_AND    = 4'h2,
        ALU_OR     = 4'h3,
        ALU_XOR    = 4'h4,
        ALU_SLL    = 4'h5,
        ALU_SRL    = 4'h6,
        ALU_SRA    = 4'h7,
        ALU_SLT    = 4'h8,
        ALU_SLTU   = 4'h9,
        ALU_PASS_B = 4'hA

    } alu_op_t;

    // =========================================
    // Immediate types
    // =========================================

    typedef enum logic [2:0] {

        IMM_I = 3'd0,
        IMM_S = 3'd1,
        IMM_B = 3'd2,
        IMM_U = 3'd3,
        IMM_J = 3'd4

    } imm_type_t;

    // =========================================
    // Write-back source selection
    // =========================================

    typedef enum logic [1:0] {

        WB_ALU = 2'd0,
        WB_MEM = 2'd1,
        WB_PC4 = 2'd2,
        WB_IMM = 2'd3

    } wb_sel_t;

    // =========================================
    // ALU operand A selection
    // =========================================

    typedef enum logic [1:0] {

        SRC_A_RS1  = 2'd0,
        SRC_A_PC   = 2'd1,
        SRC_A_ZERO = 2'd2

    } src_a_sel_t;

    // =========================================
    // ALU operand B selection
    // =========================================

    typedef enum logic {

        SRC_B_RS2 = 1'b0,
        SRC_B_IMM = 1'b1

    } src_b_sel_t;

    // =========================================
    // Memory access size
    // =========================================

    typedef enum logic [1:0] {

        MEM_BYTE = 2'd0,
        MEM_HALF = 2'd1,
        MEM_WORD = 2'd2

    } mem_size_t;

    // =========================================
    // Main processor control signals
    // =========================================

    typedef struct packed {

        logic       reg_write;
        logic       mem_read;
        logic       mem_write;
        logic       branch;
        logic       jump;
        logic       jalr;
        logic       illegal;
        logic       load_unsigned;

        alu_op_t    alu_op;
        imm_type_t  imm_type;
        wb_sel_t    wb_sel;
        src_a_sel_t src_a_sel;
        src_b_sel_t src_b_sel;
        mem_size_t  mem_size;

    } control_t;

    // =========================================
    // Proposed ARL-DCG resource requirements
    // =========================================

    typedef struct packed {

        logic rs1_required;
        logic rs2_required;
        logic imm_required;
        logic pc_required;
        logic rd_required;
        logic alu_required;
        logic store_data_required;
        logic branch_required;
        logic mem_required;

    } resource_mask_t;

    // =========================================
    // Standard RISC-V NOP instruction
    // ADDI x0, x0, 0
    // =========================================

    localparam logic [31:0] NOP_INSTR =
        32'h00000013;

endpackage

