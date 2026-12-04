
`timescale 1ns/1ps

module rv32i_encoder_tb;

    import rv32i_encoder_pkg::*;

    int passed = 0;
    int failed = 0;

    task automatic check(
        input string name,
        input logic [31:0] actual,
        input logic [31:0] expected
    );

        if (actual === expected) begin
            passed++;

            $display(
                "PASS: %-20s actual=%08h",
                name, actual
            );
        end
        else begin
            failed++;

            $error(
                "FAIL: %s actual=%08h expected=%08h",
                name, actual, expected
            );
        end

    endtask

    initial begin

        $display("====================================");
        $display(" RV32I INSTRUCTION ENCODER TEST");
        $display("====================================");

        // R-TYPE: 10 checks

        check("ADD",
            rv_add(3,1,2), 32'h002081B3);

        check("SUB",
            rv_sub(3,1,2), 32'h402081B3);

        check("SLL",
            rv_sll(3,1,2), 32'h002091B3);

        check("SLT",
            rv_slt(3,1,2), 32'h0020A1B3);

        check("SLTU",
            rv_sltu(3,1,2), 32'h0020B1B3);

        check("XOR",
            rv_xor(3,1,2), 32'h0020C1B3);

        check("SRL",
            rv_srl(3,1,2), 32'h0020D1B3);

        check("SRA",
            rv_sra(3,1,2), 32'h4020D1B3);

        check("OR",
            rv_or(3,1,2), 32'h0020E1B3);

        check("AND",
            rv_and(3,1,2), 32'h0020F1B3);

        // I-TYPE: 9 checks

        check("ADDI",
            rv_addi(3,1,10), 32'h00A08193);

        check("SLTI",
            rv_slti(3,1,10), 32'h00A0A193);

        check("SLTIU",
            rv_sltiu(3,1,10), 32'h00A0B193);

        check("XORI",
            rv_xori(3,1,10), 32'h00A0C193);

        check("ORI",
            rv_ori(3,1,10), 32'h00A0E193);

        check("ANDI",
            rv_andi(3,1,10), 32'h00A0F193);

        check("SLLI",
            rv_slli(3,1,4), 32'h00409193);

        check("SRLI",
            rv_srli(3,1,4), 32'h0040D193);

        check("SRAI",
            rv_srai(3,1,4), 32'h4040D193);

        // LOAD: 5 checks

        check("LB",
            rv_lb(3,1,4), 32'h00408183);

        check("LH",
            rv_lh(3,1,4), 32'h00409183);

        check("LW",
            rv_lw(3,1,4), 32'h0040A183);

        check("LBU",
            rv_lbu(3,1,4), 32'h0040C183);

        check("LHU",
            rv_lhu(3,1,4), 32'h0040D183);

        // STORE: 3 checks

        check("SB",
            rv_sb(2,1,4), 32'h00208223);

        check("SH",
            rv_sh(2,1,4), 32'h00209223);

        check("SW",
            rv_sw(2,1,4), 32'h0020A223);

        // BRANCH: 6 checks

        check("BEQ",
            rv_beq(1,2,8), 32'h00208463);

        check("BNE",
            rv_bne(1,2,8), 32'h00209463);

        check("BLT",
            rv_blt(1,2,8), 32'h0020C463);

        check("BGE",
            rv_bge(1,2,8), 32'h0020D463);

        check("BLTU",
            rv_bltu(1,2,8), 32'h0020E463);

        check("BGEU",
            rv_bgeu(1,2,8), 32'h0020F463);

        // U-TYPE: 2 checks

        check("LUI",
            rv_lui(3,20'h12345),
            32'h123451B7);

        check("AUIPC",
            rv_auipc(3,20'h12345),
            32'h12345197);

        // JUMP: 2 checks

        check("JAL",
            rv_jal(1,8), 32'h008000EF);

        check("JALR",
            rv_jalr(1,2,0), 32'h000100E7);

        // SPECIAL INSTRUCTIONS: 2 checks

        check("NOP",
            rv_nop(), 32'h00000013);

        check("ILLEGAL",
            rv_illegal(), 32'hFFFFFFFF);

        // EDGE CASES: 11 checks

        check("ADDI negative",
            rv_addi(1,0,-1), 32'hFFF00093);

        check("ADDI minimum",
            rv_addi(1,0,-2048), 32'h80000093);

        check("ADDI maximum",
            rv_addi(1,0,2047), 32'h7FF00093);

        check("SLLI shift 31",
            rv_slli(1,2,31), 32'h01F11093);

        check("SRAI shift 31",
            rv_srai(1,2,31), 32'h41F15093);

        check("BEQ backward",
            rv_beq(0,0,-4), 32'hFE000EE3);

        check("JAL backward",
            rv_jal(0,-4), 32'hFFDFF06F);

        check("JAL self loop",
            rv_jal(0,0), 32'h0000006F);

        check("SW negative offset",
            rv_sw(2,1,-4), 32'hFE20AE23);

        check("LW negative offset",
            rv_lw(3,1,-4), 32'hFFC0A183);

        check("Maximum register index",
            rv_add(31,31,31), 32'h01FF8FB3);

        // FINAL REPORT

        $display("====================================");
        $display(" ENCODER VERIFICATION SUMMARY");
        $display("====================================");
        $display("Total checks : %0d", passed+failed);
        $display("Passed       : %0d", passed);
        $display("Failed       : %0d", failed);

        if (failed == 0) begin
            $display("RV32I ENCODER TEST PASSED");
            $finish;
        end
        else begin
            $fatal(1, "RV32I ENCODER TEST FAILED");
        end

    end

endmodule

