
module if_id_reg (

    // Clock and reset
    input  logic        clk,
    input  logic        rst_n,

    // Pipeline control
    input  logic        stall,
    input  logic        flush,

    // Instruction Fetch stage inputs
    input  logic        if_valid,
    input  logic [31:0] if_pc,
    input  logic [31:0] if_pc_plus4,
    input  logic [31:0] if_instruction,

    // Instruction Decode stage outputs
    output logic        id_valid,
    output logic [31:0] id_pc,
    output logic [31:0] id_pc_plus4,
    output logic [31:0] id_instruction

);

    // RISC-V canonical NOP
    localparam logic [31:0] NOP =
        32'h00000013;

    always_ff @(posedge clk or negedge rst_n) begin

        // Priority 1: Asynchronous reset
        if (!rst_n) begin

            id_valid       <= 1'b0;
            id_pc          <= 32'd0;
            id_pc_plus4    <= 32'd0;
            id_instruction <= NOP;

        end

        // Priority 2: Pipeline flush
        else if (flush) begin

            id_valid       <= 1'b0;
            id_pc          <= 32'd0;
            id_pc_plus4    <= 32'd0;
            id_instruction <= NOP;

        end

        // Priority 3: Stall
        // No assignments: retain register contents
        else if (stall) begin

            // Hold previous pipeline state

        end

        // Priority 4: Normal pipeline transfer
        else begin

            if (if_valid) begin

                id_valid       <= 1'b1;
                id_pc          <= if_pc;
                id_pc_plus4    <= if_pc_plus4;
                id_instruction <= if_instruction;

            end

            // Invalid fetch: insert bubble
            else begin

                id_valid       <= 1'b0;
                id_pc          <= 32'd0;
                id_pc_plus4    <= 32'd0;
                id_instruction <= NOP;

            end

        end

    end

endmodule

