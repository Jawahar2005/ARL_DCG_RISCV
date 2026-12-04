
module id_ex_assertions (

    input logic clk,
    input logic rst_n,

    input logic stall,
    input logic flush,

    input logic id_valid,
    input logic id_illegal,

    input logic ex_valid,
    input logic ex_illegal,

    input logic [31:0] id_pc,
    input logic [31:0] id_pc_plus4,
    input logic [31:0] id_instruction,

    input logic [31:0] id_rs1_data,
    input logic [31:0] id_rs2_data,
    input logic [31:0] id_imm,

    input logic [31:0] ex_pc,
    input logic [31:0] ex_pc_plus4,
    input logic [31:0] ex_instruction,

    input logic [31:0] ex_rs1_data,
    input logic [31:0] ex_rs2_data,
    input logic [31:0] ex_imm,

    input logic [4:0] ex_rs1_addr,
    input logic [4:0] ex_rs2_addr,
    input logic [4:0] ex_rd_addr,

    input logic [3:0] ex_alu_ctrl,
    input logic [2:0] ex_funct3,

    input logic ex_reg_write,
    input logic ex_mem_read,
    input logic ex_mem_write,
    input logic ex_branch,
    input logic ex_jump,
    input logic ex_jalr,

    input logic [1:0] ex_src_a_sel,
    input logic       ex_src_b_sel,
    input logic [1:0] ex_wb_sel,

    input logic [1:0] ex_mem_size,
    input logic       ex_load_unsigned

);

    // Complete output state
    wire [229:0] ex_state = {

        ex_valid,
        ex_illegal,

        ex_pc,
        ex_pc_plus4,
        ex_instruction,

        ex_rs1_data,
        ex_rs2_data,
        ex_imm,

        ex_rs1_addr,
        ex_rs2_addr,
        ex_rd_addr,

        ex_alu_ctrl,
        ex_funct3,

        ex_reg_write,
        ex_mem_read,
        ex_mem_write,
        ex_branch,
        ex_jump,
        ex_jalr,

        ex_src_a_sel,
        ex_src_b_sel,
        ex_wb_sel,

        ex_mem_size,
        ex_load_unsigned

    };

    // Assertion 1: Stall retains complete state
    a_stall_retention:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            (stall && !flush)

            |=> $stable(ex_state)
        )
        else $error("SVA: ID/EX stall retention failed");

    // Assertion 2: Flush clears validity
    a_flush:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            flush |=> !ex_valid
        )
        else $error("SVA: ID/EX flush failed");

    // Assertion 3: Flush overrides stall
    a_flush_priority:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            (flush && stall) |=> !ex_valid
        )
        else $error("SVA: Flush priority failed");

    // Assertion 4: Invalid entries have no side effects
    a_invalid_no_side_effect:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            !ex_valid |-> (

                !ex_reg_write &&
                !ex_mem_read  &&
                !ex_mem_write &&
                !ex_branch    &&
                !ex_jump      &&
                !ex_jalr

            )
        )
        else $error("SVA: Invalid entry side effect");

    // Assertion 5: Illegal instruction suppression
    a_illegal_no_side_effect:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            (ex_valid && ex_illegal) |-> (

                !ex_reg_write &&
                !ex_mem_read  &&
                !ex_mem_write &&
                !ex_branch    &&
                !ex_jump      &&
                !ex_jalr

            )
        )
        else $error("SVA: Illegal instruction side effect");

    // Assertion 6: Metadata transfer
    a_metadata_transfer:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            (!stall && !flush && id_valid)

            |=> (

                ex_valid &&
                ex_illegal == $past(id_illegal) &&
                ex_pc == $past(id_pc) &&
                ex_pc_plus4 == $past(id_pc_plus4) &&
                ex_instruction == $past(id_instruction)

            )
        )
        else $error("SVA: Metadata transfer failed");

    // Assertion 7: Operand transfer
    a_operand_transfer:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            (!stall && !flush && id_valid)

            |=> (

                ex_rs1_data == $past(id_rs1_data) &&
                ex_rs2_data == $past(id_rs2_data) &&
                ex_imm == $past(id_imm)

            )
        )
        else $error("SVA: Operand transfer failed");

    // Assertion 8: Invalid decode creates bubble
    a_invalid_decode:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            (!stall && !flush && !id_valid)

            |=> !ex_valid
        )
        else $error("SVA: Bubble insertion failed");

    // Protocol coverage
    c_stall:

        cover property (
            @(posedge clk)
            disable iff (!rst_n)
            stall && !flush
        );

    c_flush:

        cover property (
            @(posedge clk)
            disable iff (!rst_n)
            flush
        );

    c_flush_stall:

        cover property (
            @(posedge clk)
            disable iff (!rst_n)
            flush && stall
        );

    c_illegal:

        cover property (
            @(posedge clk)
            disable iff (!rst_n)
            ex_valid && ex_illegal
        );

    c_store:

        cover property (
            @(posedge clk)
            disable iff (!rst_n)
            ex_valid && ex_mem_write
        );

    c_load:

        cover property (
            @(posedge clk)
            disable iff (!rst_n)
            ex_valid && ex_mem_read
        );

endmodule

// Bind assertions to ID/EX register
bind id_ex_reg
    id_ex_assertions id_ex_sva_inst (.*);

