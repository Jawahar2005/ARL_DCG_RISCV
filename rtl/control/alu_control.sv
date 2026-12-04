
module alu_control (

    input  logic [6:0] opcode,
    input  logic [2:0] funct3,
    input  logic [6:0] funct7,

    output logic [3:0] alu_ctrl,
    output logic       illegal
);

    // ALU operation encodings

    localparam ALU_ADD    = 4'h0,
               ALU_SUB    = 4'h1,
               ALU_AND    = 4'h2,
               ALU_OR     = 4'h3,
               ALU_XOR    = 4'h4,
               ALU_SLL    = 4'h5,
               ALU_SRL    = 4'h6,
               ALU_SRA    = 4'h7,
               ALU_SLT    = 4'h8,
               ALU_SLTU   = 4'h9,
               ALU_PASS_B = 4'hA;

    always_comb begin

        // Default assignments
        alu_ctrl = ALU_ADD;
        illegal  = 1'b0;

        case (opcode)

            // R-type instructions

            7'b0110011: begin

                case ({funct7, funct3})

                    10'b0000000_000:
                        alu_ctrl = ALU_ADD;

                    10'b0100000_000:
                        alu_ctrl = ALU_SUB;

                    10'b0000000_111:
                        alu_ctrl = ALU_AND;

                    10'b0000000_110:
                        alu_ctrl = ALU_OR;

                    10'b0000000_100:
                        alu_ctrl = ALU_XOR;

                    10'b0000000_001:
                        alu_ctrl = ALU_SLL;

                    10'b0000000_101:
                        alu_ctrl = ALU_SRL;

                    10'b0100000_101:
                        alu_ctrl = ALU_SRA;

                    10'b0000000_010:
                        alu_ctrl = ALU_SLT;

                    10'b0000000_011:
                        alu_ctrl = ALU_SLTU;

                    default:
                        illegal = 1'b1;

                endcase

            end

            // I-type arithmetic instructions

            7'b0010011: begin

                case (funct3)

                    3'b000: alu_ctrl = ALU_ADD;

                    3'b111: alu_ctrl = ALU_AND;

                    3'b110: alu_ctrl = ALU_OR;

                    3'b100: alu_ctrl = ALU_XOR;

                    3'b010: alu_ctrl = ALU_SLT;

                    3'b011: alu_ctrl = ALU_SLTU;

                    // SLLI
                    3'b001: begin

                        if (funct7 == 7'b0000000)
                            alu_ctrl = ALU_SLL;
                        else
                            illegal = 1'b1;

                    end

                    // SRLI and SRAI
                    3'b101: begin

                        case (funct7)

                            7'b0000000:
                                alu_ctrl = ALU_SRL;

                            7'b0100000:
                                alu_ctrl = ALU_SRA;

                            default:
                                illegal = 1'b1;

                        endcase

                    end

                    default:
                        illegal = 1'b1;

                endcase

            end

            // Load instructions
            7'b0000011: begin

                alu_ctrl = ALU_ADD;

                case (funct3)

                    3'b000,  // LB
                    3'b001,  // LH
                    3'b010,  // LW
                    3'b100,  // LBU
                    3'b101:  // LHU
                        illegal = 1'b0;

                    default:
                        illegal = 1'b1;

                endcase

            end

            // Store instructions
            7'b0100011: begin

                alu_ctrl = ALU_ADD;

                case (funct3)

                    3'b000,  // SB
                    3'b001,  // SH
                    3'b010:  // SW
                        illegal = 1'b0;

                    default:
                        illegal = 1'b1;

                endcase

            end

            // Branch instructions
            7'b1100011: begin

                // Branch comparison is performed
                // by a separate branch unit.

                alu_ctrl = ALU_SUB;

                case (funct3)

                    3'b000,  // BEQ
                    3'b001,  // BNE
                    3'b100,  // BLT
                    3'b101,  // BGE
                    3'b110,  // BLTU
                    3'b111:  // BGEU
                        illegal = 1'b0;

                    default:
                        illegal = 1'b1;

                endcase

            end

            // LUI
            7'b0110111:
                alu_ctrl = ALU_PASS_B;

            // AUIPC
            7'b0010111:
                alu_ctrl = ALU_ADD;

            // JAL
            7'b1101111:
                alu_ctrl = ALU_ADD;

            // JALR
            7'b1100111: begin

                alu_ctrl = ALU_ADD;

                if (funct3 != 3'b000)
                    illegal = 1'b1;

            end

            // Unsupported instruction

            default: begin

                alu_ctrl = ALU_ADD;
                illegal  = 1'b1;

            end

        endcase

    end

endmodule

