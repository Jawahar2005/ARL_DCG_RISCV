
`timescale 1ns/1ps

module id_ex_partitioned_tb;

    logic clk = 0;
    logic rst_n;

    logic stall, flush;

    logic rs1_en, rs2_en, imm_en, rd_en;

    logic id_valid, id_illegal;

    logic [31:0] id_pc;
    logic [31:0] id_pc_plus4;
    logic [31:0] id_instruction;

    logic [31:0] id_rs1_data;
    logic [31:0] id_rs2_data;
    logic [31:0] id_imm;

    logic [4:0] id_rs1_addr;
    logic [4:0] id_rs2_addr;
    logic [4:0] id_rd_addr;

    logic [3:0] id_alu_ctrl;
    logic [2:0] id_funct3;

    logic id_reg_write;
    logic id_mem_read;
    logic id_mem_write;
    logic id_branch;
    logic id_jump;
    logic id_jalr;

    logic [1:0] id_src_a_sel;
    logic id_src_b_sel;

    logic [1:0] id_wb_sel;
    logic [1:0] id_mem_size;
    logic id_load_unsigned;

    logic ex_valid, ex_illegal;

    logic [31:0] ex_pc;
    logic [31:0] ex_pc_plus4;
    logic [31:0] ex_instruction;

    logic [31:0] ex_rs1_data;
    logic [31:0] ex_rs2_data;
    logic [31:0] ex_imm;

    logic [4:0] ex_rs1_addr;
    logic [4:0] ex_rs2_addr;
    logic [4:0] ex_rd_addr;

    logic [3:0] ex_alu_ctrl;
    logic [2:0] ex_funct3;

    logic ex_reg_write;
    logic ex_mem_read;
    logic ex_mem_write;
    logic ex_branch;
    logic ex_jump;
    logic ex_jalr;

    logic [1:0] ex_src_a_sel;
    logic ex_src_b_sel;

    logic [1:0] ex_wb_sel;
    logic [1:0] ex_mem_size;
    logic ex_load_unsigned;

    logic [8:0] id_resource_mask = 9'b0;
    logic [8:0] ex_resource_mask;
    int pass_count = 0;
    int fail_count = 0;

    id_ex_partitioned dut (.*, .rs1_clk(clk), .rs2_clk(clk), .imm_clk(clk), .rd_clk(clk), .id_resource_mask(id_resource_mask), .ex_resource_mask(ex_resource_mask));

    always #5 clk = ~clk;

    // =====================================
    // DEFAULT INPUTS
    // =====================================

    task automatic defaults();

        stall = 0;
        flush = 0;

        rs1_en = 1;
        rs2_en = 1;
        imm_en = 1;
        rd_en  = 1;

        id_valid   = 1;
        id_illegal = 0;

        id_pc          = 32'h100;
        id_pc_plus4    = 32'h104;
        id_instruction = 32'h002081B3;

        id_rs1_data = 32'd10;
        id_rs2_data = 32'd20;
        id_imm      = 32'd30;

        id_rs1_addr = 5'd1;
        id_rs2_addr = 5'd2;
        id_rd_addr  = 5'd3;

        id_alu_ctrl = 4'd0;
        id_funct3   = 3'd0;

        id_reg_write = 1;
        id_mem_read  = 0;
        id_mem_write = 0;
        id_branch    = 0;
        id_jump      = 0;
        id_jalr      = 0;

        id_src_a_sel = 2'd0;
        id_src_b_sel = 0;

        id_wb_sel   = 2'd0;
        id_mem_size = 2'd2;

        id_load_unsigned = 0;

    endtask

    // =====================================
    // CLOCK ADVANCEMENT
    // =====================================

    task automatic tick();

        @(posedge clk);
        #1;

    endtask

    // =====================================
    // CHECK TASK
    // =====================================

    task automatic check (

        input logic condition,
        input string test_name

    );

        if (condition === 1'b1) begin

            pass_count++;

            $display(
                "PASS: %-35s Time=%0t",
                test_name, $time
            );

        end
        else begin

            fail_count++;

            $error("FAIL: %s", test_name);

        end

    endtask

    // =====================================
    // PAYLOAD CHECK
    // =====================================

    task automatic check_payload (

        input logic [31:0] expected_rs1,
        input logic [31:0] expected_rs2,
        input logic [31:0] expected_imm,
        input logic [4:0] expected_rd,

        input string test_name

    );

        check(

            (ex_rs1_data === expected_rs1) &&
            (ex_rs2_data === expected_rs2) &&
            (ex_imm      === expected_imm) &&
            (ex_rd_addr  === expected_rd),

            test_name

        );

    endtask

    // =====================================
    // VERIFICATION
    // =====================================

    initial begin

        $display("==============================");
        $display(" PARTITIONED ID/EX REGISTER");
        $display("==============================");

        defaults();

        rst_n = 0;

        tick();

        // T01: Reset payload

        check_payload(
            0, 0, 0, 0,
            "T01_RESET_PAYLOAD"
        );

        // T02: Reset metadata

        check(

            !ex_valid &&
            !ex_illegal &&
            ex_pc == 0 &&
            ex_instruction == 32'h00000013 &&
            !ex_reg_write,

            "T02_RESET_METADATA"

        );

        // T03: Capture all banks

        @(negedge clk);

        rst_n = 1;

        defaults();

        tick();

        check_payload(
            10, 20, 30, 3,
            "T03_CAPTURE_ALL"
        );

        // T04: Metadata capture

        check(

            ex_valid &&
            !ex_illegal &&
            ex_pc == 32'h100 &&
            ex_pc_plus4 == 32'h104 &&
            ex_instruction == 32'h002081B3 &&
            ex_reg_write,

            "T04_METADATA_CAPTURE"

        );

        // T05: RS1 only

        @(negedge clk);

        defaults();

        {rs1_en,rs2_en,imm_en,rd_en}
            = 4'b1000;

        id_rs1_data = 100;
        id_rs2_data = 200;
        id_imm      = 300;
        id_rd_addr  = 7;

        tick();

        check_payload(
            100,20,30,3,
            "T05_RS1_ONLY"
        );

        // T06: RS2 only

        @(negedge clk);

        {rs1_en,rs2_en,imm_en,rd_en}
            = 4'b0100;

        tick();

        check_payload(
            100,200,30,3,
            "T06_RS2_ONLY"
        );

        // T07: Immediate only

        @(negedge clk);

        {rs1_en,rs2_en,imm_en,rd_en}
            = 4'b0010;

        tick();

        check_payload(
            100,200,300,3,
            "T07_IMM_ONLY"
        );

        // T08: RD only

        @(negedge clk);

        {rs1_en,rs2_en,imm_en,rd_en}
            = 4'b0001;

        tick();

        check_payload(
            100,200,300,7,
            "T08_RD_ONLY"
        );

        // T09: All banks disabled

        @(negedge clk);

        {rs1_en,rs2_en,imm_en,rd_en}
            = 4'b0000;

        id_rs1_data = 111;
        id_rs2_data = 222;
        id_imm      = 333;
        id_rd_addr  = 9;

        id_pc       = 32'h108;
        id_pc_plus4 = 32'h10C;

        tick();

        check_payload(
            100,200,300,7,
            "T09_ALL_BANKS_HOLD"
        );

        // T10: Metadata still advances

        check(

            ex_valid &&
            ex_pc == 32'h108 &&
            ex_pc_plus4 == 32'h10C,

            "T10_METADATA_INDEPENDENCE"

        );

        // T11: Stall overrides enables

        @(negedge clk);

        defaults();

        stall = 1;

        tick();

        check_payload(
            100,200,300,7,
            "T11_STALL_PAYLOAD"
        );

        // T12: Stall preserves metadata

        check(

            ex_valid &&
            ex_pc == 32'h108,

            "T12_STALL_METADATA"

        );

        // T13: Flush retains payload

        @(negedge clk);

        defaults();

        flush = 1;

        tick();

        check_payload(
            100,200,300,7,
            "T13_FLUSH_PAYLOAD_RETENTION"
        );

        // T14: Flush invalidates metadata

        check(

            !ex_valid &&
            !ex_reg_write &&
            !ex_mem_read &&
            !ex_mem_write &&
            !ex_branch &&
            !ex_jump &&
            !ex_jalr &&
            ex_instruction == 32'h00000013,

            "T14_FLUSH_METADATA"

        );

        // T15: Restore valid instruction

        @(negedge clk);

        defaults();

        tick();

        check_payload(
            10,20,30,3,
            "T15_WAKE_AFTER_FLUSH"
        );

        // T16: Flush has priority over stall

        @(negedge clk);

        stall = 1;
        flush = 1;

        tick();

        check(

            !ex_valid &&
            !ex_reg_write &&
            ex_rs1_data == 10,

            "T16_FLUSH_OVER_STALL"

        );

        // T17: Invalid ID retains payload

        @(negedge clk);

        defaults();

        id_valid = 0;
        id_rs1_data = 999;

        tick();

        check_payload(
            10,20,30,3,
            "T17_INVALID_ID_PAYLOAD"
        );

        // T18: Invalid ID inserts bubble

        check(

            !ex_valid &&
            !ex_reg_write &&
            !ex_mem_write,

            "T18_INVALID_ID_METADATA"

        );

        // T19: Illegal instruction payload hold

        @(negedge clk);

        defaults();

        id_illegal = 1;

        id_rs1_data = 999;
        id_rs2_data = 888;
        id_imm      = 777;
        id_rd_addr  = 31;

        id_reg_write = 1;
        id_mem_read  = 1;
        id_mem_write = 1;
        id_branch    = 1;
        id_jump      = 1;
        id_jalr      = 1;

        tick();

        check_payload(
            10,20,30,3,
            "T19_ILLEGAL_PAYLOAD_HOLD"
        );

        // T20: Illegal instruction side effects

        check(

            ex_valid &&
            ex_illegal &&
            !ex_reg_write &&
            !ex_mem_read &&
            !ex_mem_write &&
            !ex_branch &&
            !ex_jump &&
            !ex_jalr,

            "T20_ILLEGAL_SIDE_EFFECTS"

        );

        // T21: Recovery after illegal entry

        @(negedge clk);

        defaults();

        tick();

        check(

            ex_valid &&
            !ex_illegal &&
            ex_reg_write,

            "T21_ILLEGAL_RECOVERY"

        );

        // =====================================
        // ALL 16 BANK ENABLE COMBINATIONS
        // =====================================

        for (int i = 0; i < 16; i++) begin

            // Establish known stored values

            @(negedge clk);

            defaults();

            tick();

            // Apply new incoming payload

            @(negedge clk);

            {rs1_en,rs2_en,imm_en,rd_en}
                = i[3:0];

            id_rs1_data = 100;
            id_rs2_data = 200;
            id_imm      = 300;
            id_rd_addr  = 7;

            tick();

            check_payload(

                i[3] ? 100 : 10,
                i[2] ? 200 : 20,
                i[1] ? 300 : 30,
                i[0] ? 5'd7 : 5'd3,

                $sformatf(
                    "BANK_ENABLE_COMBO_%0d", i
                )

            );

        end

        // =====================================
        // EXHAUSTIVE PIPELINE CONTROL
        // =====================================

        for (int i = 0; i < 16; i++) begin

            @(negedge clk);

            defaults();

            tick();

            @(negedge clk);

            {id_valid,id_illegal,stall,flush}
                = i[3:0];

            id_rs1_data = 100;
            id_rs2_data = 200;
            id_imm      = 300;
            id_rd_addr  = 7;

            tick();

            // Only 1000 authorizes capture.

            check_payload(

                (i == 8) ? 100 : 10,
                (i == 8) ? 200 : 20,
                (i == 8) ? 300 : 30,
                (i == 8) ? 5'd7 : 5'd3,

                $sformatf(
                    "PIPELINE_CONTROL_COMBO_%0d", i
                )

            );

        end

        // T54: Asynchronous reset

        @(negedge clk);

        defaults();

        rst_n = 0;

        #1;

        check_payload(
            0,0,0,0,
            "T54_ASYNC_RESET_PAYLOAD"
        );

        // T55: Reset clears metadata

        check(

            !ex_valid &&
            !ex_illegal &&
            !ex_reg_write &&
            !ex_mem_write,

            "T55_ASYNC_RESET_METADATA"

        );

        // T56: Recovery after reset

        @(negedge clk);

        rst_n = 1;

        defaults();

        tick();

        check_payload(
            10,20,30,3,
            "T56_RESET_RECOVERY"
        );

	
// =====================================
// RESOURCE MASK VERIFICATION
// =====================================

// T57: Capture ADD resource mask

@(negedge clk);

rst_n      = 1'b1;
stall      = 1'b0;
flush      = 1'b0;
id_valid   = 1'b1;
id_illegal = 1'b0;

id_resource_mask = 9'b110011000;

@(posedge clk);
#1;

check(
    ex_resource_mask === 9'b110011000,
    "T57_RESOURCE_MASK_CAPTURE"
);

// T58: Capture store resource mask

@(negedge clk);

id_resource_mask = 9'b111001011;

@(posedge clk);
#1;

check(
    ex_resource_mask === 9'b111001011,
    "T58_STORE_RESOURCE_MASK"
);

// T59: Retain mask during stall

@(negedge clk);

stall = 1'b1;

id_resource_mask = 9'b101011010;

@(posedge clk);
#1;

check(
    ex_resource_mask === 9'b111001011,
    "T59_RESOURCE_MASK_STALL"
);

// T60: Flush overrides stall

@(negedge clk);

stall = 1'b1;
flush = 1'b1;

@(posedge clk);
#1;

check(
    ex_resource_mask === 9'b0 &&
    ex_valid === 1'b0,
    "T60_RESOURCE_MASK_FLUSH"
);

// T61: Invalid instruction

@(negedge clk);

stall    = 1'b0;
flush    = 1'b0;
id_valid = 1'b0;

id_resource_mask = 9'b111111111;

@(posedge clk);
#1;

check(
    ex_resource_mask === 9'b0 &&
    ex_valid === 1'b0,
    "T61_RESOURCE_MASK_INVALID"
);

// T62: Illegal instruction

@(negedge clk);

id_valid   = 1'b1;
id_illegal = 1'b1;

id_resource_mask = 9'b111111111;

@(posedge clk);
#1;

check(
    ex_resource_mask === 9'b0 &&
    ex_valid === 1'b1 &&
    ex_illegal === 1'b1,
    "T62_RESOURCE_MASK_ILLEGAL"
);

// T63: Recover with load instruction

@(negedge clk);

id_illegal = 1'b0;

id_resource_mask = 9'b101011010;

@(posedge clk);
#1;

check(
    ex_resource_mask === 9'b101011010,
    "T63_RESOURCE_MASK_RECOVERY"
);

// T64: Asynchronous reset

@(negedge clk);

rst_n = 1'b0;

#1;

check(
    ex_resource_mask === 9'b0,
    "T64_RESOURCE_MASK_RESET"
);

// T65: NOP remains valid with zero mask

@(negedge clk);

rst_n          = 1'b1;
id_valid       = 1'b1;
id_illegal     = 1'b0;
id_instruction = 32'h00000013;

id_resource_mask = 9'b0;

id_rd_addr   = 5'd0;
id_reg_write = 1'b1;
id_mem_read  = 1'b0;
id_mem_write = 1'b0;
id_branch    = 1'b0;
id_jump      = 1'b0;
id_jalr      = 1'b0;

@(posedge clk);
#1;

check(
    ex_resource_mask === 9'b0 &&
    ex_valid === 1'b1 &&
    ex_instruction === 32'h00000013,
    "T65_NOP_RESOURCE_MASK"
);


        // =====================================
        // VERIFICATION SUMMARY
        // =====================================

        $display("==============================");
        $display(" PARTITIONED ID/EX SUMMARY");
        $display("==============================");

        $display(
            "Total Tests : %0d",
            pass_count + fail_count
        );

        $display("Passed      : %0d", pass_count);
        $display("Failed      : %0d", fail_count);

        $display("==============================");

        if (fail_count != 0)

            $fatal(
                1,
                "PARTITIONED ID/EX FAILED"
            );

        $display("PARTITIONED ID/EX PASSED");

        $finish;

    end

    initial begin

        #10000;

        $fatal(1,"TESTBENCH TIMEOUT");

    end

endmodule

