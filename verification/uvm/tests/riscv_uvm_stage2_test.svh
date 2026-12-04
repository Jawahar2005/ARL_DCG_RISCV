`ifndef RISCV_UVM_STAGE2_TEST_SVH
`define RISCV_UVM_STAGE2_TEST_SVH

class riscv_uvm_stage2_test extends uvm_test;

    `uvm_component_utils(riscv_uvm_stage2_test)

    riscv_sequencer sequencer;
    riscv_driver driver;

    virtual riscv_uvm_if vif;

    int unsigned passed = 0;
    int unsigned failed = 0;

    int unsigned sampled_cycles = 0;

    bit sampling_enabled = 0;

    logic [2:0] observed_signals[$];
    bit [2:0] expected_signals[$];

    int csv_fd;

    function new(
        string name,
        uvm_component parent
    );
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);

        super.build_phase(phase);

        if (!uvm_config_db#(virtual riscv_uvm_if)::get(
            this, "", "vif", vif
        ))
            `uvm_fatal("TEST_CFG", "Virtual interface missing")

        sequencer = riscv_sequencer::type_id::create(
            "sequencer", this
        );

        driver = riscv_driver::type_id::create(
            "driver", this
        );

        uvm_config_db#(virtual riscv_uvm_if)::set(
            this, "driver", "vif", vif
        );

    endfunction

    virtual function void connect_phase(uvm_phase phase);

        super.connect_phase(phase);

        driver.seq_item_port.connect(
            sequencer.seq_item_export
        );

    endfunction

    function void check_result(
        logic condition,
        string message
    );

        if (condition === 1'b1)
            passed++;

        else begin
            failed++;
            `uvm_error("STAGE2_CHECK", message)
        end

    endfunction

    function void append_expected(
        bit [2:0] value,
        int unsigned count
    );

        repeat (count)
            expected_signals.push_back(value);

    endfunction

    // Independent interface sampling.

    task sample_interface();

        forever begin

            @(vif.mon_cb);

            if (sampling_enabled) begin

                observed_signals.push_back({

                    vif.mon_cb.rst_n,
                    vif.mon_cb.halt_req,
                    vif.mon_cb.test_en

                });

                sampled_cycles++;

            end

        end

    endtask

    virtual task run_phase(uvm_phase phase);

        riscv_reset_sequence reset_seq;
        riscv_run_sequence run_seq;
        riscv_halt_sequence halt_seq;
        riscv_bypass_sequence bypass_seq;

        riscv_random_control_sequence random_seq;

        int unsigned expected_total_cycles;
        int unsigned compare_count;

        phase.raise_objection(this);

        `uvm_info("STAGE2",
            "Starting sequencer and driver verification",
            UVM_LOW
        )

        reset_seq =
            riscv_reset_sequence::type_id::create("reset_seq");

        run_seq =
            riscv_run_sequence::type_id::create("run_seq");

        halt_seq =
            riscv_halt_sequence::type_id::create("halt_seq");

        bypass_seq =
            riscv_bypass_sequence::type_id::create("bypass_seq");

        random_seq =
            riscv_random_control_sequence::type_id::create(
                "random_seq"
            );

        // Start independent sampling process.

        fork
            sample_interface();
        join_none

        // Begin after the first rising edge.
        // The first driven transaction starts at the next negedge.

        @(vif.mon_cb);
        #1ps;

        sampling_enabled = 1;

        // TEST 1: RESET

        reset_seq.reset_cycles = 5;

        append_expected(3'b000, 5);

        reset_seq.start(sequencer);

        check_result(
            driver.reset_transactions == 1,
            "Reset transaction completed"
        );

        // TEST 2: RUN

        run_seq.run_cycles = 20;

        append_expected(3'b100, 20);

        run_seq.start(sequencer);

        check_result(
            driver.run_transactions == 1,
            "Run transaction completed"
        );

        // TEST 3: HALT

        halt_seq.halt_cycles = 10;

        append_expected(3'b110, 10);

        halt_seq.start(sequencer);

        check_result(
            driver.halt_transactions == 1,
            "Halt transaction completed"
        );

        // TEST 4: RESUME

        run_seq.run_cycles = 15;

        append_expected(3'b100, 15);

        run_seq.start(sequencer);

        check_result(
            driver.run_transactions == 2,
            "Resume transaction completed"
        );

        // TEST 5: CLOCK BYPASS

        bypass_seq.bypass_cycles = 8;

        append_expected(3'b111, 8);

        bypass_seq.start(sequencer);

        check_result(
            driver.bypass_transactions == 1,
            "Bypass transaction completed"
        );

        // TEST 6: RESUME

        run_seq.run_cycles = 12;

        append_expected(3'b100, 12);

        run_seq.start(sequencer);

        check_result(
            driver.run_transactions == 3,
            "Second resume completed"
        );

        // TEST 7: RANDOM CONTROL TRANSACTIONS

        random_seq.num_transactions = 100;

        random_seq.start(sequencer);

        foreach (random_seq.expected_signals[i])
            expected_signals.push_back(
                random_seq.expected_signals[i]
            );

        foreach (random_seq.operation_hits[i]) begin

            check_result(
                random_seq.operation_hits[i] > 0,
                $sformatf(
                    "Random operation %0d exercised",
                    i
                )
            );

            $display(
                "Random operation %0d hits=%0d",
                i,
                random_seq.operation_hits[i]
            );

        end

        // TEST 8: FINAL HALT

        halt_seq.halt_cycles = 5;

        append_expected(3'b110, 5);

        halt_seq.start(sequencer);

        // Allow the independent sampler to finish
        // processing the final clocking-block event.

        #1ps;

        sampling_enabled = 0;

        // TRANSACTION AND CYCLE ACCOUNTING

        expected_total_cycles =
            75 + random_seq.expected_cycles;

        check_result(
            driver.transactions_driven == 107,
            "107 transactions delivered"
        );

        check_result(
            driver.total_driven_cycles ==
            expected_total_cycles,
            "Driver cycle accounting"
        );

        check_result(
            sampled_cycles == expected_total_cycles,
            "Independent sampled cycle count"
        );

        check_result(
            expected_signals.size() ==
            observed_signals.size(),
            "Expected and observed queue lengths"
        );

        check_result(
            expected_signals.size() ==
            expected_total_cycles,
            "Expected cycle accounting"
        );

        check_result(
            driver.reset_transactions ==
            1 + random_seq.operation_hits[0],
            "Reset transaction accounting"
        );

        check_result(
            driver.run_transactions ==
            3 + random_seq.operation_hits[1],
            "Run transaction accounting"
        );

        check_result(
            driver.halt_transactions ==
            2 + random_seq.operation_hits[2],
            "Halt transaction accounting"
        );

        check_result(
            driver.bypass_transactions ==
            1 + random_seq.operation_hits[3],
            "Bypass transaction accounting"
        );

        // INDEPENDENT CYCLE-BY-CYCLE COMPARISON

        compare_count = expected_signals.size();

        if (observed_signals.size() < compare_count)
            compare_count = observed_signals.size();

        for (int i = 0; i < compare_count; i++) begin

            check_result(
                !$isunknown(observed_signals[i]),
                $sformatf(
                    "Known control signals cycle=%0d",
                    i
                )
            );

            check_result(
                observed_signals[i] === expected_signals[i],
                $sformatf(
                    "Cycle=%0d expected=%03b actual=%03b",
                    i,
                    expected_signals[i],
                    observed_signals[i]
                )
            );

        end

        // Final interface state.

        check_result(
            vif.rst_n === 1'b1,
            "Final reset deasserted"
        );

        check_result(
            vif.halt_req === 1'b1,
            "Final halt asserted"
        );

        check_result(
            vif.test_en === 1'b0,
            "Final test bypass disabled"
        );

        // SAVE CSV RESULTS

        csv_fd = $fopen(
            "../reports/uvm/results/uvm_stage2_results.csv",
            "w"
        );

        if (csv_fd == 0)
            `uvm_fatal("CSV", "Cannot open results CSV")

        $fdisplay(csv_fd, "Metric,Value");

        $fdisplay(csv_fd, "Transactions,%0d",
            driver.transactions_driven);

        $fdisplay(csv_fd, "Random_Transactions,%0d",
            random_seq.num_transactions);

        $fdisplay(csv_fd, "Random_Cycles,%0d",
            random_seq.expected_cycles);

        $fdisplay(csv_fd, "Expected_Cycles,%0d",
            expected_total_cycles);

        $fdisplay(csv_fd, "Sampled_Cycles,%0d",
            sampled_cycles);

        foreach (random_seq.operation_hits[i])
            $fdisplay(csv_fd, "Operation_%0d_Hits,%0d",
                i, random_seq.operation_hits[i]);

        $fdisplay(csv_fd, "Total_Checks,%0d",
            passed + failed);

        $fdisplay(csv_fd, "Passed,%0d", passed);

        $fdisplay(csv_fd, "Failed,%0d", failed);

        $fclose(csv_fd);

        // FINAL SUMMARY

        $display("====================================");
        $display(" UVM STAGE 2 VERIFICATION SUMMARY");
        $display("====================================");

        $display("Transactions driven : %0d",
            driver.transactions_driven);

        $display("Random transactions : %0d",
            random_seq.num_transactions);

        $display("Expected cycles     : %0d",
            expected_total_cycles);

        $display("Sampled cycles      : %0d",
            sampled_cycles);

        $display("Total checks        : %0d",
            passed + failed);

        $display("Passed              : %0d", passed);

        $display("Failed              : %0d", failed);

        if (failed == 0)
            $display("UVM STAGE 2 VERIFICATION PASSED");

        else
            `uvm_fatal("STAGE2", "Verification failed")

        phase.drop_objection(this);

    endtask

endclass

`endif
