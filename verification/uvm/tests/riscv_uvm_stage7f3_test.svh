`ifndef RISCV_UVM_STAGE7F3_TEST_SVH
`define RISCV_UVM_STAGE7F3_TEST_SVH

class riscv_uvm_stage7f3_test
    extends riscv_uvm_stage7f2_test;

    `uvm_component_utils(riscv_uvm_stage7f3_test)

    riscv_execution_subscriber execution_sub;

    int unsigned expected_hits[string];

    int unsigned distribution_passed = 0;
    int unsigned distribution_failed = 0;

    function new(
        string name,
        uvm_component parent
    );

        super.new(name,parent);

    endfunction


    virtual function void build_phase(
        uvm_phase phase
    );

        super.build_phase(phase);

        execution_sub =
            riscv_execution_subscriber::
            type_id::create("execution_sub",this);

        if (!load_instruction_distribution())
            `uvm_fatal(
                "EXECUTION_TEST",
                "Cannot load reference distribution"
            )

    endfunction


    virtual function void connect_phase(
        uvm_phase phase
    );

        super.connect_phase(phase);

        env.agent.retire_ap.connect(
            execution_sub.analysis_export
        );

    endfunction


    function bit load_instruction_distribution();

        int fd;
        int comma_index;
        int status;

        int unsigned count;
        int unsigned expected_total;

        string line;
        string key;
        string value;

        expected_hits.delete();

        fd = $fopen(
            random_cfg.metadata_file,
            "r"
        );

        if (fd == 0)
            return 0;

        while ($fgets(line,fd) != 0) begin

            comma_index = -1;

            for (int i = 0; i < line.len(); i++) begin

                if (line.getc(i) == 8'h2c) begin

                    comma_index = i;

                    break;

                end

            end

            if (comma_index <= 0)
                continue;

            key = line.substr(0,comma_index-1);

            if (key.len() < 5)
                continue;

            if (key.substr(0,4) != "RAND_")
                continue;

            if (expected_hits.exists(key)) begin

                $fclose(fd);

                return 0;

            end

            value = line.substr(
                comma_index+1,
                line.len()-1
            );

            status = $sscanf(value,"%d",count);

            if (status != 1) begin

                $fclose(fd);

                return 0;

            end

            expected_hits[key] = count;

        end

        $fclose(fd);

        if (expected_hits.num() != 37)
            return 0;

        expected_total = 0;

        foreach (execution_sub.instruction_names[i]) begin

            key = execution_sub.instruction_names[i];

            if (!expected_hits.exists(key))
                return 0;

            if (expected_hits[key] == 0)
                return 0;

            expected_total += expected_hits[key];

        end

        if (expected_total !=
            random_cfg.expected_retirements)
            return 0;

        return 1;

    endfunction


    function void verify_execution();

        // General checks: 5

        check_result(
            execution_sub.total_samples ==
                random_cfg.expected_retirements,
            "Execution sample count mismatch"
        );

        check_result(
            execution_sub.invalid_samples == 0,
            "Invalid execution samples"
        );

        check_result(
            execution_sub.get_unique_count() == 37,
            "Instruction type coverage incomplete"
        );

        check_result(
            execution_sub.get_instruction_total() ==
                random_cfg.expected_retirements,
            "Instruction distribution accounting mismatch"
        );

        check_result(
            execution_sub.get_instruction_coverage()
                >= 99.999,
            "Instruction coverage below target"
        );


        // Execution event checks: 5

        check_result(
            execution_sub.branch_taken ==
                random_cfg.expected_branch_taken,
            "Taken branch count mismatch"
        );

        check_result(
            execution_sub.branch_not_taken ==
                random_cfg.expected_branch_not_taken,
            "Not-taken branch count mismatch"
        );

        check_result(
            execution_sub.loads ==
                random_cfg.expected_loads,
            "Load instruction count mismatch"
        );

        check_result(
            execution_sub.stores ==
                random_cfg.expected_stores,
            "Store instruction count mismatch"
        );

        check_result(
            execution_sub.jumps ==
                random_cfg.expected_jumps,
            "Jump instruction count mismatch"
        );


        // Native event coverage check: 1

        check_result(
            execution_sub.execution_event_cg.
                get_inst_coverage() >= 99.999,
            "Execution event coverage incomplete"
        );


        // Instruction distribution checks: 37

        foreach (execution_sub.instruction_names[i]) begin

            string key;

            bit match;

            key = execution_sub.instruction_names[i];

            match = (
                expected_hits[key] ==
                execution_sub.instruction_hits[key]
            );

            check_result(
                match,
                $sformatf(
                    "%s Expected=%0d Actual=%0d",
                    key,
                    expected_hits[key],
                    execution_sub.instruction_hits[key]
                )
            );

            if (match)
                distribution_passed++;
            else
                distribution_failed++;

        end

    endfunction


    virtual task run_phase(uvm_phase phase);

        phase.raise_objection(this);

        // Execute all Stage 7F.2 architectural checks.

        super.run_phase(phase);

        // Additional Stage 7F.3 checks.

        verify_execution();

        write_execution_results();

        if (failed != 0 ||
            generic_scb.field_failed != 0)

            `uvm_fatal(
                "EXECUTION_TEST",
                "UVM STAGE 7F.3 VERIFICATION FAILED"
            )

        `uvm_info(
            "EXECUTION_TEST",
            "UVM STAGE 7F.3 VERIFICATION PASSED",
            UVM_NONE
        )

        phase.drop_objection(this);

    endtask


    function void write_execution_results();

        int fd;

        string filename;
        string key;

        filename = $sformatf(
            "../reports/uvm/results/uvm_stage7f3_seed%0d_D%0d.csv",
            program_seed,
            vif.active_power_mode
        );

        fd = $fopen(filename,"w");

        if (fd == 0)
            `uvm_fatal(
                "EXECUTION_TEST",
                "Cannot create execution summary"
            )

        $fdisplay(fd,"Metric,Value");

        $fdisplay(fd,"Seed,%0d",program_seed);

        $fdisplay(fd,"Power_Mode,%0d",
            vif.active_power_mode);

        $fdisplay(fd,"Expected_Retirements,%0d",
            random_cfg.expected_retirements);

        $fdisplay(fd,"Retirement_Packets,%0d",
            generic_scb.packet_count);

        $fdisplay(fd,"Matched_Packets,%0d",
            generic_scb.matched_packets);

        $fdisplay(fd,"Mismatched_Packets,%0d",
            generic_scb.mismatched_packets);

        $fdisplay(fd,"Field_Checks,%0d",
            generic_scb.field_checks);

        $fdisplay(fd,"Field_Passed,%0d",
            generic_scb.field_passed);

        $fdisplay(fd,"Field_Failed,%0d",
            generic_scb.field_failed);

        $fdisplay(fd,"Execution_Samples,%0d",
            execution_sub.total_samples);

        $fdisplay(fd,"Invalid_Samples,%0d",
            execution_sub.invalid_samples);

        $fdisplay(fd,"Instruction_Kinds,%0d",
            execution_sub.get_unique_count());

        $fdisplay(fd,"Instruction_Coverage,%0.4f",
            execution_sub.get_instruction_coverage());

        $fdisplay(fd,"Execution_Event_Coverage,%0.4f",
            execution_sub.execution_event_cg.
                get_inst_coverage());

        $fdisplay(fd,"Branch_Taken,%0d",
            execution_sub.branch_taken);

        $fdisplay(fd,"Branch_Not_Taken,%0d",
            execution_sub.branch_not_taken);

        $fdisplay(fd,"Loads,%0d",
            execution_sub.loads);

        $fdisplay(fd,"Stores,%0d",
            execution_sub.stores);

        $fdisplay(fd,"Jumps,%0d",
            execution_sub.jumps);

        $fdisplay(fd,"Distribution_Checks,37");

        $fdisplay(fd,"Distribution_Passed,%0d",
            distribution_passed);

        $fdisplay(fd,"Distribution_Failed,%0d",
            distribution_failed);

        $fdisplay(fd,"Explicit_Checks,%0d",
            passed+failed);

        $fdisplay(fd,"Total_Checks,%0d",
            passed+failed+
            generic_scb.field_checks);

        $fdisplay(fd,"Passed,%0d",
            passed+generic_scb.field_passed);

        $fdisplay(fd,"Failed,%0d",
            failed+generic_scb.field_failed);

        foreach (execution_sub.instruction_names[i]) begin

            key = execution_sub.instruction_names[i];

            $fdisplay(fd,"%s,%0d",
                key,
                execution_sub.instruction_hits[key]);

        end

        $fclose(fd);


        // Detailed instruction distribution CSV

        filename = $sformatf(
            "../reports/uvm/results/uvm_stage7f3_seed%0d_D%0d_distribution.csv",
            program_seed,
            vif.active_power_mode
        );

        fd = $fopen(filename,"w");

        if (fd == 0)
            `uvm_fatal(
                "EXECUTION_TEST",
                "Cannot create instruction distribution CSV"
            )

        $fdisplay(
            fd,
            "Instruction,Expected,Actual,Status"
        );

        foreach (execution_sub.instruction_names[i]) begin

            key = execution_sub.instruction_names[i];

            $fdisplay(
                fd,
                "%s,%0d,%0d,%s",
                key,
                expected_hits[key],
                execution_sub.instruction_hits[key],
                (expected_hits[key] ==
                 execution_sub.instruction_hits[key])
                    ? "Passed" : "Failed"
            );

        end

        $fclose(fd);

    endfunction

endclass

`endif
