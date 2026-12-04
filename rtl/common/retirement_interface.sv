
module retirement_interface (

    input logic clk,
    input logic rst_n,

    // Execution-stage qualification
    input logic ex_valid,
    input logic ex_commit,
    input logic ex_fault,

    // Instruction information
    input logic [31:0] ex_pc,
    input logic [31:0] ex_instruction,

    // Control-flow information
    input logic ex_redirect_valid,
    input logic [31:0] ex_redirect_pc,

    // Architectural writeback
    input logic ex_reg_write,
    input logic [4:0] ex_rd_addr,
    input logic [31:0] ex_wb_data,

    // Memory transaction information
    input logic ex_mem_read,
    input logic ex_mem_write,
    input logic [1:0] ex_mem_size,

    input logic [31:0] ex_mem_addr,
    input logic [31:0] ex_mem_rdata,
    input logic [31:0] ex_mem_wdata,

    // Retirement outputs
    output logic retire_valid,
    output logic [63:0] retire_order,

    output logic [31:0] retire_pc,
    output logic [31:0] retire_instr,
    output logic [31:0] retire_next_pc,

    output logic retire_reg_write,
    output logic [4:0] retire_rd,
    output logic [31:0] retire_rd_data,

    output logic retire_mem_read,
    output logic retire_mem_write,

    output logic [31:0] retire_mem_addr,
    output logic [31:0] retire_mem_rdata,
    output logic [31:0] retire_mem_wdata,

    output logic [3:0] retire_mem_rmask,
    output logic [3:0] retire_mem_wmask,

    output logic [63:0] instruction_count

);

    logic [3:0] byte_mask;
    logic [31:0] data_mask;
    logic [4:0] byte_shift;

    // =====================================
    // 1. RETIREMENT QUALIFICATION
    // =====================================

    assign retire_valid =

        rst_n &&
        ex_valid &&
        ex_commit &&
        !ex_fault;

    // =====================================
    // 2. INSTRUCTION ORDER COUNTER
    // =====================================

    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n)

            instruction_count <= 64'd0;

        else if (retire_valid)

            instruction_count <=
                instruction_count + 64'd1;

    end

    assign retire_order = instruction_count;

    // =====================================
    // 3. MEMORY BYTE MASK GENERATION
    // =====================================

    always_comb begin

        byte_mask = 4'b0000;
        data_mask = 32'd0;

        byte_shift = {ex_mem_addr[1:0], 3'b000};

        case (ex_mem_size)

            2'd0: begin

                byte_mask =
                    4'b0001 << ex_mem_addr[1:0];

                data_mask = 32'h000000FF;

            end

            2'd1: begin

                byte_mask =
                    4'b0011 << ex_mem_addr[1:0];

                data_mask = 32'h0000FFFF;

            end

            2'd2: begin

                byte_mask = 4'b1111;

                data_mask = 32'hFFFFFFFF;

            end

            default: begin

                byte_mask = 4'b0000;
                data_mask = 32'd0;

            end

        endcase

    end

    // =====================================
    // 4. ARCHITECTURAL RETIREMENT RECORD
    // =====================================

    always_comb begin

        // Deterministic inactive outputs

        retire_pc      = 32'd0;
        retire_instr   = 32'd0;
        retire_next_pc = 32'd0;

        retire_reg_write = 1'b0;
        retire_rd        = 5'd0;
        retire_rd_data   = 32'd0;

        retire_mem_read  = 1'b0;
        retire_mem_write = 1'b0;

        retire_mem_addr  = 32'd0;
        retire_mem_rdata = 32'd0;
        retire_mem_wdata = 32'd0;

        retire_mem_rmask = 4'b0000;
        retire_mem_wmask = 4'b0000;

        if (retire_valid) begin

            // Instruction identity

            retire_pc    = ex_pc;
            retire_instr = ex_instruction;

            // Architectural next PC

            retire_next_pc =

                ex_redirect_valid ?

                ex_redirect_pc :

                ex_pc + 32'd4;

            // Architectural register write

            if (ex_reg_write &&
                ex_rd_addr != 5'd0) begin

                retire_reg_write = 1'b1;

                retire_rd = ex_rd_addr;

                retire_rd_data = ex_wb_data;

            end

            // Load transaction

            if (ex_mem_read) begin

                retire_mem_read = 1'b1;

                retire_mem_addr =

                    {ex_mem_addr[31:2], 2'b00};

                retire_mem_rmask = byte_mask;

                retire_mem_rdata =

                    (ex_mem_rdata & data_mask)
                    << byte_shift;

            end

            // Store transaction

            if (ex_mem_write) begin

                retire_mem_write = 1'b1;

                retire_mem_addr =

                    {ex_mem_addr[31:2], 2'b00};

                retire_mem_wmask = byte_mask;

                retire_mem_wdata =

                    (ex_mem_wdata & data_mask)
                    << byte_shift;

            end

        end

    end

endmodule

