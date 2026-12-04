package rv32i_random_instruction_pkg;

    import rv32i_encoder_pkg::*;


    typedef enum int {

        RAND_ADD,
        RAND_SUB,
        RAND_SLL,
        RAND_SLT,
        RAND_SLTU,
        RAND_XOR,
        RAND_SRL,
        RAND_SRA,
        RAND_OR,
        RAND_AND,

        RAND_ADDI,
        RAND_SLTI,
        RAND_SLTIU,
        RAND_XORI,
        RAND_ORI,
        RAND_ANDI,
        RAND_SLLI,
        RAND_SRLI,
        RAND_SRAI,

        RAND_LB,
        RAND_LH,
        RAND_LW,
        RAND_LBU,
        RAND_LHU,

        RAND_SB,
        RAND_SH,
        RAND_SW,

        RAND_BEQ,
        RAND_BNE,
        RAND_BLT,
        RAND_BGE,
        RAND_BLTU,
        RAND_BGEU,

        RAND_LUI,
        RAND_AUIPC,

        RAND_JAL,
        RAND_JALR

    } random_instr_kind_e;


    class rv32i_random_instruction;

        rand random_instr_kind_e kind;

        rand bit [4:0] rd;

        rand bit [4:0] rs1;

        rand bit [4:0] rs2;

        rand int signed imm;

        rand bit [4:0] shamt;

        rand bit [19:0] upper_imm;

        rand int unsigned mem_offset;


        // =====================================
        // Register constraints
        // =====================================

        constraint c_registers {

            rd inside {[0:27]};

            rs1 inside {[0:27]};

            rs2 inside {[0:27]};

        }


        // =====================================
        // Immediate constraints
        // =====================================

        constraint c_immediate {

            imm inside {[-2048:2047]};

            imm dist {

                -2048 := 5,

                -1 := 5,

                0 := 10,

                1 := 5,

                2047 := 5,

                [-2047:-2] :/ 35,

                [2:2046] :/ 35

            };

        }


        // =====================================
        // Memory constraints
        // =====================================

        constraint c_memory {

            mem_offset inside {[0:1023]};


            if (kind inside {

                RAND_LH,
                RAND_LHU,
                RAND_SH

            }) {

                mem_offset % 2 == 0;

            }


            if (kind inside {

                RAND_LW,
                RAND_SW

            }) {

                mem_offset % 4 == 0;

            }

        }


        // =====================================
        // Weighted instruction distribution
        // =====================================

        constraint c_distribution {

            kind dist {

                [RAND_ADD:RAND_AND] :/ 25,

                [RAND_ADDI:RAND_SRAI] :/ 25,

                [RAND_LB:RAND_LHU] :/ 15,

                [RAND_SB:RAND_SW] :/ 10,

                [RAND_BEQ:RAND_BGEU] :/ 15,

                [RAND_LUI:RAND_AUIPC] :/ 5,

                [RAND_JAL:RAND_JALR] :/ 5

            };

        }


        // =====================================
        // Instruction encoding
        // =====================================

        function logic [31:0] encode();

            case (kind)

                RAND_ADD:
                    return rv_add(rd, rs1, rs2);

                RAND_SUB:
                    return rv_sub(rd, rs1, rs2);

                RAND_SLL:
                    return rv_sll(rd, rs1, rs2);

                RAND_SLT:
                    return rv_slt(rd, rs1, rs2);

                RAND_SLTU:
                    return rv_sltu(rd, rs1, rs2);

                RAND_XOR:
                    return rv_xor(rd, rs1, rs2);

                RAND_SRL:
                    return rv_srl(rd, rs1, rs2);

                RAND_SRA:
                    return rv_sra(rd, rs1, rs2);

                RAND_OR:
                    return rv_or(rd, rs1, rs2);

                RAND_AND:
                    return rv_and(rd, rs1, rs2);


                RAND_ADDI:
                    return rv_addi(rd, rs1, imm);

                RAND_SLTI:
                    return rv_slti(rd, rs1, imm);

                RAND_SLTIU:
                    return rv_sltiu(rd, rs1, imm);

                RAND_XORI:
                    return rv_xori(rd, rs1, imm);

                RAND_ORI:
                    return rv_ori(rd, rs1, imm);

                RAND_ANDI:
                    return rv_andi(rd, rs1, imm);

                RAND_SLLI:
                    return rv_slli(rd, rs1, shamt);

                RAND_SRLI:
                    return rv_srli(rd, rs1, shamt);

                RAND_SRAI:
                    return rv_srai(rd, rs1, shamt);


                RAND_LB:
                    return rv_lb(rd, 5'd28, mem_offset);

                RAND_LH:
                    return rv_lh(rd, 5'd28, mem_offset);

                RAND_LW:
                    return rv_lw(rd, 5'd28, mem_offset);

                RAND_LBU:
                    return rv_lbu(rd, 5'd28, mem_offset);

                RAND_LHU:
                    return rv_lhu(rd, 5'd28, mem_offset);


                RAND_SB:
                    return rv_sb(rs2, 5'd28, mem_offset);

                RAND_SH:
                    return rv_sh(rs2, 5'd28, mem_offset);

                RAND_SW:
                    return rv_sw(rs2, 5'd28, mem_offset);


                RAND_BEQ:
                    return rv_beq(rs1, rs2, 8);

                RAND_BNE:
                    return rv_bne(rs1, rs2, 8);

                RAND_BLT:
                    return rv_blt(rs1, rs2, 8);

                RAND_BGE:
                    return rv_bge(rs1, rs2, 8);

                RAND_BLTU:
                    return rv_bltu(rs1, rs2, 8);

                RAND_BGEU:
                    return rv_bgeu(rs1, rs2, 8);


                RAND_LUI:
                    return rv_lui(rd, upper_imm);

                RAND_AUIPC:
                    return rv_auipc(rd, upper_imm);


                RAND_JAL:
                    return rv_jal(rd, 8);

                RAND_JALR:
                    return rv_jalr(rd, 5'd30, 0);


                default: begin

                    $fatal(1, "Unknown random instruction");

                    return rv_nop();

                end

            endcase

        endfunction

    endclass

endpackage
