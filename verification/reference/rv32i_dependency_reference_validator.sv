`timescale 1ns/1ps

module rv32i_dependency_reference_validator;

    import rv32i_reference_pkg::*;

    localparam int EXPECTED_RETIREMENTS = 935;

    localparam int ITERATIONS = 30;

    localparam logic [31:0] COMPLETION_PC =
        32'h00000f88;

    localparam logic [31:0] FINAL_PC =
        32'h00000f8c;

    rv32i_reference_model model;

    rv32i_retire_t packet;

    logic [31:0] expected_regs [0:31];

    logic [31:0] previous_pc;

    int unsigned retired = 0;

    int unsigned passed = 0;

    int unsigned failed = 0;

    int unsigned loads = 0;

    int unsigned stores = 0;

    int unsigned branch_taken = 0;

    int unsigned branch_not_taken = 0;

    int unsigned wrong_path_retirements = 0;

    int unsigned register_checks = 0;

    int unsigned memory_checks = 0;

    bit completed = 0;

    int trace_fd;

    int register_fd;

    int memory_fd;

    int result_fd;


    // =====================================
    // Verification helper
    // =====================================

    task automatic check_result(
        input logic condition,
        input string message
    );

        if (condition === 1'b1)

            passed++;

        else begin

            failed++;

            $error(
                "DEPENDENCY_CHECK_FAILED: %s",
                message
            );

        end

    endtask


    // =====================================
    // Analytical register values
    // =====================================

    task automatic initialize_expected_regs();

        foreach (expected_regs[r])

            expected_regs[r] = 0;


        expected_regs[0]  = 0;

        expected_regs[1]  = 30;

        expected_regs[2]  = 60;

        expected_regs[3]  = 90;

        expected_regs[4]  = 150;

        expected_regs[5]  = 300;

        expected_regs[6]  = 150;

        expected_regs[7]  = 30;

        expected_regs[8]  = 306;

        expected_regs[9]  = 307;

        expected_regs[10] = 307;

        expected_regs[11] = 614;

        expected_regs[12] = 307;

        expected_regs[13] = 516;

        expected_regs[14] = 307;

        expected_regs[15] = 307;

        expected_regs[16] = 307;

        expected_regs[17] = 307;

        expected_regs[18] = 307;

        expected_regs[19] = 520;

        expected_regs[20] = 308;

        expected_regs[21] = 308;

        expected_regs[28] = 512;

        expected_regs[29] = 0;

        expected_regs[30] = 0;

        expected_regs[31] = 1;

    endtask


    // =====================================
    // Identify wrong-path instruction PCs
    // =====================================

    function automatic bit is_wrong_path(
        input logic [31:0] pc
    );

        int word_index;

        int block_offset;

        word_index = pc >> 2;

        if (word_index < 3 ||
            word_index >= 3 + ITERATIONS * 33)

            return 0;


        block_offset =
            (word_index - 3) % 33;


        return (
            block_offset == 21 ||
            block_offset == 24
        );

    endfunction


    // =====================================
    // Retirement trace
    // =====================================

    task automatic save_packet();

        $fdisplay(
            trace_fd,
            "%0d,%0d,%08h,%08h,%08h,%0d,%0d,%08h,%0d,%0d,%08h,%08h,%08h,%04b,%04b",
            packet.valid,
            packet.order,
            packet.pc,
            packet.instr,
            packet.next_pc,
            packet.reg_write,
            packet.rd,
            packet.rd_data,
            packet.mem_read,
            packet.mem_write,
            packet.mem_addr,
            packet.mem_wdata,
            packet.mem_rdata,
            packet.mem_rmask,
            packet.mem_wmask
        );

    endtask


    // =====================================
    // Retirement validation
    // 10 checks per packet
    // =====================================

    task automatic validate_packet();

        check_result(
            packet.valid === 1'b1,
            "Invalid retirement packet"
        );

        check_result(
            !$isunknown(packet),
            "Unknown retirement field"
        );

        check_result(
            packet.order == retired,
            "Incorrect retirement order"
        );

        check_result(
            packet.pc == previous_pc,
            "Incorrect retirement PC"
        );

        check_result(
            packet.next_pc == model.pc,
            "Incorrect next PC"
        );

        check_result(
            packet.pc[1:0] == 2'b00,
            "Unaligned retirement PC"
        );

        check_result(
            packet.next_pc[1:0] == 2'b00,
            "Unaligned next PC"
        );

        check_result(
            packet.next_pc > packet.pc &&
            packet.next_pc <= FINAL_PC,
            "Unexpected control-flow direction"
        );

        check_result(
            model.read_reg(0) == 0,
            "Zero register corrupted"
        );

        check_result(
            !is_wrong_path(packet.pc),
            "Wrong-path instruction retired"
        );


        if (is_wrong_path(packet.pc))

            wrong_path_retirements++;


        if (packet.mem_read)

            loads++;


        if (packet.mem_write)

            stores++;


        if (packet.instr[6:0] == 7'b1100011) begin

            if (packet.next_pc != packet.pc + 4)

                branch_taken++;

            else

                branch_not_taken++;

        end

    endtask


    // =====================================
    // Final register verification
    // 32 checks
    // =====================================

    task automatic validate_registers();

        logic [31:0] actual;

        register_fd = $fopen(
            "../reports/uvm/results/rv32i_dependency_registers.csv",
            "w"
        );

        if (register_fd == 0)

            $fatal(1, "Cannot create register CSV");


        $fdisplay(
            register_fd,
            "Register,Expected_Hex,Actual_Hex,Status"
        );


        for (int r = 0; r < 32; r++) begin

            actual = model.read_reg(r);

            register_checks++;


            check_result(
                actual === expected_regs[r],
                $sformatf(
                    "x%0d expected=%08h actual=%08h",
                    r,
                    expected_regs[r],
                    actual
                )
            );


            $fdisplay(
                register_fd,
                "x%0d,%08h,%08h,%s",
                r,
                expected_regs[r],
                actual,
                (actual === expected_regs[r])
                    ? "Passed" : "Failed"
            );

        end


        $fclose(register_fd);

    endtask


    // =====================================
    // Memory verification helper
    // =====================================

    task automatic check_memory(
        input logic [31:0] address,
        input logic [31:0] expected
    );

        logic [31:0] actual;

        actual = model.read_memory(address, 4);

        memory_checks++;


        check_result(
            actual === expected,
            $sformatf(
                "Memory[%08h] expected=%08h actual=%08h",
                address,
                expected,
                actual
            )
        );


        $fdisplay(
            memory_fd,
            "%08h,%08h,%08h,%s",
            address,
            expected,
            actual,
            (actual === expected)
                ? "Passed" : "Failed"
        );

    endtask


    // =====================================
    // Final memory verification
    // 3 checks
    // =====================================

    task automatic validate_memory();

        memory_fd = $fopen(
            "../reports/uvm/results/rv32i_dependency_memory.csv",
            "w"
        );

        if (memory_fd == 0)

            $fatal(1, "Cannot create memory CSV");


        $fdisplay(
            memory_fd,
            "Address,Expected_Hex,Actual_Hex,Status"
        );


        check_memory(32'h00000200, 307);

        check_memory(32'h00000204, 307);

        check_memory(32'h00000208, 308);


        $fclose(memory_fd);

    endtask


    // =====================================
    // Final summary
    // =====================================

    task automatic write_results();

        result_fd = $fopen(
            "../reports/uvm/results/rv32i_dependency_reference.csv",
            "w"
        );

        if (result_fd == 0)

            $fatal(1, "Cannot create result CSV");


        $fdisplay(result_fd, "Metric,Value");

        $fdisplay(result_fd, "Iterations,%0d",
            ITERATIONS);

        $fdisplay(result_fd, "Retirement_Packets,%0d",
            retired);

        $fdisplay(result_fd, "Completion_PC,%0d",
            COMPLETION_PC);

        $fdisplay(result_fd, "Final_PC,%0d",
            model.pc);

        $fdisplay(result_fd, "Loads,%0d",
            loads);

        $fdisplay(result_fd, "Stores,%0d",
            stores);

        $fdisplay(result_fd, "Branch_Taken,%0d",
            branch_taken);

        $fdisplay(result_fd, "Branch_Not_Taken,%0d",
            branch_not_taken);

        $fdisplay(result_fd, "Wrong_Path_Retirements,%0d",
            wrong_path_retirements);

        $fdisplay(result_fd, "Register_Checks,%0d",
            register_checks);

        $fdisplay(result_fd, "Memory_Checks,%0d",
            memory_checks);

        $fdisplay(result_fd, "Completed,%0d",
            completed);

        $fdisplay(result_fd, "Reference_Fault,%0d",
            model.faulted);

        $fdisplay(result_fd, "Expected_DUT_Field_Checks,%0d",
            retired * 15);

        $fdisplay(result_fd, "Total_Checks,%0d",
            passed + failed);

        $fdisplay(result_fd, "Passed,%0d",
            passed);

        $fdisplay(result_fd, "Failed,%0d",
            failed);


        $fclose(result_fd);

    endtask


    // =====================================
    // Main verification
    // =====================================

    initial begin

        initialize_expected_regs();


        model = new();

        model.load_program(
            "../programs/hex/rv32i_dependency_test.hex"
        );

        model.reset(32'h00000000);


        trace_fd = $fopen(
            "../reports/uvm/results/rv32i_dependency_trace.csv",
            "w"
        );

        if (trace_fd == 0)

            $fatal(1, "Cannot create trace CSV");


        $fdisplay(
            trace_fd,
            "Valid,Order,PC,Instruction,Next_PC,Reg_Write,RD,RD_Data,Mem_Read,Mem_Write,Mem_Addr,Mem_WData,Mem_RData,Mem_RMask,Mem_WMask"
        );


        // Execute until the completion marker.

        while (!completed &&
               retired < 1024) begin

            previous_pc = model.pc;

            packet = model.step();


            if (model.faulted)

                $fatal(
                    1,
                    "Reference fault at PC=%08h: %s",
                    previous_pc,
                    model.fault_reason
                );


            validate_packet();

            save_packet();

            retired++;


            if (packet.pc == COMPLETION_PC) begin

                completed = 1;

            end


            if (failed != 0)

                $fatal(
                    1,
                    "Retirement validation failed"
                );

        end


        $fclose(trace_fd);


        // =================================
        // Final execution checks: 12
        // =================================

        check_result(
            completed,
            "Completion marker not reached"
        );

        check_result(
            retired == EXPECTED_RETIREMENTS,
            "Incorrect retirement count"
        );

        check_result(
            model.retired_count ==
            EXPECTED_RETIREMENTS,
            "Reference retirement count mismatch"
        );

        check_result(
            model.pc == FINAL_PC,
            "Incorrect final PC"
        );

        check_result(
            !model.faulted,
            "Unexpected reference fault"
        );

        check_result(
            packet.reg_write &&
            packet.rd == 31 &&
            packet.rd_data == 1,
            "Invalid completion marker"
        );

        check_result(
            branch_taken == 60,
            "Taken branch count mismatch"
        );

        check_result(
            branch_not_taken == 1,
            "Not-taken branch count mismatch"
        );

        check_result(
            loads == 150,
            "Load count mismatch"
        );

        check_result(
            stores == 90,
            "Store count mismatch"
        );

        check_result(
            wrong_path_retirements == 0,
            "Wrong-path retirement detected"
        );

        check_result(
            model.read_reg(29) == 0,
            "Wrong-path sentinel corrupted"
        );


        validate_registers();

        validate_memory();

        write_results();


        $display("====================================");

        $display("Retirements : %0d", retired);

        $display("Total checks: %0d", passed + failed);

        $display("Passed      : %0d", passed);

        $display("Failed      : %0d", failed);

        $display("====================================");


        if (failed != 0)

            $fatal(
                1,
                "DEPENDENCY REFERENCE VALIDATION FAILED"
            );


        $display(
            "DEPENDENCY REFERENCE VALIDATION PASSED"
        );

        $finish;

    end

endmodule
