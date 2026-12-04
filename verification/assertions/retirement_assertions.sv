
module retirement_assertions (

    input logic clk,
    input logic rst_n,

    input logic ex_valid,
    input logic ex_commit,
    input logic ex_fault,

    input logic [31:0] ex_pc,
    input logic [31:0] ex_instruction,

    input logic ex_redirect_valid,
    input logic [31:0] ex_redirect_pc,

    input logic ex_reg_write,
    input logic [4:0] ex_rd_addr,
    input logic [31:0] ex_wb_data,

    input logic ex_mem_read,
    input logic ex_mem_write,
    input logic [1:0] ex_mem_size,
    input logic [31:0] ex_mem_addr,

    input logic retire_valid,
    input logic [63:0] retire_order,

    input logic [31:0] retire_pc,
    input logic [31:0] retire_instr,
    input logic [31:0] retire_next_pc,

    input logic retire_reg_write,
    input logic [4:0] retire_rd,
    input logic [31:0] retire_rd_data,

    input logic retire_mem_read,
    input logic retire_mem_write,

    input logic [3:0] retire_mem_rmask,
    input logic [3:0] retire_mem_wmask,

    input logic [63:0] instruction_count

);

    // A01: Retirement qualification

    a_retire_qualification:

    assert property (

        @(posedge clk)
        disable iff (!rst_n)

        retire_valid ==
        (ex_valid && ex_commit && !ex_fault)

    ) else $error("Retirement qualification failed");

    // A02: Counter increment

    a_counter_increment:

    assert property (

        @(posedge clk)
        disable iff (!rst_n)

        retire_valid |=>

        instruction_count ==
        $past(instruction_count) + 64'd1

    ) else $error("Retirement counter failed");

    // A03: Counter hold

    a_counter_hold:

    assert property (

        @(posedge clk)
        disable iff (!rst_n)

        !retire_valid |=>
        $stable(instruction_count)

    ) else $error("Unexpected counter increment");

    // A04: Retirement order

    a_retire_order:

    assert property (

        @(posedge clk)
        disable iff (!rst_n)

        retire_valid |->
        retire_order == instruction_count

    ) else $error("Retirement order mismatch");

    // A05: Instruction identity

    a_instruction_identity:

    assert property (

        @(posedge clk)
        disable iff (!rst_n)

        retire_valid |->

        retire_pc == ex_pc &&
        retire_instr == ex_instruction

    ) else $error("Instruction identity mismatch");

    // A06: Sequential next PC

    a_sequential_pc:

    assert property (

        @(posedge clk)
        disable iff (!rst_n)

        (retire_valid && !ex_redirect_valid)

        |-> retire_next_pc == ex_pc + 32'd4

    ) else $error("Sequential PC mismatch");

    // A07: Redirect next PC

    a_redirect_pc:

    assert property (

        @(posedge clk)
        disable iff (!rst_n)

        (retire_valid && ex_redirect_valid)

        |-> retire_next_pc == ex_redirect_pc

    ) else $error("Redirect PC mismatch");

    // A08: Register write reporting

    a_register_write:

    assert property (

        @(posedge clk)
        disable iff (!rst_n)

        (retire_valid &&
         ex_reg_write &&
         ex_rd_addr != 0)

        |->

        retire_reg_write &&
        retire_rd == ex_rd_addr &&
        retire_rd_data == ex_wb_data

    ) else $error("Register write mismatch");

    // A09: x0 protection

    a_x0_protection:

    assert property (

        @(posedge clk)
        disable iff (!rst_n)

        (retire_valid && ex_rd_addr == 0)

        |-> !retire_reg_write

    ) else $error("Illegal x0 write reporting");

    // A10: No side effects without retirement

    a_inactive_side_effects:

    assert property (

        @(posedge clk)
        disable iff (!rst_n)

        !retire_valid |->

        !retire_reg_write &&
        !retire_mem_read &&
        !retire_mem_write &&
        retire_mem_rmask == 0 &&
        retire_mem_wmask == 0

    ) else $error("Invalid retirement side effects");

    // A11: Load and store mutual exclusion

    a_memory_exclusion:

    assert property (

        @(posedge clk)
        disable iff (!rst_n)

        !(retire_mem_read && retire_mem_write)

    ) else $error("Simultaneous load and store");

    // A12: Read mask qualification

    a_read_mask:

    assert property (

        @(posedge clk)
        disable iff (!rst_n)

        retire_mem_read == (|retire_mem_rmask)

    ) else $error("Read mask mismatch");

    // A13: Write mask qualification

    a_write_mask:

    assert property (

        @(posedge clk)
        disable iff (!rst_n)

        retire_mem_write == (|retire_mem_wmask)

    ) else $error("Write mask mismatch");

    // A14: Committed memory access alignment

    a_memory_alignment:

    assert property (

        @(posedge clk)
        disable iff (!rst_n)

        (retire_valid &&
         (ex_mem_read || ex_mem_write))

        |->

        (
            (ex_mem_size == 2'd0) ||

            (ex_mem_size == 2'd1 &&
             ex_mem_addr[0] == 0) ||

            (ex_mem_size == 2'd2 &&
             ex_mem_addr[1:0] == 0)
        )

    ) else $error("Invalid committed memory access");

    // =====================================
    // FUNCTIONAL COVERAGE
    // =====================================

    c_retirement:

    cover property (

        @(posedge clk)
        disable iff (!rst_n)

        retire_valid

    );

    c_register_write:

    cover property (

        @(posedge clk)
        disable iff (!rst_n)

        retire_valid && retire_reg_write

    );

    c_load:

    cover property (

        @(posedge clk)
        disable iff (!rst_n)

        retire_valid && retire_mem_read

    );

    c_store:

    cover property (

        @(posedge clk)
        disable iff (!rst_n)

        retire_valid && retire_mem_write

    );

    c_redirect:

    cover property (

        @(posedge clk)
        disable iff (!rst_n)

        retire_valid && ex_redirect_valid

    );

    c_fault_suppression:

    cover property (

        @(posedge clk)
        disable iff (!rst_n)

        ex_valid && ex_fault && !retire_valid

    );

endmodule

bind retirement_interface
    retirement_assertions
    u_retirement_assertions (.*);

