
module id_ex_partitioned (

    input logic clk,
    input logic rst_n,

    input logic stall,
    input logic flush,

    // Independent payload bank enables
    input logic rs1_en,
    input logic rs2_en,
    input logic imm_en,
    input logic rd_en,

    input logic rs1_clk,
    input logic rs2_clk,
    input logic imm_clk,
    input logic rd_clk,

    // ID-stage metadata
    input logic id_valid,
    input logic id_illegal,
    input logic [8:0] id_resource_mask,
    input logic [31:0] id_pc,
    input logic [31:0] id_pc_plus4,
    input logic [31:0] id_instruction,

    // ID-stage payload
    input logic [31:0] id_rs1_data,
    input logic [31:0] id_rs2_data,
    input logic [31:0] id_imm,

    input logic [4:0] id_rs1_addr,
    input logic [4:0] id_rs2_addr,
    input logic [4:0] id_rd_addr,

    // ID-stage control
    input logic [3:0] id_alu_ctrl,
    input logic [2:0] id_funct3,

    input logic id_reg_write,
    input logic id_mem_read,
    input logic id_mem_write,
    input logic id_branch,
    input logic id_jump,
    input logic id_jalr,

    input logic [1:0] id_src_a_sel,
    input logic id_src_b_sel,

    input logic [1:0] id_wb_sel,
    input logic [1:0] id_mem_size,
    input logic id_load_unsigned,

    // EX-stage metadata
    output logic ex_valid,
    output logic ex_illegal,
    output logic [8:0] ex_resource_mask,

    output logic [31:0] ex_pc,
    output logic [31:0] ex_pc_plus4,
    output logic [31:0] ex_instruction,

    // EX-stage payload
    output logic [31:0] ex_rs1_data,
    output logic [31:0] ex_rs2_data,
    output logic [31:0] ex_imm,

    output logic [4:0] ex_rs1_addr,
    output logic [4:0] ex_rs2_addr,
    output logic [4:0] ex_rd_addr,

    // EX-stage control
    output logic [3:0] ex_alu_ctrl,
    output logic [2:0] ex_funct3,

    output logic ex_reg_write,
    output logic ex_mem_read,
    output logic ex_mem_write,
    output logic ex_branch,
    output logic ex_jump,
    output logic ex_jalr,

    output logic [1:0] ex_src_a_sel,
    output logic ex_src_b_sel,

    output logic [1:0] ex_wb_sel,
    output logic [1:0] ex_mem_size,
    output logic ex_load_unsigned

);

    localparam logic [31:0] NOP =
        32'h00000013;

    logic payload_capture;

    // =====================================
    // 1. COMMON PAYLOAD AUTHORIZATION
    // =====================================

    assign payload_capture =

        rst_n       &&
        id_valid    &&
        !id_illegal &&
        !stall      &&
        !flush;

    // =====================================
    // 2. RS1 OPERAND BANK
    // =====================================

    always_ff @(posedge rs1_clk or negedge rst_n) begin

        if (!rst_n)

            ex_rs1_data <= 32'd0;

        else if (rs1_en && payload_capture)

            ex_rs1_data <= id_rs1_data;

    end

    // =====================================
    // 3. RS2 / STORE DATA BANK
    // =====================================

    always_ff @(posedge rs2_clk or negedge rst_n) begin

        if (!rst_n)

            ex_rs2_data <= 32'd0;

        else if ( rs2_en && payload_capture)

            ex_rs2_data <= id_rs2_data;

    end

    // =====================================
    // 4. IMMEDIATE BANK
    // =====================================

    always_ff @(posedge imm_clk or negedge rst_n) begin

        if (!rst_n)

            ex_imm <= 32'd0;

        else if (imm_en && payload_capture)

            ex_imm <= id_imm;

    end

    // =====================================
    // 5. DESTINATION REGISTER BANK
    // =====================================

    always_ff @(posedge rd_clk or negedge rst_n) begin

        if (!rst_n)

            ex_rd_addr <= 5'd0;

        else if (rd_en && payload_capture)

            ex_rd_addr <= id_rd_addr;

    end

    // =====================================
    // 6. ESSENTIAL METADATA BUBBLE
    // =====================================

    task automatic insert_bubble();

        ex_valid       <= 1'b0;
        ex_illegal     <= 1'b0;

        ex_pc          <= 32'd0;
        ex_pc_plus4    <= 32'd0;
        ex_instruction <= NOP;

        ex_rs1_addr    <= 5'd0;
        ex_rs2_addr    <= 5'd0;

        ex_alu_ctrl    <= 4'd0;
        ex_funct3      <= 3'd0;

        ex_reg_write   <= 1'b0;
        ex_mem_read    <= 1'b0;
        ex_mem_write   <= 1'b0;
        ex_branch      <= 1'b0;
        ex_jump        <= 1'b0;
        ex_jalr        <= 1'b0;
	
	ex_resource_mask <= 9'b0;
        ex_src_a_sel   <= 2'd0;
        ex_src_b_sel   <= 1'b0;

        ex_wb_sel      <= 2'd0;
        ex_mem_size    <= 2'd2;

        ex_load_unsigned <= 1'b0;

    endtask

    // =====================================
    // 7. ESSENTIAL METADATA AND CONTROL
    // =====================================

    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            insert_bubble();

        end
        else if (flush) begin

            insert_bubble();

        end
        else if (stall) begin

            // Retain current metadata.

        end
        else if (!id_valid) begin

            insert_bubble();

        end
        else begin

            ex_valid   <= id_valid;
            ex_illegal <= id_illegal;

            ex_pc          <= id_pc;
            ex_pc_plus4    <= id_pc_plus4;
            ex_instruction <= id_instruction;

            ex_rs1_addr <= id_rs1_addr;
            ex_rs2_addr <= id_rs2_addr;

            ex_alu_ctrl <= id_alu_ctrl;
            ex_funct3   <= id_funct3;

            // Illegal instructions must not
            // generate architectural side effects.

            ex_reg_write <=
                id_reg_write && !id_illegal && (id_rd_addr != 5'd0);

            ex_mem_read <=
                id_mem_read && !id_illegal;

            ex_mem_write <=
                id_mem_write && !id_illegal;

            ex_branch <=
                id_branch && !id_illegal;

            ex_jump <=
                id_jump && !id_illegal;

            ex_jalr <=
                id_jalr && !id_illegal;

            ex_src_a_sel <= id_src_a_sel;
            ex_src_b_sel <= id_src_b_sel;

            ex_wb_sel   <= id_wb_sel;
            ex_mem_size <= id_mem_size;

            ex_load_unsigned <=
                id_load_unsigned;
	    
             ex_resource_mask <= id_illegal ? 9'b0 : id_resource_mask;

        end

    end

endmodule

