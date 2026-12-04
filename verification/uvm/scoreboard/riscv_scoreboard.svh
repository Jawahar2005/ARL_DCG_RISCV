`ifndef RISCV_SCOREBOARD_SVH
`define RISCV_SCOREBOARD_SVH

class riscv_scoreboard extends uvm_scoreboard;

    `uvm_component_utils(riscv_scoreboard)

    uvm_analysis_imp #(
        riscv_retire_item,
        riscv_scoreboard
    ) retire_imp;

    rv32i_reference_model model;

    string program_file;

    int unsigned packet_count = 0;
    int unsigned matched_packets = 0;
    int unsigned mismatched_packets = 0;

    int unsigned field_checks = 0;
    int unsigned field_passed = 0;
    int unsigned field_failed = 0;

    int unsigned reset_epoch = 0;

    bit epoch_initialized = 0;
    bit completed = 0;

    function new(
        string name,
        uvm_component parent
    );

        super.new(name, parent);

        retire_imp = new("retire_imp", this);

    endfunction

    virtual function void build_phase(
        uvm_phase phase
    );

        super.build_phase(phase);

        if (!uvm_config_db#(string)::get(
            this, "", "program_file", program_file
        ))
            program_file =
                "../programs/hex/rv32i_full_test.hex";

        model = new();

        model.load_program(program_file);

        model.reset(32'h00000000);

        `uvm_info(
            "SCB_INIT",
            $sformatf(
                "Reference program loaded: %s",
                program_file
            ),
            UVM_MEDIUM
        )

    endfunction

    function void compare_field(
        string field_name,
        logic [63:0] expected,
        logic [63:0] actual,
        logic [31:0] instruction_pc,
        logic [63:0] instruction_order
    );

        field_checks++;

        if (!$isunknown(expected) &&
            !$isunknown(actual) &&
            expected === actual) begin

            field_passed++;

        end
        else begin

            field_failed++;

            `uvm_error(
                "SCB_MISMATCH",
                $sformatf(
                    "Order=%0d PC=%08h Field=%s Expected=%016h Actual=%016h",
                    instruction_order,
                    instruction_pc,
                    field_name,
                    expected,
                    actual
                )
            )

        end

    endfunction

    virtual function void write(
        riscv_retire_item item
    );

        rv32i_retire_t expected;
        rv32i_retire_t actual;

        int unsigned failures_before;

        if (item == null) begin

            `uvm_fatal(
                "SCB_NULL",
                "Null retirement transaction"
            )

            return;

        end

        // Synchronize the reference model
        // with the observed reset epoch.

        if (!epoch_initialized ||
            item.reset_epoch != reset_epoch) begin

            model.reset(32'h00000000);

            reset_epoch = item.reset_epoch;

            epoch_initialized = 1;

            completed = 0;

        end

        actual = item.to_packet();

        // Execute independently using the
        // reference model's own PC and state.

        expected = model.step();

        packet_count++;

        failures_before = field_failed;

        compare_field(
            "valid",
            expected.valid,
            actual.valid,
            actual.pc,
            actual.order
        );

        compare_field(
            "order",
            expected.order,
            actual.order,
            actual.pc,
            actual.order
        );

        compare_field(
            "pc",
            expected.pc,
            actual.pc,
            actual.pc,
            actual.order
        );

        compare_field(
            "instr",
            expected.instr,
            actual.instr,
            actual.pc,
            actual.order
        );

        compare_field(
            "next_pc",
            expected.next_pc,
            actual.next_pc,
            actual.pc,
            actual.order
        );

        compare_field(
            "reg_write",
            expected.reg_write,
            actual.reg_write,
            actual.pc,
            actual.order
        );

        compare_field(
            "rd",
            expected.rd,
            actual.rd,
            actual.pc,
            actual.order
        );

        compare_field(
            "rd_data",
            expected.rd_data,
            actual.rd_data,
            actual.pc,
            actual.order
        );

        compare_field(
            "mem_read",
            expected.mem_read,
            actual.mem_read,
            actual.pc,
            actual.order
        );

        compare_field(
            "mem_write",
            expected.mem_write,
            actual.mem_write,
            actual.pc,
            actual.order
        );

        compare_field(
            "mem_addr",
            expected.mem_addr,
            actual.mem_addr,
            actual.pc,
            actual.order
        );

        compare_field(
            "mem_wdata",
            expected.mem_wdata,
            actual.mem_wdata,
            actual.pc,
            actual.order
        );

        compare_field(
            "mem_rdata",
            expected.mem_rdata,
            actual.mem_rdata,
            actual.pc,
            actual.order
        );

        compare_field(
            "mem_rmask",
            expected.mem_rmask,
            actual.mem_rmask,
            actual.pc,
            actual.order
        );

        compare_field(
            "mem_wmask",
            expected.mem_wmask,
            actual.mem_wmask,
            actual.pc,
            actual.order
        );

        if (field_failed == failures_before)
            matched_packets++;
        else
            mismatched_packets++;

        // Completion marker for the existing
        // full RV32I directed test program.

        if (expected.valid &&
            expected.pc == 32'h00000400 &&
            expected.reg_write &&
            expected.rd == 5'd31 &&
            expected.rd_data == 32'd1 &&
            field_failed == failures_before) begin

            completed = 1;

            `uvm_info(
                "SCB_COMPLETE",
                $sformatf(
                    "Program completed: packets=%0d",
                    packet_count
                ),
                UVM_MEDIUM
            )

        end

    endfunction

    virtual function bit final_state_ok();

        return (
            completed &&
            !model.faulted &&
            packet_count == 253 &&
            matched_packets == 253 &&
            mismatched_packets == 0 &&
            field_checks == 3795 &&
            field_passed == 3795 &&
            field_failed == 0 &&
            model.retired_count == 253 &&
            model.pc == 32'h00000404 &&
            model.read_reg(5'd0) == 32'd0 &&
            model.read_reg(5'd31) == 32'd1
        );

    endfunction

    virtual function void report_phase(
        uvm_phase phase
    );

        super.report_phase(phase);

        `uvm_info(
            "SCB_SUMMARY",
            $sformatf(
                "Packets=%0d Matched=%0d Mismatched=%0d Field_checks=%0d Passed=%0d Failed=%0d",
                packet_count,
                matched_packets,
                mismatched_packets,
                field_checks,
                field_passed,
                field_failed
            ),
            UVM_NONE
        )

    endfunction

endclass

`endif
