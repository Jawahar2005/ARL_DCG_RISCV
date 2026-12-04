
`timescale 1ns/1ps

module id_ex_reg_tb;

    logic clk;
    logic rst_n;
    logic stall;
    logic flush;

    int pass_count = 0;
    int fail_count = 0;

    localparam logic [31:0] NOP =
        32'h00000013;

    // Complete pipeline state
    typedef struct packed {

        logic valid;
        logic illegal;

        logic [31:0] pc;
        logic [31:0] pc_plus4;
        logic [31:0] instruction;

        logic [31:0] rs1_data;
        logic [31:0] rs2_data;
        logic [31:0] imm;

        logic [4:0] rs1_addr;
        logic [4:0] rs2_addr;
        logic [4:0] rd_addr;

        logic [3:0] alu_ctrl;
        logic [2:0] funct3;

        logic reg_write;
        logic mem_read;
        logic mem_write;
        logic branch;
        logic jump;
        logic jalr;

        logic [1:0] src_a_sel;
        logic       src_b_sel;
        logic [1:0] wb_sel;

        logic [1:0] mem_size;
        logic       load_unsigned;

    } pipeline_state_t;

    pipeline_state_t id_state;
    pipeline_state_t ex_state;

    pipeline_state_t bubble;
    pipeline_state_t expected;

    pipeline_state_t r_type;
    pipeline_state_t i_type;
    pipeline_state_t load_type;
    pipeline_state_t store_type;
    pipeline_state_t branch_type;
    pipeline_state_t lui_type;
    pipeline_state_t auipc_type;
    pipeline_state_t jal_type;
    pipeline_state_t jalr_type;
    pipeline_state_t illegal_type;
    pipeline_state_t nop_type;
    pipeline_state_t temp_state;

    // Device under test
    id_ex_reg dut (

        .clk(clk),
        .rst_n(rst_n),
        .stall(stall),
        .flush(flush),

        .id_valid(id_state.valid),
        .id_illegal(id_state.illegal),

        .id_pc(id_state.pc),
        .id_pc_plus4(id_state.pc_plus4),
        .id_instruction(id_state.instruction),

        .id_rs1_data(id_state.rs1_data),
        .id_rs2_data(id_state.rs2_data),
        .id_imm(id_state.imm),

        .id_rs1_addr(id_state.rs1_addr),
        .id_rs2_addr(id_state.rs2_addr),
        .id_rd_addr(id_state.rd_addr),

        .id_alu_ctrl(id_state.alu_ctrl),
        .id_funct3(id_state.funct3),

        .id_reg_write(id_state.reg_write),
        .id_mem_read(id_state.mem_read),
        .id_mem_write(id_state.mem_write),
        .id_branch(id_state.branch),
        .id_jump(id_state.jump),
        .id_jalr(id_state.jalr),

        .id_src_a_sel(id_state.src_a_sel),
        .id_src_b_sel(id_state.src_b_sel),
        .id_wb_sel(id_state.wb_sel),

        .id_mem_size(id_state.mem_size),
        .id_load_unsigned(id_state.load_unsigned),

        .ex_valid(ex_state.valid),
        .ex_illegal(ex_state.illegal),

        .ex_pc(ex_state.pc),
        .ex_pc_plus4(ex_state.pc_plus4),
        .ex_instruction(ex_state.instruction),

        .ex_rs1_data(ex_state.rs1_data),
        .ex_rs2_data(ex_state.rs2_data),
        .ex_imm(ex_state.imm),

        .ex_rs1_addr(ex_state.rs1_addr),
        .ex_rs2_addr(ex_state.rs2_addr),
        .ex_rd_addr(ex_state.rd_addr),

        .ex_alu_ctrl(ex_state.alu_ctrl),
        .ex_funct3(ex_state.funct3),

        .ex_reg_write(ex_state.reg_write),
        .ex_mem_read(ex_state.mem_read),
        .ex_mem_write(ex_state.mem_write),
        .ex_branch(ex_state.branch),
        .ex_jump(ex_state.jump),
        .ex_jalr(ex_state.jalr),

        .ex_src_a_sel(ex_state.src_a_sel),
        .ex_src_b_sel(ex_state.src_b_sel),
        .ex_wb_sel(ex_state.wb_sel),

        .ex_mem_size(ex_state.mem_size),
        .ex_load_unsigned(ex_state.load_unsigned)

    );

    // Clock generation: 100 MHz
    initial clk = 0;

    always #5 clk = ~clk;

    // Construct a basic valid instruction entry
    function automatic pipeline_state_t make_entry(

        input logic [31:0] pc,
        input logic [31:0] instruction

    );

        pipeline_state_t entry;

        entry = '0;

        entry.valid       = 1;
        entry.pc          = pc;
        entry.pc_plus4    = pc + 32'd4;
        entry.instruction = instruction;

        entry.rs1_addr = instruction[19:15];
        entry.rs2_addr = instruction[24:20];
        entry.rd_addr  = instruction[11:7];

        entry.funct3   = instruction[14:12];
        entry.mem_size = 2'd2;

        return entry;

    endfunction

    // Compare the complete pipeline state
    task automatic check_state(

        input pipeline_state_t exp_state,
        input string test_name

    );

        if (ex_state === exp_state) begin

            pass_count++;

            $display(
                "PASS: %s VALID=%b PC=%h INSTR=%h",
                test_name,
                ex_state.valid,
                ex_state.pc,
                ex_state.instruction
            );

        end
        else begin

            fail_count++;

            $error("FAIL: %s", test_name);

            $display("Expected = %h", exp_state);
            $display("Actual   = %h", ex_state);

            $display(
                "Mismatch = %h",
                exp_state ^ ex_state
            );

        end

    endtask

    // Drive inputs and verify after rising edge
    task automatic drive_and_check(

        input pipeline_state_t new_state,
        input logic stall_in,
        input logic flush_in,
        input pipeline_state_t exp_state,
        input string test_name

    );

        @(negedge clk);

        id_state = new_state;
        stall    = stall_in;
        flush    = flush_in;

        @(posedge clk);
        #1;

        check_state(exp_state, test_name);

    endtask

    initial begin

        rst_n = 1;
        stall = 0;
        flush = 0;

        // Verify testbench structure width
        if ($bits(pipeline_state_t) != 230)
            $fatal(1, "Incorrect pipeline state width");

        // Expected bubble
        bubble = '0;

        bubble.instruction = NOP;
        bubble.mem_size    = 2'd2;

        id_state = bubble;

        // ==============================
        // Prepare instruction test vectors
        // ==============================

        // ADD x3, x1, x2
        r_type = make_entry(
            32'h00000100,
            32'h002081B3
        );

        r_type.rs1_data  = 10;
        r_type.rs2_data  = 20;
        r_type.reg_write = 1;
        r_type.alu_ctrl  = 4'h0;

        // ADDI x5, x1, 10
        i_type = make_entry(
            32'h00000104,
            32'h00A08293
        );

        i_type.rs1_data  = 20;
        i_type.imm       = 10;
        i_type.reg_write = 1;
        i_type.src_b_sel = 1;

        // LW x5, 4(x1)
        load_type = make_entry(
            32'h00000108,
            32'h0040A283
        );

        load_type.rs1_data  = 32'h100;
        load_type.imm       = 4;
        load_type.reg_write = 1;
        load_type.mem_read  = 1;
        load_type.src_b_sel = 1;
        load_type.wb_sel    = 2'd1;

        // SW x3, 8(x1)
        store_type = make_entry(
            32'h0000010C,
            32'h0030A423
        );

        store_type.rs1_data  = 32'h100;
        store_type.rs2_data  = 30;
        store_type.imm       = 8;
        store_type.mem_write = 1;
        store_type.src_b_sel = 1;

        // BEQ x1, x2, +8
        branch_type = make_entry(
            32'h00000110,
            32'h00208463
        );

        branch_type.rs1_data = 10;
        branch_type.rs2_data = 10;
        branch_type.imm      = 8;
        branch_type.branch   = 1;
        branch_type.alu_ctrl = 4'h1;

        // LUI x5, 0x12345
        lui_type = make_entry(
            32'h00000114,
            32'h123452B7
        );

        lui_type.imm       = 32'h12345000;
        lui_type.reg_write = 1;
        lui_type.alu_ctrl  = 4'hA;
        lui_type.src_a_sel = 2'd2;
        lui_type.src_b_sel = 1;
        lui_type.wb_sel    = 2'd3;

        // AUIPC x5, 0x12345
        auipc_type = make_entry(
            32'h00000118,
            32'h12345297
        );

        auipc_type.imm       = 32'h12345000;
        auipc_type.reg_write = 1;
        auipc_type.src_a_sel = 2'd1;
        auipc_type.src_b_sel = 1;

        // JAL x1, +16
        jal_type = make_entry(
            32'h0000011C,
            32'h010000EF
        );

        jal_type.imm       = 16;
        jal_type.reg_write = 1;
        jal_type.jump      = 1;
        jal_type.src_a_sel = 2'd1;
        jal_type.src_b_sel = 1;
        jal_type.wb_sel    = 2'd2;

        // JALR x1, 0(x5)
        jalr_type = make_entry(
            32'h00000120,
            32'h000280E7
        );

        jalr_type.rs1_data  = 32'h200;
        jalr_type.reg_write = 1;
        jalr_type.jump      = 1;
        jalr_type.jalr      = 1;
        jalr_type.src_b_sel = 1;
        jalr_type.wb_sel    = 2'd2;

        // Canonical NOP
        nop_type = make_entry(
            32'h00000124,
            NOP
        );

        nop_type.reg_write = 1;
        nop_type.src_b_sel = 1;

        // Illegal instruction with deliberately
        // asserted side-effect controls
        illegal_type = make_entry(
            32'h00000128,
            32'hFFFFFFFF
        );

        illegal_type.illegal   = 1;
        illegal_type.reg_write = 1;
        illegal_type.mem_read  = 1;
        illegal_type.mem_write = 1;
        illegal_type.branch    = 1;
        illegal_type.jump      = 1;
        illegal_type.jalr      = 1;

        // ==============================
        // Test 1: Asynchronous reset
        // ==============================

        #2;
        rst_n = 0;
        #1;

        check_state(
            bubble,
            "INITIAL_ASYNC_RESET"
        );

        @(negedge clk);
        rst_n = 1;

        // ==============================
        // Tests 2-10: Instruction transfers
        // ==============================

        drive_and_check(
            r_type, 0, 0, r_type,
            "R_TYPE_TRANSFER"
        );

        drive_and_check(
            i_type, 0, 0, i_type,
            "I_TYPE_TRANSFER"
        );

        drive_and_check(
            load_type, 0, 0, load_type,
            "LOAD_TRANSFER"
        );

        drive_and_check(
            store_type, 0, 0, store_type,
            "STORE_TRANSFER"
        );

        drive_and_check(
            branch_type, 0, 0, branch_type,
            "BRANCH_TRANSFER"
        );

        drive_and_check(
            lui_type, 0, 0, lui_type,
            "LUI_TRANSFER"
        );

        drive_and_check(
            auipc_type, 0, 0, auipc_type,
            "AUIPC_TRANSFER"
        );

        drive_and_check(
            jal_type, 0, 0, jal_type,
            "JAL_TRANSFER"
        );

        drive_and_check(
            jalr_type, 0, 0, jalr_type,
            "JALR_TRANSFER"
        );

        // ==============================
        // Tests 11-14: Stall handling
        // ==============================

        drive_and_check(
            r_type, 1, 0, jalr_type,
            "SINGLE_CYCLE_STALL"
        );

        drive_and_check(
            load_type, 1, 0, jalr_type,
            "MULTI_CYCLE_STALL"
        );

        drive_and_check(
            bubble, 1, 0, jalr_type,
            "STALL_WITH_INVALID_INPUT"
        );

        drive_and_check(
            store_type, 0, 0, store_type,
            "STALL_RELEASE"
        );

        // ==============================
        // Tests 15-19: Flush handling
        // ==============================

        drive_and_check(
            r_type, 0, 1, bubble,
            "FLUSH_STORE_ENTRY"
        );

        drive_and_check(
            load_type, 0, 1, bubble,
            "REPEATED_FLUSH"
        );

        drive_and_check(
            branch_type, 0, 0, branch_type,
            "RECOVERY_AFTER_FLUSH"
        );

        drive_and_check(
            jal_type, 1, 1, bubble,
            "FLUSH_OVERRIDES_STALL"
        );

        drive_and_check(
            r_type, 1, 0, bubble,
            "STALL_RETAINS_BUBBLE"
        );

        // ==============================
        // Tests 20-23: Validity and NOP
        // ==============================

        drive_and_check(
            nop_type, 0, 0, nop_type,
            "VALID_NOP_TRANSFER"
        );

        temp_state = store_type;
        temp_state.valid = 0;

        drive_and_check(
            temp_state, 0, 0, bubble,
            "INVALID_INPUT_SUPPRESSION"
        );

        drive_and_check(
            bubble, 0, 0, bubble,
            "CONSECUTIVE_BUBBLE"
        );

        drive_and_check(
            r_type, 0, 0, r_type,
            "VALID_AFTER_BUBBLE"
        );

        // ==============================
        // Tests 24-26: Illegal instruction
        // ==============================

        expected = illegal_type;

        expected.reg_write = 0;
        expected.mem_read  = 0;
        expected.mem_write = 0;
        expected.branch    = 0;
        expected.jump      = 0;
        expected.jalr      = 0;

        drive_and_check(
            illegal_type, 0, 0, expected,
            "ILLEGAL_SIDE_EFFECT_SUPPRESSION"
        );

        drive_and_check(
            r_type, 1, 0, expected,
            "ILLEGAL_ENTRY_STALL_RETENTION"
        );

        drive_and_check(
            i_type, 0, 0, i_type,
            "RECOVERY_AFTER_ILLEGAL"
        );

        // ==============================
        // Tests 27-31: Boundary conditions
        // ==============================

        temp_state = r_type;

        temp_state.rs1_data = 32'hFFFFFFFF;
        temp_state.rs2_data = 32'h80000000;
        temp_state.imm      = 32'hFFFFFFFF;

        temp_state.rs1_addr = 31;
        temp_state.rs2_addr = 31;
        temp_state.rd_addr  = 31;

        drive_and_check(
            temp_state, 0, 0, temp_state,
            "MAXIMUM_OPERAND_VALUES"
        );

        temp_state = i_type;

        temp_state.pc       = 32'hFFFFFFFC;
        temp_state.pc_plus4 = 32'h00000000;

        drive_and_check(
            temp_state, 0, 0, temp_state,
            "PC_WRAPAROUND"
        );

        temp_state = load_type;

        // LBU x5, 4(x1)
        temp_state.instruction   = 32'h0040C283;
        temp_state.funct3        = 3'b100;
        temp_state.mem_size      = 2'd0;
        temp_state.load_unsigned = 1;

        drive_and_check(
            temp_state, 0, 0, temp_state,
            "UNSIGNED_BYTE_LOAD_CONTROL"
        );

        // LH x5, 4(x1)
        temp_state.instruction   = 32'h00409283;
        temp_state.funct3        = 3'b001;
        temp_state.mem_size      = 2'd1;
        temp_state.load_unsigned = 0;

        drive_and_check(
            temp_state, 0, 0, temp_state,
            "SIGNED_HALFWORD_LOAD_CONTROL"
        );

        drive_and_check(
            temp_state, 0, 0, temp_state,
            "IDENTICAL_STATE_CAPTURE"
        );

        // ==============================
        // Tests 32-33: Clock edge behavior
        // ==============================

        expected = temp_state;

        @(negedge clk);

        id_state = jal_type;
        stall = 0;
        flush = 0;

        #1;

        check_state(
            expected,
            "NO_UPDATE_ON_FALLING_EDGE"
        );

        @(posedge clk);
        #1;

        check_state(
            jal_type,
            "RISING_EDGE_CAPTURE"
        );

        // ==============================
        // Tests 34-36: Reset priority
        // ==============================

        @(negedge clk);

        stall = 1;
        flush = 0;

        #1;
        rst_n = 0;
        #1;

        check_state(
            bubble,
            "ASYNC_RESET_DURING_STALL"
        );

        flush = 1;

        @(posedge clk);
        #1;

        check_state(
            bubble,
            "RESET_OVERRIDES_ALL"
        );

        @(negedge clk);
        rst_n = 1;

        drive_and_check(
            r_type, 0, 0, r_type,
            "RECOVERY_AFTER_RESET"
        );

        // Extra clock edge allows pending
        // concurrent assertions to complete.
        @(negedge clk);
        stall = 1;
        flush = 0;

        @(posedge clk);
        #1;

        // ==============================
        // Final verification report
        // ==============================

        $display("================================");
        $display(" ID/EX REGISTER VERIFICATION");
        $display("================================");

        $display(
            "Register Width : %0d bits",
            $bits(pipeline_state_t)
        );

        $display(
            "Total Tests    : %0d",
            pass_count + fail_count
        );

        $display("Passed         : %0d", pass_count);
        $display("Failed         : %0d", fail_count);

        $display("================================");

        if (fail_count != 0)
            $fatal(1, "ID/EX verification failed");

        $finish;

    end

endmodule

