
module program_counter #(

    parameter logic [31:0] RESET_PC = 32'h00000000

)(

    input  logic        clk,
    input  logic        rst_n,

    input  logic        stall,

    input  logic        redirect_valid,
    input  logic [31:0] redirect_pc,

    output logic [31:0] pc,
    output logic [31:0] pc_plus4

);

    logic [31:0] next_pc;

    // Sequential instruction address
    assign pc_plus4 = pc + 32'd4;

    // Next PC selection
    always_comb begin

        if (redirect_valid)
            next_pc = redirect_pc;

        else if (stall)
            next_pc = pc;

        else
            next_pc = pc_plus4;

    end

    // Program Counter register
    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n)
            pc <= RESET_PC;

        else
            pc <= next_pc;

    end

endmodule

