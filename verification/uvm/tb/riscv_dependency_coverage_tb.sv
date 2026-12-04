`timescale 1ns/1ps

module riscv_dependency_coverage_tb;

    import uvm_pkg::*;
    import rv32i_reference_pkg::*;
    import riscv_uvm_pkg::*;

    logic clk = 1'b0;

    riscv_uvm_if vif(clk);

    rv32i_reference_model model;
    rv32i_retire_t packet;
    riscv_retire_item item;
    riscv_dependency_coverage cov;

    localparam int EXPECTED_RETIREMENTS = 935;
    localparam int COMPLETION_PC = 3976;

    int unsigned retired = 0;
    int unsigned passed = 0;
    int unsigned failed = 0;

    bit completed = 0;

    int fd;

    task automatic check_result(
        logic condition,
        string message
    );

        if (condition === 1'b1)
            passed++;
        else begin
            failed++;
            $error("%s", message);
        end

    endtask

    initial begin

        model = new();

        cov = riscv_dependency_coverage::
              type_id::create("cov");

        model.load_program(
            "../programs/hex/rv32i_dependency_test.hex"
        );

        model.reset(0);

        while (!completed && retired < 1024) begin

            packet = model.step();

            if (model.faulted)
                $fatal(1, "Reference model fault");

            item = riscv_retire_item::
                   type_id::create("item");

            item.from_packet(packet);

            item.reset_epoch = 1;
            item.power_mode = 0;

            cov.sample_packet(item);

            retired++;

            if (packet.pc == COMPLETION_PC)
                completed = 1;

        end

        // General checks: 10

        check_result(completed,
            "Completion marker missing");

        check_result(retired == EXPECTED_RETIREMENTS,
            "Incorrect retirement count");

        check_result(cov.total_samples == retired,
            "Sample count mismatch");

        check_result(cov.invalid_samples == 0,
            "Invalid samples");

        check_result(cov.raw_dependencies > 0,
            "Missing RAW dependencies");

        check_result(cov.immediate_raw > 0,
            "Missing immediate RAW");

        check_result(cov.load_use_dependencies > 0,
            "Missing load-use dependencies");

        check_result(
            cov.raw_dependencies >= cov.raw_instructions,
            "RAW accounting mismatch"
        );

        check_result(cov.get_covered_bins() == 18,
            "Missing coverage bins");

        check_result(cov.coverage_complete(),
            "Dependency coverage incomplete");

        // RAW distance checks: 4

        foreach (cov.distance_hits[i])
            check_result(
                cov.distance_hits[i] > 0,
                $sformatf("Missing distance bin %0d", i)
            );

        // Source operand checks: 3

        foreach (cov.source_hits[i])
            check_result(
                cov.source_hits[i] > 0,
                $sformatf("Missing source bin %0d", i)
            );

        // Producer-consumer checks: 7

        foreach (cov.relationship_hits[i])
            check_result(
                cov.relationship_hits[i] > 0,
                $sformatf("Missing relationship bin %0d", i)
            );

        // Additional dependency checks: 4

        check_result(cov.waw_dependencies > 0,
            "Missing WAW");

        check_result(cov.war_dependencies > 0,
            "Missing WAR");

        check_result(cov.zero_source_uses > 0,
            "Missing x0 reads");

        check_result(cov.zero_write_attempts > 0,
            "Missing x0 write attempts");

        // Native covergroup checks: 3

        check_result(
            cov.raw_distance_cg.get_inst_coverage()
                >= 99.999,
            "RAW distance coverage incomplete"
        );

        check_result(
            cov.source_cg.get_inst_coverage()
                >= 99.999,
            "Source coverage incomplete"
        );

        check_result(
            cov.relationship_cg.get_inst_coverage()
                >= 99.999,
            "Relationship coverage incomplete"
        );

        cov.print_summary();

        fd = $fopen(
            "../reports/uvm/results/uvm_stage7e3.csv",
            "w"
        );

        if (fd == 0)
            $fatal(1, "Cannot create CSV");

        $fdisplay(fd, "Metric,Value");

        $fdisplay(fd, "Retirement_Packets,%0d",
            retired);

        $fdisplay(fd, "Coverage_Samples,%0d",
            cov.total_samples);

        $fdisplay(fd, "Invalid_Samples,%0d",
            cov.invalid_samples);

        $fdisplay(fd, "RAW_Dependencies,%0d",
            cov.raw_dependencies);

        $fdisplay(fd, "RAW_Instructions,%0d",
            cov.raw_instructions);

        $fdisplay(fd, "Immediate_RAW,%0d",
            cov.immediate_raw);

        $fdisplay(fd, "Load_Use,%0d",
            cov.load_use_dependencies);

        $fdisplay(fd, "WAW,%0d",
            cov.waw_dependencies);

        $fdisplay(fd, "WAR,%0d",
            cov.war_dependencies);

        $fdisplay(fd, "Zero_Source_Uses,%0d",
            cov.zero_source_uses);

        $fdisplay(fd, "Zero_Write_Attempts,%0d",
            cov.zero_write_attempts);

        $fdisplay(fd, "Target_Bins,18");

        $fdisplay(fd, "Covered_Bins,%0d",
            cov.get_covered_bins());

        $fdisplay(fd, "Dependency_Coverage,%0.4f",
            cov.get_coverage());

        $fdisplay(fd, "RAW_Distance_Coverage,%0.4f",
            cov.raw_distance_cg.get_inst_coverage());

        $fdisplay(fd, "Source_Coverage,%0.4f",
            cov.source_cg.get_inst_coverage());

        $fdisplay(fd, "Relationship_Coverage,%0.4f",
            cov.relationship_cg.get_inst_coverage());

        foreach (cov.distance_hits[i])
            $fdisplay(fd, "Distance_Bin_%0d,%0d",
                i, cov.distance_hits[i]);

        foreach (cov.source_hits[i])
            $fdisplay(fd, "Source_Bin_%0d,%0d",
                i, cov.source_hits[i]);

        foreach (cov.relationship_hits[i])
            $fdisplay(fd, "Relationship_Bin_%0d,%0d",
                i, cov.relationship_hits[i]);

        $fdisplay(fd, "Total_Checks,%0d",
            passed + failed);

        $fdisplay(fd, "Passed,%0d", passed);

        $fdisplay(fd, "Failed,%0d", failed);

        $fclose(fd);

        $display("================================");
        $display("Total checks : %0d", passed+failed);
        $display("Passed       : %0d", passed);
        $display("Failed       : %0d", failed);
        $display("================================");

        if (failed != 0)
            $fatal(1,
                "UVM STAGE 7E.3 VERIFICATION FAILED");

        $display(
            "UVM STAGE 7E.3 VERIFICATION PASSED"
        );

        $finish;

    end

endmodule
