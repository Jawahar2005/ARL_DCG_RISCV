`ifndef RISCV_INSTRUCTION_COVERAGE_SVH
`define RISCV_INSTRUCTION_COVERAGE_SVH

typedef enum int {
    C_ADD, C_SUB, C_SLL, C_SLT, C_SLTU,
    C_XOR, C_SRL, C_SRA, C_OR, C_AND,

    C_ADDI, C_SLTI, C_SLTIU,
    C_XORI, C_ORI, C_ANDI,
    C_SLLI, C_SRLI, C_SRAI,

    C_LB, C_LH, C_LW, C_LBU, C_LHU,

    C_SB, C_SH, C_SW,

    C_BEQ, C_BNE, C_BLT,
    C_BGE, C_BLTU, C_BGEU,

    C_LUI, C_AUIPC,
    C_JAL, C_JALR,

    C_UNKNOWN
} riscv_cov_instr_e;


class riscv_instruction_coverage extends uvm_object;

    `uvm_object_utils(riscv_instruction_coverage)

    bit instruction_seen[37];

    int unsigned instruction_hits[37];

    int unsigned total_samples = 0;
    int unsigned unknown_samples = 0;

    covergroup instruction_cg with function sample(
        riscv_cov_instr_e kind,
        int mode,
        int category
    );

        option.per_instance = 1;

        cp_instruction: coverpoint kind {
            bins instructions[] = {[C_ADD:C_JALR]};
            illegal_bins unknown = {C_UNKNOWN};
        }

        cp_mode: coverpoint mode {
            bins modes[] = {[0:4]};
        }

        cp_category: coverpoint category {
            bins categories[] = {[0:8]};
        }

        instruction_mode_cross:
            cross cp_instruction, cp_mode;

    endgroup


    covergroup branch_cg with function sample(
        riscv_cov_instr_e kind,
        bit taken
    );

        option.per_instance = 1;

        cp_branch: coverpoint kind {
            bins branches[] = {[C_BEQ:C_BGEU]};
        }

        cp_taken: coverpoint taken {
            bins not_taken = {0};
            bins taken = {1};
        }

        branch_outcome_cross:
            cross cp_branch, cp_taken;

    endgroup


    covergroup register_cg with function sample(
        int rd
    );

        option.per_instance = 1;

        cp_rd: coverpoint rd {
            bins registers[] = {[0:31]};
        }

    endgroup


    covergroup memory_cg with function sample(
        riscv_cov_instr_e kind,
        bit [3:0] mask
    );

        option.per_instance = 1;

        cp_memory_instruction: coverpoint kind {
            bins loads[] = {[C_LB:C_LHU]};
            bins stores[] = {[C_SB:C_SW]};
        }

        cp_mask: coverpoint mask {
            bins byte_lane[] = {
                4'b0001,
                4'b0010,
                4'b0100,
                4'b1000
            };

            bins halfword_lane[] = {
                4'b0011,
                4'b1100
            };

            bins word_access = {4'b1111};

            illegal_bins invalid = default;
        }

    endgroup


    function new(
        string name = "riscv_instruction_coverage"
    );

        super.new(name);

        instruction_cg = new();
        branch_cg = new();
        register_cg = new();
        memory_cg = new();

    endfunction


    function riscv_cov_instr_e decode_instruction(
        logic [31:0] instr
    );

        logic [6:0] opcode;
        logic [2:0] funct3;
        logic [6:0] funct7;

        opcode = instr[6:0];
        funct3 = instr[14:12];
        funct7 = instr[31:25];

        case (opcode)

            7'b0110011: begin

                case ({funct7, funct3})

                    10'b0000000_000: return C_ADD;
                    10'b0100000_000: return C_SUB;
                    10'b0000000_001: return C_SLL;
                    10'b0000000_010: return C_SLT;
                    10'b0000000_011: return C_SLTU;
                    10'b0000000_100: return C_XOR;
                    10'b0000000_101: return C_SRL;
                    10'b0100000_101: return C_SRA;
                    10'b0000000_110: return C_OR;
                    10'b0000000_111: return C_AND;

                    default: return C_UNKNOWN;

                endcase

            end

            7'b0010011: begin

                case (funct3)

                    3'b000: return C_ADDI;
                    3'b010: return C_SLTI;
                    3'b011: return C_SLTIU;
                    3'b100: return C_XORI;
                    3'b110: return C_ORI;
                    3'b111: return C_ANDI;

                    3'b001: begin

                        if (funct7 == 7'b0000000)
                            return C_SLLI;

                        return C_UNKNOWN;

                    end

                    3'b101: begin

                        if (funct7 == 7'b0000000)
                            return C_SRLI;

                        if (funct7 == 7'b0100000)
                            return C_SRAI;

                        return C_UNKNOWN;

                    end

                    default: return C_UNKNOWN;

                endcase

            end

            7'b0000011: begin

                case (funct3)

                    3'b000: return C_LB;
                    3'b001: return C_LH;
                    3'b010: return C_LW;
                    3'b100: return C_LBU;
                    3'b101: return C_LHU;

                    default: return C_UNKNOWN;

                endcase

            end

            7'b0100011: begin

                case (funct3)

                    3'b000: return C_SB;
                    3'b001: return C_SH;
                    3'b010: return C_SW;

                    default: return C_UNKNOWN;

                endcase

            end

            7'b1100011: begin

                case (funct3)

                    3'b000: return C_BEQ;
                    3'b001: return C_BNE;
                    3'b100: return C_BLT;
                    3'b101: return C_BGE;
                    3'b110: return C_BLTU;
                    3'b111: return C_BGEU;

                    default: return C_UNKNOWN;

                endcase

            end

            7'b0110111: return C_LUI;

            7'b0010111: return C_AUIPC;

            7'b1101111: return C_JAL;

            7'b1100111: begin

                if (funct3 == 3'b000)
                    return C_JALR;

                return C_UNKNOWN;

            end

            default: return C_UNKNOWN;

        endcase

    endfunction


    function int get_category(
        riscv_cov_instr_e kind
    );

        if (kind inside {[C_ADD:C_AND]})
            return 0;

        if (kind inside {[C_ADDI:C_ANDI]})
            return 1;

        if (kind inside {[C_SLLI:C_SRAI]})
            return 2;

        if (kind inside {[C_LB:C_LHU]})
            return 3;

        if (kind inside {[C_SB:C_SW]})
            return 4;

        if (kind inside {[C_BEQ:C_BGEU]})
            return 5;

        if (kind == C_LUI)
            return 6;

        if (kind == C_AUIPC)
            return 7;

        if (kind inside {[C_JAL:C_JALR]})
            return 8;

        return -1;

    endfunction


    function void sample_packet(
        riscv_retire_item item
    );

        riscv_cov_instr_e kind;

        logic [31:0] branch_offset;

        bit taken;

        if (item == null)
            return;

        if (item.valid !== 1'b1)
            return;

        total_samples++;

        kind = decode_instruction(item.instr);

        if (kind == C_UNKNOWN) begin

            unknown_samples++;

            `uvm_error(
                "INSTR_COV",
                $sformatf(
                    "Unknown retired instruction %08h",
                    item.instr
                )
            )

            return;

        end

        instruction_seen[int'(kind)] = 1;

        instruction_hits[int'(kind)]++;

        instruction_cg.sample(
            kind,
            int'(item.power_mode),
            get_category(kind)
        );

        // Sample encoded destination registers.
        // Includes instructions targeting x0.

        if (kind inside {
            [C_ADD:C_LHU],
            [C_LUI:C_JALR]
        })

            register_cg.sample(
                int'(item.instr[11:7])
            );

        // Branch outcome is observable when
        // the target differs from PC + 4.

        if (kind inside {[C_BEQ:C_BGEU]}) begin

            branch_offset = {
                {19{item.instr[31]}},
                item.instr[31],
                item.instr[7],
                item.instr[30:25],
                item.instr[11:8],
                1'b0
            };

            if (branch_offset != 32'd4) begin

                taken =
                    item.next_pc != item.pc + 32'd4;

                branch_cg.sample(kind, taken);

            end

        end

        if (item.mem_read)

            memory_cg.sample(
                kind,
                item.mem_rmask
            );

        if (item.mem_write)

            memory_cg.sample(
                kind,
                item.mem_wmask
            );

    endfunction


    function int unsigned get_unique_count();

        int unsigned count;

        count = 0;

        foreach (instruction_seen[i])

            if (instruction_seen[i])
                count++;

        return count;

    endfunction


    function real get_instruction_coverage();

        return 100.0 * get_unique_count() / 37.0;

    endfunction


    function void print_summary();

        riscv_cov_instr_e kind;

        $display("====================================");
        $display(" INSTRUCTION COVERAGE SUMMARY");
        $display("====================================");

        $display(
            "Retirement samples : %0d",
            total_samples
        );

        $display(
            "Unique instructions: %0d / 37",
            get_unique_count()
        );

        $display(
            "Instruction coverage: %0.2f%%",
            get_instruction_coverage()
        );

        $display(
            "Unknown instructions: %0d",
            unknown_samples
        );

        foreach (instruction_hits[i]) begin

            kind = riscv_cov_instr_e'(i);

            $display(
                "%-12s Hits=%0d",
                kind.name(),
                instruction_hits[i]
            );

        end

    endfunction

endclass

`endif
