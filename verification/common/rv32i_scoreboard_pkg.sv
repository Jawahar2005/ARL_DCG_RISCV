
package rv32i_scoreboard_pkg;

    import rv32i_reference_pkg::*;

    class rv32i_scoreboard;

        // ======================================
        // SCOREBOARD COMPONENTS
        // ======================================

        rv32i_reference_model model;

        string scoreboard_name;

        int unsigned packet_count;
        int unsigned matched_packets;
        int unsigned mismatched_packets;

        int unsigned field_checks;
        int unsigned field_passed;
        int unsigned field_failed;

        bit completed;

        // ======================================
        // CONSTRUCTOR
        // ======================================

        function new(
            input string name = "RV32I_SCOREBOARD"
        );

            scoreboard_name = name;

            model = new();

            reset();

        endfunction

        // ======================================
        // RESET
        // ======================================

        function void reset(
            input logic [31:0] reset_pc = 0
        );

            model.reset(reset_pc);

            packet_count = 0;
            matched_packets = 0;
            mismatched_packets = 0;

            field_checks = 0;
            field_passed = 0;
            field_failed = 0;

            completed = 0;

        endfunction

        // ======================================
        // PROGRAM LOADING
        // ======================================

        function void load_program(
            input string filename
        );

            model.load_program(filename);

        endfunction

        // ======================================
        // INDIVIDUAL FIELD COMPARISON
        // ======================================

        function bit compare_field(

            input string field_name,

            input logic [63:0] expected,

            input logic [63:0] actual,

            input logic [31:0] instruction_pc,

            input logic [63:0] instruction_order

        );

            field_checks++;

            if (!$isunknown(expected) &&
                !$isunknown(actual) &&
                expected === actual) begin

                field_passed++;

                return 1;

            end

            field_failed++;

            $error(
                "[%s] MISMATCH order=%0d PC=%08h field=%s expected=%016h actual=%016h",
                scoreboard_name,
                instruction_order,
                instruction_pc,
                field_name,
                expected,
                actual
            );

            return 0;

        endfunction

        // ======================================
        // RETIREMENT PACKET COMPARISON
        // ======================================

        function bit compare_packet(

            input rv32i_retire_t actual

        );

            rv32i_retire_t expected;

            bit packet_ok;

            packet_ok = 1;

            if (actual.valid !== 1'b1) begin

                $error(
                    "[%s] Invalid retirement transaction",
                    scoreboard_name
                );

                return 0;

            end

            if (completed) begin

                $error(
                    "[%s] Unexpected retirement after completion",
                    scoreboard_name
                );

                return 0;

            end

            // Execute the next expected instruction.
            // Do not use the DUT instruction or PC
            // as input to the reference model.

            expected = model.step();

            if (model.faulted ||
                expected.valid !== 1'b1) begin

                $fatal(
                    1,
                    "[%s] Reference model fault PC=%08h reason=%s",
                    scoreboard_name,
                    model.pc,
                    model.fault_reason
                );

                return 0;

            end

            packet_count++;

            // ==================================
            // 15 ARCHITECTURAL FIELDS
            // ==================================

            packet_ok &= compare_field(
                "valid",
                expected.valid,
                actual.valid,
                expected.pc,
                expected.order
            );

            packet_ok &= compare_field(
                "order",
                expected.order,
                actual.order,
                expected.pc,
                expected.order
            );

            packet_ok &= compare_field(
                "pc",
                expected.pc,
                actual.pc,
                expected.pc,
                expected.order
            );

            packet_ok &= compare_field(
                "instr",
                expected.instr,
                actual.instr,
                expected.pc,
                expected.order
            );

            packet_ok &= compare_field(
                "next_pc",
                expected.next_pc,
                actual.next_pc,
                expected.pc,
                expected.order
            );

            packet_ok &= compare_field(
                "reg_write",
                expected.reg_write,
                actual.reg_write,
                expected.pc,
                expected.order
            );

            packet_ok &= compare_field(
                "rd",
                expected.rd,
                actual.rd,
                expected.pc,
                expected.order
            );

            packet_ok &= compare_field(
                "rd_data",
                expected.rd_data,
                actual.rd_data,
                expected.pc,
                expected.order
            );

            packet_ok &= compare_field(
                "mem_read",
                expected.mem_read,
                actual.mem_read,
                expected.pc,
                expected.order
            );

            packet_ok &= compare_field(
                "mem_write",
                expected.mem_write,
                actual.mem_write,
                expected.pc,
                expected.order
            );

            packet_ok &= compare_field(
                "mem_addr",
                expected.mem_addr,
                actual.mem_addr,
                expected.pc,
                expected.order
            );

            packet_ok &= compare_field(
                "mem_wdata",
                expected.mem_wdata,
                actual.mem_wdata,
                expected.pc,
                expected.order
            );

            packet_ok &= compare_field(
                "mem_rdata",
                expected.mem_rdata,
                actual.mem_rdata,
                expected.pc,
                expected.order
            );

            packet_ok &= compare_field(
                "mem_rmask",
                expected.mem_rmask,
                actual.mem_rmask,
                expected.pc,
                expected.order
            );

            packet_ok &= compare_field(
                "mem_wmask",
                expected.mem_wmask,
                actual.mem_wmask,
                expected.pc,
                expected.order
            );

            // ==================================
            // PACKET STATISTICS
            // ==================================

            if (packet_ok)

                matched_packets++;

            else

                mismatched_packets++;

            // Completion is determined from
            // independent expected execution.

            if (expected.reg_write &&
                expected.rd == 31 &&
                expected.rd_data == 1 &&
                expected.pc == 32'h00000400)

                completed = 1;

            return packet_ok;

        endfunction

        // ======================================
        // FINAL ARCHITECTURAL STATE CHECK
        // ======================================

        function bit final_state_ok();

            return (

                completed &&

                !model.faulted &&

                model.retired_count == 253 &&

                model.pc == 32'h00000404 &&

                model.regs[0] == 0 &&

                model.regs[31] == 1 &&

                packet_count == 253 &&

                matched_packets == 253 &&

                mismatched_packets == 0 &&

                field_checks == 3795 &&

                field_passed == 3795 &&

                field_failed == 0

            );

        endfunction

        // ======================================
        // SCOREBOARD REPORT
        // ======================================

        function void report();

            $display("------------------------------------");

            $display(
                "Scoreboard             : %s",
                scoreboard_name
            );

            $display(
                "Compared packets       : %0d",
                packet_count
            );

            $display(
                "Matched packets        : %0d",
                matched_packets
            );

            $display(
                "Mismatched packets     : %0d",
                mismatched_packets
            );

            $display(
                "Field checks           : %0d",
                field_checks
            );

            $display(
                "Field passed           : %0d",
                field_passed
            );

            $display(
                "Field failed           : %0d",
                field_failed
            );

            $display(
                "Reference retired      : %0d",
                model.retired_count
            );

            $display(
                "Reference next PC      : %08h",
                model.pc
            );

            $display(
                "Reference x31          : %08h",
                model.regs[31]
            );

            if (final_state_ok())

                $display("Scoreboard status      : PASS");

            else

                $display("Scoreboard status      : FAIL");

        endfunction

    endclass

endpackage

