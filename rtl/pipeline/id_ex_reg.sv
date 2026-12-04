
module id_ex_reg (

    // Clock and reset
    input logic clk,
    input logic rst_n,

    // Pipeline control
    input logic stall,
    input logic flush,

    // Decode-stage metadata
    input logic        id_valid,
    input logic        id_illegal,
    input logic [31:0] id_pc,
    input logic [31:0] id_pc_plus4,
    input logic [31:0] id_instruction,

    // Register operands
    input logic [31:0] id_rs1_data,
    input logic [31:0] id_rs2_data,
    input logic [31:0] id_imm,

    // Register addresses
    input logic [4:0] id_rs1_addr,
    input logic [4:0] id_rs2_addr,
    input logic [4:0] id_rd_addr,

    // ALU and branch control
    input logic [3:0] id_alu_ctrl,
    input logic [2:0] id_funct3,

    // Main control signals
    input logic id_reg_write,
    input logic id_mem_read,
    input logic id_mem_write,
    input logic id_branch,
    input logic id_jump,
    input logic id_jalr,

    // Multiplexer control
    input logic [1:0] id_src_a_sel,
    input logic       id_src_b_sel,
    input logic [1:0] id_wb_sel,

    // Memory control
    input logic [1:0] id_mem_size,
    input logic       id_load_unsigned,

    // Execute-stage metadata
    output logic        ex_valid,
    output logic        ex_illegal,
    output logic [31:0] ex_pc,
    output logic [31:0] ex_pc_plus4,
    output logic [31:0] ex_instruction,

    // Execute-stage operands
    output logic [31:0] ex_rs1_data,
    output logic [31:0] ex_rs2_data,
    output logic [31:0] ex_imm,

    // Execute-stage register addresses
    output logic [4:0] ex_rs1_addr,
    output logic [4:0] ex_rs2_addr,
    output logic [4:0] ex_rd_addr,

    // Execute-stage ALU and branch control
    output logic [3:0] ex_alu_ctrl,
    output logic [2:0] ex_funct3,

    // Execute-stage main control
    output logic ex_reg_write,
    output logic ex_mem_read,
    output logic ex_mem_write,
    output logic ex_branch,
    output logic ex_jump,
    output logic ex_jalr,

    // Execute-stage mux control
    output logic [1:0] ex_src_a_sel,
    output logic       ex_src_b_sel,
    output logic [1:0] ex_wb_sel,

    // Execute-stage memory control
    output logic [1:0] ex_mem_size,
    output logic       ex_load_unsigned

);

    localparam logic [31:0] NOP =
        32'h00000013;

    // Deterministic bubble contents
    // Used for reset, flush and invalid input
    task automatic insert_bubble;

        ex_valid         <= 1'b0;
        ex_illegal       <= 1'b0;

        ex_pc            <= 32'd0;
        ex_pc_plus4      <= 32'd0;
        ex_instruction   <= NOP;

        ex_rs1_data      <= 32'd0;
        ex_rs2_data      <= 32'd0;
        ex_imm           <= 32'd0;

        ex_rs1_addr      <= 5'd0;
        ex_rs2_addr      <= 5'd0;
        ex_rd_addr       <= 5'd0;

        ex_alu_ctrl      <= 4'd0;
        ex_funct3        <= 3'd0;

        ex_reg_write     <= 1'b0;
        ex_mem_read      <= 1'b0;
        ex_mem_write     <= 1'b0;
        ex_branch        <= 1'b0;
        ex_jump          <= 1'b0;
        ex_jalr          <= 1'b0;

        ex_src_a_sel     <= 2'd0;
        ex_src_b_sel     <= 1'b0;
        ex_wb_sel        <= 2'd0;

        ex_mem_size      <= 2'd2;
        ex_load_unsigned <= 1'b0;

    endtask

    always_ff @(posedge clk or negedge rst_n) begin

        // Priority 1: Reset
        if (!rst_n) begin

            insert_bubble();

        end

        // Priority 2: Flush
        else if (flush) begin

            insert_bubble();

        end

        // Priority 3: Stall
        else if (stall) begin

            // Retain previous execution-stage state

        end

        // Priority 4: Invalid decode entry
        else if (!id_valid) begin

            insert_bubble();

        end

        // Priority 5: Valid instruction transfer
        else begin

            ex_valid       <= id_valid;
            ex_illegal     <= id_illegal;

            ex_pc          <= id_pc;
            ex_pc_plus4    <= id_pc_plus4;
            ex_instruction <= id_instruction;

            ex_rs1_data    <= id_rs1_data;
            ex_rs2_data    <= id_rs2_data;
            ex_imm         <= id_imm;

            ex_rs1_addr    <= id_rs1_addr;
            ex_rs2_addr    <= id_rs2_addr;
            ex_rd_addr     <= id_rd_addr;

            ex_alu_ctrl    <= id_alu_ctrl;
            ex_funct3      <= id_funct3;

            ex_src_a_sel   <= id_src_a_sel;
            ex_src_b_sel   <= id_src_b_sel;
            ex_wb_sel      <= id_wb_sel;

            ex_mem_size      <= id_mem_size;
            ex_load_unsigned <= id_load_unsigned;

            // Prevent side effects from illegal instructions
            ex_reg_write <= id_reg_write && !id_illegal;
            ex_mem_read  <= id_mem_read  && !id_illegal;
            ex_mem_write <= id_mem_write && !id_illegal;

            ex_branch    <= id_branch && !id_illegal;
            ex_jump      <= id_jump   && !id_illegal;
            ex_jalr      <= id_jalr   && !id_illegal;

        end

    end

endmodule

