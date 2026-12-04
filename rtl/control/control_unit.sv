
module control_unit (

    input  logic [6:0] opcode,
    input  logic [2:0] funct3,
    input  logic       alu_illegal,

    output logic       reg_write,
    output logic       mem_read,
    output logic       mem_write,

    output logic       branch,
    output logic       jump,
    output logic       jalr,

    output logic [2:0] imm_sel,
    output logic [1:0] src_a_sel,
    output logic       src_b_sel,
    output logic [1:0] wb_sel,

    output logic [1:0] mem_size,
    output logic       load_unsigned,

    output logic       illegal
);

    // Opcode definitions
    localparam OP_RTYPE  = 7'b0110011,
               OP_ITYPE  = 7'b0010011,
               OP_LOAD   = 7'b0000011,
               OP_STORE  = 7'b0100011,
               OP_BRANCH = 7'b1100011,
               OP_LUI    = 7'b0110111,
               OP_AUIPC  = 7'b0010111,
               OP_JAL    = 7'b1101111,
               OP_JALR   = 7'b1100111;

    // Immediate selection
    localparam IMM_I = 3'd0,
               IMM_S = 3'd1,
               IMM_B = 3'd2,
               IMM_U = 3'd3,
               IMM_J = 3'd4;

    // ALU source A
    localparam SRC_A_RS1  = 2'd0,
               SRC_A_PC   = 2'd1,
               SRC_A_ZERO = 2'd2;

    // ALU source B
    localparam SRC_B_RS2 = 1'b0,
               SRC_B_IMM = 1'b1;

    // Writeback selection
    localparam WB_ALU = 2'd0,
               WB_MEM = 2'd1,
               WB_PC4 = 2'd2,
               WB_IMM = 2'd3;

    // Memory access size
    localparam MEM_BYTE = 2'd0,
               MEM_HALF = 2'd1,
               MEM_WORD = 2'd2;

    always_comb begin

        // Default control values
        reg_write     = 1'b0;
        mem_read      = 1'b0;
        mem_write     = 1'b0;

        branch        = 1'b0;
        jump          = 1'b0;
        jalr          = 1'b0;

        imm_sel       = IMM_I;
        src_a_sel     = SRC_A_RS1;
        src_b_sel     = SRC_B_RS2;
        wb_sel        = WB_ALU;

        mem_size      = MEM_WORD;
        load_unsigned = 1'b0;

        illegal       = 1'b0;

        case (opcode)

            // R-type arithmetic
            OP_RTYPE: begin

                reg_write = 1'b1;
                src_a_sel = SRC_A_RS1;
                src_b_sel = SRC_B_RS2;
                wb_sel    = WB_ALU;

            end

            // I-type arithmetic
            OP_ITYPE: begin

                reg_write = 1'b1;
                imm_sel   = IMM_I;
                src_a_sel = SRC_A_RS1;
                src_b_sel = SRC_B_IMM;
                wb_sel    = WB_ALU;

            end

            // Load instructions
            OP_LOAD: begin

                reg_write = 1'b1;
                mem_read  = 1'b1;

                imm_sel   = IMM_I;
                src_a_sel = SRC_A_RS1;
                src_b_sel = SRC_B_IMM;
                wb_sel    = WB_MEM;

                case (funct3)

                    3'b000: begin // LB
                        mem_size = MEM_BYTE;
                    end

                    3'b001: begin // LH
                        mem_size = MEM_HALF;
                    end

                    3'b010: begin // LW
                        mem_size = MEM_WORD;
                    end

                    3'b100: begin // LBU
                        mem_size      = MEM_BYTE;
                        load_unsigned = 1'b1;
                    end

                    3'b101: begin // LHU
                        mem_size      = MEM_HALF;
                        load_unsigned = 1'b1;
                    end

                    default:
                        illegal = 1'b1;

                endcase

            end

            // Store instructions
            OP_STORE: begin

                mem_write = 1'b1;

                imm_sel   = IMM_S;
                src_a_sel = SRC_A_RS1;
                src_b_sel = SRC_B_IMM;

                case (funct3)

                    3'b000: mem_size = MEM_BYTE; // SB
                    3'b001: mem_size = MEM_HALF; // SH
                    3'b010: mem_size = MEM_WORD; // SW

                    default:
                        illegal = 1'b1;

                endcase

            end

            // Conditional branches
            OP_BRANCH: begin

                branch    = 1'b1;

                imm_sel   = IMM_B;
                src_a_sel = SRC_A_RS1;
                src_b_sel = SRC_B_RS2;

                case (funct3)

                    3'b000, // BEQ
                    3'b001, // BNE
                    3'b100, // BLT
                    3'b101, // BGE
                    3'b110, // BLTU
                    3'b111: // BGEU
                        illegal = 1'b0;

                    default:
                        illegal = 1'b1;

                endcase

            end

            // Load upper immediate
            OP_LUI: begin

                reg_write = 1'b1;

                imm_sel   = IMM_U;
                src_a_sel = SRC_A_ZERO;
                src_b_sel = SRC_B_IMM;
                wb_sel    = WB_IMM;

            end

            // Add upper immediate to PC
            OP_AUIPC: begin

                reg_write = 1'b1;

                imm_sel   = IMM_U;
                src_a_sel = SRC_A_PC;
                src_b_sel = SRC_B_IMM;
                wb_sel    = WB_ALU;

            end

            // Jump and link
            OP_JAL: begin

                reg_write = 1'b1;
                jump      = 1'b1;

                imm_sel   = IMM_J;
                src_a_sel = SRC_A_PC;
                src_b_sel = SRC_B_IMM;
                wb_sel    = WB_PC4;

            end

            // Jump and link register
            OP_JALR: begin

                reg_write = 1'b1;
                jump      = 1'b1;
                jalr      = 1'b1;

                imm_sel   = IMM_I;
                src_a_sel = SRC_A_RS1;
                src_b_sel = SRC_B_IMM;
                wb_sel    = WB_PC4;

                if (funct3 != 3'b000)
                    illegal = 1'b1;

            end

            // Unsupported opcode
            default: begin

                illegal = 1'b1;

            end

        endcase

        // Combine instruction legality checks
        illegal = illegal | alu_illegal;

        // Prevent architectural side effects
        // for unsupported instructions
        if (illegal) begin

            reg_write     = 1'b0;
            mem_read      = 1'b0;
            mem_write     = 1'b0;

            branch        = 1'b0;
            jump          = 1'b0;
            jalr          = 1'b0;

            imm_sel       = IMM_I;
            src_a_sel     = SRC_A_RS1;
            src_b_sel     = SRC_B_RS2;
            wb_sel        = WB_ALU;

            mem_size      = MEM_WORD;
            load_unsigned = 1'b0;

        end

    end

endmodule

