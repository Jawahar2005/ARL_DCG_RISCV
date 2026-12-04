`ifndef RISCV_GENERIC_SCOREBOARD_SVH
`define RISCV_GENERIC_SCOREBOARD_SVH

class riscv_generic_scoreboard extends riscv_scoreboard;

    `uvm_component_utils(riscv_generic_scoreboard)

    riscv_scoreboard_config scb_cfg;


    function new(
        string name,
        uvm_component parent
    );

        super.new(name, parent);

    endfunction


    virtual function void build_phase(
        uvm_phase phase
    );

        if (!uvm_config_db#(
            riscv_scoreboard_config
        )::get(this, "", "scb_cfg", scb_cfg))

            `uvm_fatal(
                "GEN_SCB_CFG",
                "Scoreboard configuration missing"
            )

        if (scb_cfg == null)

            `uvm_fatal(
                "GEN_SCB_CFG",
                "Null scoreboard configuration"
            )

        if (!scb_cfg.is_valid())

            `uvm_fatal(
                "GEN_SCB_CFG",
                "Invalid scoreboard configuration"
            )


        uvm_config_db#(string)::set(
            this,
            "",
            "program_file",
            scb_cfg.program_file
        );

        super.build_phase(phase);


        `uvm_info(
            "GEN_SCB_INIT",
            scb_cfg.convert2string(),
            UVM_MEDIUM
        )

    endfunction


    virtual function void write(
        riscv_retire_item item
    );

        rv32i_retire_t expected;
        rv32i_retire_t actual;

        int unsigned failures_before;


        if (item == null) begin

            `uvm_fatal(
                "GEN_SCB",
                "Null retirement packet"
            )

            return;

        end


        if (!epoch_initialized ||
            reset_epoch != item.reset_epoch) begin

            if (epoch_initialized) begin

                `uvm_fatal(
                    "GEN_SCB_RESET",
                    "Multiple reset epochs are not supported by this test"
                )

                return;

            end

            reset_epoch = item.reset_epoch;

            epoch_initialized = 1;

            model.reset(32'h00000000);

            completed = 0;

        end


        actual = item.to_packet();

        expected = model.step();

        packet_count++;

        failures_before = field_failed;


        // Compare all 15 architectural fields.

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


        // Reject retirement beyond the expected
        // completion point.

        if (packet_count >
            scb_cfg.expected_retirements)

            `uvm_error(
                "GEN_SCB_EXTRA",
                "Unexpected retirement after completion"
            )


        // Configurable completion detection.

        if (expected.valid &&
            expected.pc == scb_cfg.completion_pc &&
            expected.reg_write &&
            expected.rd == scb_cfg.completion_rd &&
            expected.rd_data ==
                scb_cfg.completion_value &&
            packet_count ==
                scb_cfg.expected_retirements &&
            field_failed == 0) begin

            completed = 1;

            `uvm_info(
                "GEN_SCB_COMPLETE",
                $sformatf(
                    "Program completed: packets=%0d PC=%08h",
                    packet_count,
                    expected.pc
                ),
                UVM_NONE
            )

        end

    endfunction


    virtual function bit final_state_ok();

        if (!completed)
            return 0;

        if (model.faulted)
            return 0;

        if (packet_count !=
            scb_cfg.expected_retirements)
            return 0;

        if (matched_packets !=
            scb_cfg.expected_retirements)
            return 0;

        if (mismatched_packets != 0)
            return 0;

        if (field_checks !=
            scb_cfg.expected_retirements * 15)
            return 0;

        if (field_passed != field_checks)
            return 0;

        if (field_failed != 0)
            return 0;

        if (model.retired_count !=
            scb_cfg.expected_retirements)
            return 0;

        if (model.pc !==
            scb_cfg.expected_final_pc)
            return 0;

        if (model.read_reg(5'd0) !== 32'd0)
            return 0;

        if (model.read_reg(
            scb_cfg.completion_rd
        ) !== scb_cfg.completion_value)
            return 0;

        return 1;

    endfunction

endclass

`endif
