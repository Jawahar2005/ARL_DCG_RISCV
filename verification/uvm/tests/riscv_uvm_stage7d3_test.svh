`ifndef RISCV_UVM_STAGE7D3_TEST_SVH
`define RISCV_UVM_STAGE7D3_TEST_SVH

class riscv_uvm_stage7d3_test
    extends riscv_uvm_stage7d2_test;

    `uvm_component_utils(
        riscv_uvm_stage7d3_test
    )

    riscv_power_protocol_subscriber protocol;


    function new(
        string name = "riscv_uvm_stage7d3_test",
        uvm_component parent = null
    );

        super.new(name, parent);

    endfunction


    // =====================================
    // Build phase
    // =====================================

    virtual function void build_phase(
        uvm_phase phase
    );

        super.build_phase(phase);


        protocol =
            riscv_power_protocol_subscriber::
            type_id::create("protocol", this);

    endfunction


    // =====================================
    // Connect phase
    // =====================================

    virtual function void connect_phase(
        uvm_phase phase
    );

        super.connect_phase(phase);


        env.agent.power_ap.connect(
            protocol.analysis_export
        );

    endfunction


    // =====================================
    // Run phase
    // =====================================

    virtual task run_phase(
        uvm_phase phase
    );

        phase.raise_objection(this);


        // Execute all Stage 7D.2 checks.

        super.run_phase(phase);


        // =================================
        // Additional protocol checks: 12
        // =================================

        check_result(
            protocol.total_samples > 0,
            "No power protocol samples"
        );

        check_result(
            protocol.failed == 0,
            "Power protocol violations detected"
        );

        check_result(
            protocol.stable_halt_samples > 0,
            "No stable HALT samples"
        );

        check_result(
            protocol.stable_bypass_samples > 0,
            "No stable BYPASS samples"
        );

        check_result(
            protocol.run_samples > 0,
            "No stable RUN samples"
        );

        check_result(
            protocol.total_samples ==
            env.agent.power_monitor.packet_count,
            "Protocol subscriber sample mismatch"
        );

        check_result(
            protocol.total_samples ==
            protocol.stable_halt_samples +
            protocol.stable_bypass_samples +
            protocol.run_samples +
            protocol.skipped_samples,
            "Protocol sample accounting mismatch"
        );

        check_result(
            protocol.halt_possible_edges ==
            4 * protocol.stable_halt_samples,
            "HALT possible edge mismatch"
        );

        check_result(
            protocol.halt_possible_edges ==
            protocol.halt_actual_edges +
            protocol.halt_suppressed_edges,
            "HALT edge accounting mismatch"
        );

        check_result(
            protocol.get_halt_suppression() ==
            ((vif.active_power_mode == 0)
                ? 0.0 : 100.0),
            "Incorrect HALT clock suppression"
        );

        check_result(
            protocol.bypass_possible_edges ==
            4 * protocol.stable_bypass_samples,
            "BYPASS possible edge mismatch"
        );

        check_result(
            protocol.get_bypass_delivery() ==
            100.0,
            "Incomplete bypass clock delivery"
        );


        write_protocol_results();


        if (
            failed != 0 ||
            protocol.failed != 0 ||
            env.scoreboard.field_failed != 0
        )

            `uvm_fatal(
                "STAGE7D3",
                "UVM STAGE 7D.3 VERIFICATION FAILED"
            )


        `uvm_info(
            "STAGE7D3",
            "UVM STAGE 7D.3 VERIFICATION PASSED",
            UVM_LOW
        )


        phase.drop_objection(this);

    endtask


    // =====================================
    // Save protocol verification results
    // =====================================

    function void write_protocol_results();

        int fd;

        fd = $fopen(
            $sformatf(
                "../reports/uvm/results/uvm_stage7d3_D%0d.csv",
                vif.active_power_mode
            ),
            "w"
        );


        if (fd == 0)

            `uvm_fatal(
                "STAGE7D3",
                "Cannot create results CSV"
            )


        $fdisplay(fd, "Metric,Value");

        $fdisplay(fd, "Power_Mode,%0d",
            vif.active_power_mode);

        $fdisplay(fd, "Seed,%0d", seed);

        $fdisplay(fd, "Power_Samples,%0d",
            protocol.total_samples);

        $fdisplay(fd, "Stable_Halt_Samples,%0d",
            protocol.stable_halt_samples);

        $fdisplay(fd, "Stable_Bypass_Samples,%0d",
            protocol.stable_bypass_samples);

        $fdisplay(fd, "Run_Samples,%0d",
            protocol.run_samples);

        $fdisplay(fd, "Skipped_Samples,%0d",
            protocol.skipped_samples);

        $fdisplay(fd, "Halt_Possible_Edges,%0d",
            protocol.halt_possible_edges);

        $fdisplay(fd, "Halt_Actual_Edges,%0d",
            protocol.halt_actual_edges);

        $fdisplay(fd, "Halt_Suppressed_Edges,%0d",
            protocol.halt_suppressed_edges);

        $fdisplay(fd, "Halt_Suppression,%0.4f",
            protocol.get_halt_suppression());

        $fdisplay(fd, "Bypass_Possible_Edges,%0d",
            protocol.bypass_possible_edges);

        $fdisplay(fd, "Bypass_Actual_Edges,%0d",
            protocol.bypass_actual_edges);

        $fdisplay(fd, "Bypass_Delivery,%0.4f",
            protocol.get_bypass_delivery());

        $fdisplay(fd, "Retirement_Packets,%0d",
            env.scoreboard.packet_count);

        $fdisplay(fd, "Matched_Packets,%0d",
            env.scoreboard.matched_packets);

        $fdisplay(fd, "Mismatched_Packets,%0d",
            env.scoreboard.mismatched_packets);

        $fdisplay(fd, "Field_Checks,%0d",
            env.scoreboard.field_checks);

        $fdisplay(fd, "Field_Passed,%0d",
            env.scoreboard.field_passed);

        $fdisplay(fd, "Field_Failed,%0d",
            env.scoreboard.field_failed);

        $fdisplay(fd, "Protocol_Checks,%0d",
            protocol.passed + protocol.failed);

        $fdisplay(fd, "Protocol_Passed,%0d",
            protocol.passed);

        $fdisplay(fd, "Protocol_Failed,%0d",
            protocol.failed);

        $fdisplay(fd, "Explicit_Checks,%0d",
            passed + failed);

        $fdisplay(fd, "Total_Checks,%0d",
            passed + failed +
            protocol.passed + protocol.failed +
            env.scoreboard.field_checks);

        $fdisplay(fd, "Passed,%0d",
            passed +
            protocol.passed +
            env.scoreboard.field_passed);

        $fdisplay(fd, "Failed,%0d",
            failed +
            protocol.failed +
            env.scoreboard.field_failed);


        $fclose(fd);

    endfunction

endclass

`endif
