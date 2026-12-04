`ifndef RISCV_EXECUTION_SUBSCRIBER_SVH
`define RISCV_EXECUTION_SUBSCRIBER_SVH

class riscv_execution_subscriber
    extends uvm_subscriber #(riscv_retire_item);

    `uvm_component_utils(riscv_execution_subscriber)

    int unsigned total_samples = 0;
    int unsigned invalid_samples = 0;

    int unsigned branch_taken = 0;
    int unsigned branch_not_taken = 0;

    int unsigned loads = 0;
    int unsigned stores = 0;
    int unsigned jumps = 0;

    int unsigned instruction_hits[string];

    string instruction_names[37] = '{
        "RAND_ADD",
        "RAND_SUB",
        "RAND_SLL",
        "RAND_SLT",
        "RAND_SLTU",
        "RAND_XOR",
        "RAND_SRL",
        "RAND_SRA",
        "RAND_OR",
        "RAND_AND",
        "RAND_ADDI",
        "RAND_SLTI",
        "RAND_SLTIU",
        "RAND_XORI",
        "RAND_ORI",
        "RAND_ANDI",
        "RAND_SLLI",
        "RAND_SRLI",
        "RAND_SRAI",
        "RAND_LB",
        "RAND_LH",
        "RAND_LW",
        "RAND_LBU",
        "RAND_LHU",
        "RAND_SB",
        "RAND_SH",
        "RAND_SW",
        "RAND_BEQ",
        "RAND_BNE",
        "RAND_BLT",
        "RAND_BGE",
        "RAND_BLTU",
        "RAND_BGEU",
        "RAND_LUI",
        "RAND_AUIPC",
        "RAND_JAL",
        "RAND_JALR"
    };


    covergroup execution_event_cg
        with function sample(int event_id);

        option.per_instance = 1;

        cp_event: coverpoint event_id {

            bins branch_taken     = {0};
            bins branch_not_taken = {1};
            bins load_event       = {2};
            bins store_event      = {3};
            bins jump_event       = {4};
            bins other_event      = {5};

            illegal_bins invalid = default;

        }

    endgroup


    function new(
        string name,
        uvm_component parent
    );

        super.new(name,parent);

        execution_event_cg = new();

        foreach (instruction_names[i])
            instruction_hits[instruction_names[i]] = 0;

    endfunction


    // Independent RV32I instruction decoder

    function string decode_instruction(
        logic [31:0] instr
    );

        logic [6:0] opcode;
        logic [2:0] funct3;
        logic [6:0] funct7;

        opcode = instr[6:0];
        funct3 = instr[14:12];
        funct7 = instr[31:25];

        if ($isunknown(instr))
            return "UNKNOWN";

        case (opcode)

            // Register-register ALU

            7'h33: begin

                if (funct7 == 7'h20) begin

                    case (funct3)
                        3'h0: return "RAND_SUB";
                        3'h5: return "RAND_SRA";
                        default: return "UNKNOWN";
                    endcase

                end

                if (funct7 != 7'h00)
                    return "UNKNOWN";

                case (funct3)
                    3'h0: return "RAND_ADD";
                    3'h1: return "RAND_SLL";
                    3'h2: return "RAND_SLT";
                    3'h3: return "RAND_SLTU";
                    3'h4: return "RAND_XOR";
                    3'h5: return "RAND_SRL";
                    3'h6: return "RAND_OR";
                    3'h7: return "RAND_AND";
                endcase

            end


            // Immediate ALU

            7'h13: begin

                case (funct3)

                    3'h0: return "RAND_ADDI";
                    3'h2: return "RAND_SLTI";
                    3'h3: return "RAND_SLTIU";
                    3'h4: return "RAND_XORI";
                    3'h6: return "RAND_ORI";
                    3'h7: return "RAND_ANDI";

                    3'h1: begin

                        if (funct7 == 7'h00)
                            return "RAND_SLLI";

                    end

                    3'h5: begin

                        if (funct7 == 7'h00)
                            return "RAND_SRLI";

                        if (funct7 == 7'h20)
                            return "RAND_SRAI";

                    end

                endcase

            end


            // Loads

            7'h03: begin

                case (funct3)
                    3'h0: return "RAND_LB";
                    3'h1: return "RAND_LH";
                    3'h2: return "RAND_LW";
                    3'h4: return "RAND_LBU";
                    3'h5: return "RAND_LHU";
                    default: return "UNKNOWN";
                endcase

            end


            // Stores

            7'h23: begin

                case (funct3)
                    3'h0: return "RAND_SB";
                    3'h1: return "RAND_SH";
                    3'h2: return "RAND_SW";
                    default: return "UNKNOWN";
                endcase

            end


            // Conditional branches

            7'h63: begin

                case (funct3)
                    3'h0: return "RAND_BEQ";
                    3'h1: return "RAND_BNE";
                    3'h4: return "RAND_BLT";
                    3'h5: return "RAND_BGE";
                    3'h6: return "RAND_BLTU";
                    3'h7: return "RAND_BGEU";
                    default: return "UNKNOWN";
                endcase

            end


            7'h37: return "RAND_LUI";

            7'h17: return "RAND_AUIPC";

            7'h6f: return "RAND_JAL";

            7'h67: begin

                if (funct3 == 3'h0)
                    return "RAND_JALR";

            end

            default: return "UNKNOWN";

        endcase

        return "UNKNOWN";

    endfunction


    function void record_invalid(string message);

        invalid_samples++;

        `uvm_error("EXECUTION_COVERAGE",message)

    endfunction


    virtual function void write(riscv_retire_item t);

        rv32i_retire_t packet;

        logic [6:0] opcode;

        string instruction_name;

        if (t == null) begin

            record_invalid("Null retirement item");

            return;

        end

        packet = t.to_packet();

        if (packet.valid !== 1'b1) begin

            record_invalid("Invalid retirement packet");

            return;

        end

        total_samples++;

        if ($isunknown(packet)) begin

            record_invalid("Unknown retirement fields");

            return;

        end

        instruction_name =
            decode_instruction(packet.instr);

        if (instruction_name == "UNKNOWN") begin

            record_invalid(
                $sformatf(
                    "Unknown instruction PC=%08h Instr=%08h",
                    packet.pc,
                    packet.instr
                )
            );

            return;

        end

        opcode = packet.instr[6:0];

        // Check memory event consistency

        if (packet.mem_read !== (opcode == 7'h03)) begin

            record_invalid("Load event mismatch");

            return;

        end

        if (packet.mem_write !== (opcode == 7'h23)) begin

            record_invalid("Store event mismatch");

            return;

        end

        instruction_hits[instruction_name]++;

        case (opcode)

            7'h63: begin

                // Stage 7C random branches use offset +8.

                if (packet.next_pc == packet.pc + 32'd8) begin

                    branch_taken++;

                    execution_event_cg.sample(0);

                end
                else if (packet.next_pc == packet.pc + 32'd4) begin

                    branch_not_taken++;

                    execution_event_cg.sample(1);

                end
                else begin

                    record_invalid(
                        "Unexpected random branch target"
                    );

                end

            end

            7'h03: begin

                loads++;

                execution_event_cg.sample(2);

            end

            7'h23: begin

                stores++;

                execution_event_cg.sample(3);

            end

            7'h6f, 7'h67: begin

                jumps++;

                execution_event_cg.sample(4);

            end

            default: begin

                execution_event_cg.sample(5);

            end

        endcase

    endfunction


    function int unsigned get_unique_count();

        int unsigned count;

        count = 0;

        foreach (instruction_names[i]) begin

            if (instruction_hits[instruction_names[i]] > 0)
                count++;

        end

        return count;

    endfunction


    function int unsigned get_instruction_total();

        int unsigned count;

        count = 0;

        foreach (instruction_names[i])
            count += instruction_hits[instruction_names[i]];

        return count;

    endfunction


    function real get_instruction_coverage();

        return 100.0 * get_unique_count() / 37.0;

    endfunction


    virtual function void report_phase(uvm_phase phase);

        super.report_phase(phase);

        `uvm_info(
            "EXECUTION_SUMMARY",
            $sformatf(
                "Samples=%0d Invalid=%0d Instructions=%0d/37 Taken=%0d Not_Taken=%0d Loads=%0d Stores=%0d Jumps=%0d",
                total_samples,
                invalid_samples,
                get_unique_count(),
                branch_taken,
                branch_not_taken,
                loads,
                stores,
                jumps
            ),
            UVM_NONE
        )

        foreach (instruction_names[i]) begin

            `uvm_info(
                "INSTRUCTION_DISTRIBUTION",
                $sformatf(
                    "%s = %0d",
                    instruction_names[i],
                    instruction_hits[instruction_names[i]]
                ),
                UVM_LOW
            )

        end

    endfunction

endclass

`endif
