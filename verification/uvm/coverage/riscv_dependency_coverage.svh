`ifndef RISCV_DEPENDENCY_COVERAGE_SVH
`define RISCV_DEPENDENCY_COVERAGE_SVH

typedef enum int {
    DEP_ALU,
    DEP_LOAD,
    DEP_STORE,
    DEP_BRANCH,
    DEP_UPPER,
    DEP_JUMP,
    DEP_UNKNOWN
} riscv_dependency_kind_e;

class riscv_dependency_coverage extends uvm_object;

    `uvm_object_utils(riscv_dependency_coverage)

    localparam int TARGET_BINS = 18;

    bit writer_valid[32];
    bit reader_valid[32];

    longint unsigned last_writer[32];
    longint unsigned last_reader[32];

    riscv_dependency_kind_e writer_kind[32];

    int unsigned total_samples = 0;
    int unsigned invalid_samples = 0;
    int unsigned raw_dependencies = 0;
    int unsigned raw_instructions = 0;
    int unsigned immediate_raw = 0;
    int unsigned load_use_dependencies = 0;
    int unsigned waw_dependencies = 0;
    int unsigned war_dependencies = 0;
    int unsigned zero_source_uses = 0;
    int unsigned zero_write_attempts = 0;

    int unsigned distance_hits[4];
    int unsigned source_hits[3];
    int unsigned relationship_hits[7];

    bit epoch_initialized = 0;
    int unsigned reset_epoch;
    longint unsigned expected_order;

    covergroup raw_distance_cg
        with function sample(int distance);

        option.per_instance = 1;

        cp_distance: coverpoint distance {
            bins adjacent = {1};
            bins distance_two = {2};
            bins distance_three = {3};
            bins distant = {4};
            illegal_bins invalid = default;
        }

    endgroup

    covergroup source_cg
        with function sample(int source_mask);

        option.per_instance = 1;

        cp_source: coverpoint source_mask {
            bins rs1_only = {1};
            bins rs2_only = {2};
            bins both_sources = {3};
        }

    endgroup

    covergroup relationship_cg
        with function sample(int relationship);

        option.per_instance = 1;

        cp_relationship: coverpoint relationship {
            bins alu_to_alu = {0};
            bins alu_to_load = {1};
            bins alu_to_store = {2};
            bins alu_to_branch = {3};
            bins load_to_alu = {4};
            bins load_to_store = {5};
            bins load_to_branch = {6};
        }

    endgroup

    function new(
        string name = "riscv_dependency_coverage"
    );
        super.new(name);

        raw_distance_cg = new();
        source_cg = new();
        relationship_cg = new();

        clear_history();
    endfunction

    function void clear_history();

        foreach (writer_valid[r]) begin
            writer_valid[r] = 0;
            reader_valid[r] = 0;
            last_writer[r] = 0;
            last_reader[r] = 0;
            writer_kind[r] = DEP_UNKNOWN;
        end

        expected_order = 0;

    endfunction

    function void report_invalid(string message);

        invalid_samples++;

        `uvm_error("DEPENDENCY", message)

    endfunction

    function riscv_dependency_kind_e decode_kind(
        logic [31:0] instr
    );

        case (instr[6:0])

            7'b0110011,
            7'b0010011: return DEP_ALU;

            7'b0000011: return DEP_LOAD;
            7'b0100011: return DEP_STORE;
            7'b1100011: return DEP_BRANCH;

            7'b0110111,
            7'b0010111: return DEP_UPPER;

            7'b1101111,
            7'b1100111: return DEP_JUMP;

            default: return DEP_UNKNOWN;

        endcase

    endfunction

    function bit uses_rs1(logic [31:0] instr);

        return instr[6:0] inside {
            7'b0110011,
            7'b0010011,
            7'b0000011,
            7'b0100011,
            7'b1100011,
            7'b1100111
        };

    endfunction

    function bit uses_rs2(logic [31:0] instr);

        return instr[6:0] inside {
            7'b0110011,
            7'b0100011,
            7'b1100011
        };

    endfunction

    function bit writes_rd(logic [31:0] instr);

        return instr[6:0] inside {
            7'b0110011,
            7'b0010011,
            7'b0000011,
            7'b0110111,
            7'b0010111,
            7'b1101111,
            7'b1100111
        };

    endfunction

    function int get_relationship(
        riscv_dependency_kind_e producer,
        riscv_dependency_kind_e consumer
    );

        if (producer == DEP_ALU) begin

            case (consumer)
                DEP_ALU:    return 0;
                DEP_LOAD:   return 1;
                DEP_STORE:  return 2;
                DEP_BRANCH: return 3;
                default:    return -1;
            endcase

        end

        if (producer == DEP_LOAD) begin

            case (consumer)
                DEP_ALU:    return 4;
                DEP_STORE:  return 5;
                DEP_BRANCH: return 6;
                default:    return -1;
            endcase

        end

        return -1;

    endfunction

    function bit sample_raw(
        logic [4:0] source_reg,
        longint unsigned order,
        riscv_dependency_kind_e consumer
    );

        longint unsigned distance;
        int distance_bin;
        int relationship;

        if (source_reg == 0) begin
            zero_source_uses++;
            return 0;
        end

        if (!writer_valid[source_reg])
            return 0;

        if (order <= last_writer[source_reg]) begin
            report_invalid("Invalid RAW distance");
            return 0;
        end

        distance = order - last_writer[source_reg];

        raw_dependencies++;

        distance_bin =
            (distance >= 4) ? 4 : int'(distance);

        distance_hits[distance_bin-1]++;

        raw_distance_cg.sample(distance_bin);

        if (distance == 1) begin

            immediate_raw++;

            if (writer_kind[source_reg] == DEP_LOAD)
                load_use_dependencies++;

        end

        relationship = get_relationship(
            writer_kind[source_reg],
            consumer
        );

        if (relationship >= 0) begin

            relationship_hits[relationship]++;

            relationship_cg.sample(relationship);

        end

        return 1;

    endfunction

    function void sample_packet(
        riscv_retire_item item
    );

        rv32i_retire_t packet;
        riscv_dependency_kind_e kind;

        logic [4:0] rs1;
        logic [4:0] rs2;
        logic [4:0] rd;

        bit read_rs1;
        bit read_rs2;
        bit write_rd;

        bit dep_rs1;
        bit dep_rs2;

        int source_mask;

        if (item == null) begin
            report_invalid("Null retirement item");
            return;
        end

        packet = item.to_packet();

        if (packet.valid !== 1'b1)
            return;

        total_samples++;

        if ($isunknown(packet)) begin
            report_invalid("Unknown retirement fields");
            return;
        end

        if (!epoch_initialized ||
            reset_epoch != item.reset_epoch) begin

            clear_history();

            reset_epoch = item.reset_epoch;
            epoch_initialized = 1;

        end

        if (packet.order != expected_order) begin
            report_invalid("Retirement order discontinuity");
            return;
        end

        expected_order++;

        kind = decode_kind(packet.instr);

        if (kind == DEP_UNKNOWN) begin
            report_invalid("Unknown instruction category");
            return;
        end

        rs1 = packet.instr[19:15];
        rs2 = packet.instr[24:20];
        rd  = packet.instr[11:7];

        read_rs1 = uses_rs1(packet.instr);
        read_rs2 = uses_rs2(packet.instr);
        write_rd = writes_rd(packet.instr);

        if (packet.reg_write !==
            (write_rd && rd != 0)) begin

            report_invalid("Incorrect register write flag");
            return;

        end

        if (packet.reg_write && packet.rd != rd) begin
            report_invalid("Incorrect destination register");
            return;
        end

        dep_rs1 = 0;
        dep_rs2 = 0;

        if (read_rs1)
            dep_rs1 = sample_raw(
                rs1, packet.order, kind
            );

        if (read_rs2)
            dep_rs2 = sample_raw(
                rs2, packet.order, kind
            );

        source_mask =
            int'(dep_rs1) + 2 * int'(dep_rs2);

        if (source_mask != 0) begin

            raw_instructions++;

            source_hits[source_mask-1]++;

            source_cg.sample(source_mask);

        end

        if (write_rd && rd == 0)
            zero_write_attempts++;

        if (packet.reg_write && rd != 0) begin

            if (writer_valid[rd] &&
                packet.order-last_writer[rd] == 1)
                waw_dependencies++;

            if (reader_valid[rd] &&
                packet.order-last_reader[rd] == 1)
                war_dependencies++;

        end

        if (read_rs1 && rs1 != 0) begin
            reader_valid[rs1] = 1;
            last_reader[rs1] = packet.order;
        end

        if (read_rs2 && rs2 != 0) begin
            reader_valid[rs2] = 1;
            last_reader[rs2] = packet.order;
        end

        if (packet.reg_write && rd != 0) begin
            writer_valid[rd] = 1;
            last_writer[rd] = packet.order;
            writer_kind[rd] = kind;
        end

    endfunction

    function int get_covered_bins();

        int covered = 0;

        foreach (distance_hits[i])
            if (distance_hits[i] > 0)
                covered++;

        foreach (source_hits[i])
            if (source_hits[i] > 0)
                covered++;

        foreach (relationship_hits[i])
            if (relationship_hits[i] > 0)
                covered++;

        if (waw_dependencies > 0)
            covered++;

        if (war_dependencies > 0)
            covered++;

        if (zero_source_uses > 0)
            covered++;

        if (zero_write_attempts > 0)
            covered++;

        return covered;

    endfunction

    function real get_coverage();

        return 100.0 *
            get_covered_bins() / TARGET_BINS;

    endfunction

    function bit coverage_complete();

        return (
            get_covered_bins() == TARGET_BINS &&
            invalid_samples == 0 &&
            load_use_dependencies > 0
        );

    endfunction

    function void print_summary();

        `uvm_info(
            "DEPENDENCY_SUMMARY",
            $sformatf(
                "Samples=%0d Invalid=%0d RAW=%0d RAW_Instructions=%0d Immediate_RAW=%0d Load_Use=%0d WAW=%0d WAR=%0d Zero_Read=%0d Zero_Write=%0d Coverage=%0.2f%%",
                total_samples,
                invalid_samples,
                raw_dependencies,
                raw_instructions,
                immediate_raw,
                load_use_dependencies,
                waw_dependencies,
                war_dependencies,
                zero_source_uses,
                zero_write_attempts,
                get_coverage()
            ),
            UVM_LOW
        )

        foreach (distance_hits[i])
            `uvm_info(
                "RAW_DISTANCE_BIN",
                $sformatf(
                    "Bin=%0d Hits=%0d",
                    i, distance_hits[i]
                ),
                UVM_LOW
            )

        foreach (source_hits[i])
            `uvm_info(
                "SOURCE_DEPENDENCY_BIN",
                $sformatf(
                    "Bin=%0d Hits=%0d",
                    i, source_hits[i]
                ),
                UVM_LOW
            )

        foreach (relationship_hits[i])
            `uvm_info(
                "RELATIONSHIP_BIN",
                $sformatf(
                    "Bin=%0d Hits=%0d",
                    i, relationship_hits[i]
                ),
                UVM_LOW
            )

        if (coverage_complete())
            `uvm_info(
                "DEPENDENCY_COVERAGE",
                "DEPENDENCY COVERAGE COMPLETE",
                UVM_LOW
            )

    endfunction

endclass

`endif
