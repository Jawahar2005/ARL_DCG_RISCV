`ifndef RISCV_MEMORY_CROSS_COVERAGE_SVH
`define RISCV_MEMORY_CROSS_COVERAGE_SVH

typedef enum int {
    MEM_LB,
    MEM_LBU,
    MEM_LH,
    MEM_LHU,
    MEM_LW,
    MEM_SB,
    MEM_SH,
    MEM_SW,
    MEM_UNKNOWN
} riscv_mem_kind_e;


class riscv_memory_cross_coverage extends uvm_object;

    `uvm_object_utils(riscv_memory_cross_coverage)

    localparam int LEGAL_CROSS_BINS = 20;

    int unsigned total_samples = 0;

    int unsigned valid_samples = 0;

    int unsigned invalid_samples = 0;

    int unsigned load_samples = 0;

    int unsigned store_samples = 0;

    int unsigned instruction_hits[8];

    int unsigned mask_hits[16];

    int unsigned cross_hits[8][16];


    // =========================================
    // Functional coverage group
    // =========================================

    covergroup memory_cross_cg with function sample(
        riscv_mem_kind_e kind,
        logic [3:0] mask
    );

        option.per_instance = 1;

        cp_instruction: coverpoint kind {

            bins lb  = {MEM_LB};
            bins lbu = {MEM_LBU};
            bins lh  = {MEM_LH};
            bins lhu = {MEM_LHU};
            bins lw  = {MEM_LW};
            bins sb  = {MEM_SB};
            bins sh  = {MEM_SH};
            bins sw  = {MEM_SW};

            illegal_bins unknown = default;

        }

        cp_mask: coverpoint mask {

            bins byte0 = {4'b0001};
            bins byte1 = {4'b0010};
            bins byte2 = {4'b0100};
            bins byte3 = {4'b1000};

            bins half0 = {4'b0011};
            bins half1 = {4'b1100};

            bins word0 = {4'b1111};

            illegal_bins invalid = default;

        }


        instruction_mask_cross:
            cross cp_instruction, cp_mask {

            // Byte instructions cannot use
            // halfword or word masks.

            ignore_bins byte_invalid =

                binsof(cp_instruction) intersect {
                    MEM_LB,
                    MEM_LBU,
                    MEM_SB
                }

                &&

                binsof(cp_mask) intersect {
                    4'b0011,
                    4'b1100,
                    4'b1111
                };


            // Halfword instructions cannot use
            // byte or word masks.

            ignore_bins half_invalid =

                binsof(cp_instruction) intersect {
                    MEM_LH,
                    MEM_LHU,
                    MEM_SH
                }

                &&

                binsof(cp_mask) intersect {
                    4'b0001,
                    4'b0010,
                    4'b0100,
                    4'b1000,
                    4'b1111
                };


            // Word instructions require
            // all four byte lanes.

            ignore_bins word_invalid =

                binsof(cp_instruction) intersect {
                    MEM_LW,
                    MEM_SW
                }

                &&

                binsof(cp_mask) intersect {
                    4'b0001,
                    4'b0010,
                    4'b0100,
                    4'b1000,
                    4'b0011,
                    4'b1100
                };

        }

    endgroup


    function new(
        string name = "riscv_memory_cross_coverage"
    );

        super.new(name);

        memory_cross_cg = new();

    endfunction


    // =========================================
    // Independent memory instruction decoder
    // =========================================

    function riscv_mem_kind_e decode_memory(
        logic [31:0] instr
    );

        case (instr[6:0])

            7'b0000011: begin

                case (instr[14:12])

                    3'b000: return MEM_LB;
                    3'b100: return MEM_LBU;
                    3'b001: return MEM_LH;
                    3'b101: return MEM_LHU;
                    3'b010: return MEM_LW;

                    default:
                        return MEM_UNKNOWN;

                endcase

            end


            7'b0100011: begin

                case (instr[14:12])

                    3'b000: return MEM_SB;
                    3'b001: return MEM_SH;
                    3'b010: return MEM_SW;

                    default:
                        return MEM_UNKNOWN;

                endcase

            end


            default:
                return MEM_UNKNOWN;

        endcase

    endfunction


    // =========================================
    // Legal instruction-mask combinations
    // =========================================

    function bit is_legal_mask(
        riscv_mem_kind_e kind,
        logic [3:0] mask
    );

        if ($isunknown(mask))
            return 0;

        case (kind)

            MEM_LB,
            MEM_LBU,
            MEM_SB:

                return mask inside {
                    4'b0001,
                    4'b0010,
                    4'b0100,
                    4'b1000
                };


            MEM_LH,
            MEM_LHU,
            MEM_SH:

                return mask inside {
                    4'b0011,
                    4'b1100
                };


            MEM_LW,
            MEM_SW:

                return mask == 4'b1111;


            default:
                return 0;

        endcase

    endfunction


    // =========================================
    // Error reporting
    // =========================================

    function void report_invalid(
        string message
    );

        invalid_samples++;

        `uvm_error(
            "MEM_CROSS_INVALID",
            message
        )

    endfunction


    // =========================================
    // Retirement packet sampling
    // =========================================

    function void sample_packet(
        riscv_retire_item item
    );

        rv32i_retire_t packet;

        riscv_mem_kind_e kind;

        logic [3:0] mask;

        bit expected_load;

        bit expected_store;

        bit memory_opcode;


        if (item == null) begin

            report_invalid(
                "Null retirement packet"
            );

            return;

        end


        packet = item.to_packet();


        if (packet.valid !== 1'b1)
            return;


        memory_opcode =
            (packet.instr[6:0] == 7'b0000011) ||
            (packet.instr[6:0] == 7'b0100011);


        // Ignore ordinary non-memory instructions.

        if (!memory_opcode &&
            packet.mem_read === 1'b0 &&
            packet.mem_write === 1'b0)

            return;


        total_samples++;


        if ($isunknown({
            packet.instr,
            packet.mem_read,
            packet.mem_write,
            packet.mem_addr,
            packet.mem_rmask,
            packet.mem_wmask
        })) begin

            report_invalid(
                "Unknown memory retirement fields"
            );

            return;

        end


        kind = decode_memory(packet.instr);


        if (kind == MEM_UNKNOWN) begin

            report_invalid(
                $sformatf(
                    "Unknown memory instruction: %08h",
                    packet.instr
                )
            );

            return;

        end


        expected_load = kind inside {
            MEM_LB,
            MEM_LBU,
            MEM_LH,
            MEM_LHU,
            MEM_LW
        };


        expected_store = kind inside {
            MEM_SB,
            MEM_SH,
            MEM_SW
        };


        // Verify memory operation flags.

        if (packet.mem_read !== expected_load ||
            packet.mem_write !== expected_store) begin

            report_invalid(
                $sformatf(
                    "Incorrect memory flags PC=%08h",
                    packet.pc
                )
            );

            return;

        end


        if (expected_load) begin

            mask = packet.mem_rmask;

            if (packet.mem_wmask !== 4'b0000) begin

                report_invalid(
                    "Load has nonzero write mask"
                );

                return;

            end

        end

        else begin

            mask = packet.mem_wmask;

            if (packet.mem_rmask !== 4'b0000) begin

                report_invalid(
                    "Store has nonzero read mask"
                );

                return;

            end

        end


        // Verify legal instruction-mask pair.

        if (!is_legal_mask(kind, mask)) begin

            report_invalid(
                $sformatf(
                    "Illegal combination PC=%08h Kind=%s Mask=%04b",
                    packet.pc,
                    kind.name(),
                    mask
                )
            );

            return;

        end


        // Our retirement interface reports
        // the aligned memory word address.

        if (packet.mem_addr[1:0] != 2'b00) begin

            report_invalid(
                $sformatf(
                    "Unaligned retirement memory address: %08h",
                    packet.mem_addr
                )
            );

            return;

        end


        // Record valid coverage.

        valid_samples++;

        if (expected_load)
            load_samples++;
        else
            store_samples++;


        instruction_hits[int'(kind)]++;

        mask_hits[int'(mask)]++;

        cross_hits[int'(kind)][int'(mask)]++;


        memory_cross_cg.sample(kind, mask);

    endfunction


    // =========================================
    // Coverage statistics
    // =========================================

    function int unsigned get_instruction_count();

        int unsigned count = 0;

        for (int i = 0; i < 8; i++)

            if (instruction_hits[i] > 0)
                count++;

        return count;

    endfunction


    function int unsigned get_mask_count();

        int unsigned count = 0;

        for (int i = 0; i < 16; i++)

            if (mask_hits[i] > 0)
                count++;

        return count;

    endfunction


    function int unsigned get_covered_cross_bins();

        int unsigned count = 0;

        for (int i = 0; i < 8; i++)

            for (int m = 0; m < 16; m++)

                if (is_legal_mask(
                    riscv_mem_kind_e'(i),
                    m[3:0]
                ) && cross_hits[i][m] > 0)

                    count++;

        return count;

    endfunction


    function real get_cross_coverage();

        return 100.0 *
            get_covered_cross_bins() /
            LEGAL_CROSS_BINS;

    endfunction


    function bit coverage_complete();

        return
            get_instruction_count() == 8 &&
            get_mask_count() == 7 &&
            get_covered_cross_bins() == 20 &&
            invalid_samples == 0;

    endfunction


    // =========================================
    // Detailed coverage reporting
    // =========================================

    function void print_summary();

        riscv_mem_kind_e kind;


        $display("====================================");

        $display(" MEMORY CROSS COVERAGE SUMMARY");

        $display("====================================");

        $display("Total memory samples : %0d",
            total_samples);

        $display("Valid samples        : %0d",
            valid_samples);

        $display("Invalid samples      : %0d",
            invalid_samples);

        $display("Load samples         : %0d",
            load_samples);

        $display("Store samples        : %0d",
            store_samples);

        $display("Memory instructions  : %0d/8",
            get_instruction_count());

        $display("Access masks         : %0d/7",
            get_mask_count());

        $display("Legal cross bins     : %0d/20",
            get_covered_cross_bins());

        $display("Cross coverage       : %0.2f%%",
            get_cross_coverage());

        $display("Covergroup coverage  : %0.2f%%",
            memory_cross_cg.get_inst_coverage());


        for (int i = 0; i < 8; i++) begin

            kind = riscv_mem_kind_e'(i);

            for (int m = 0; m < 16; m++) begin

                if (is_legal_mask(kind, m[3:0]))

                    $display(
                        "MEM_BIN Kind=%s Mask=%04b Hits=%0d",
                        kind.name(),
                        m[3:0],
                        cross_hits[i][m]
                    );

            end

        end


        if (coverage_complete())

            $display(
                "MEMORY CROSS COVERAGE COMPLETE"
            );

        else

            $display(
                "MEMORY CROSS COVERAGE INCOMPLETE"
            );

    endfunction

endclass

`endif
