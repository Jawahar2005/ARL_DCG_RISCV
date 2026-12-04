
module register_file (

    input  logic        clk,
    input  logic        rst_n,

    input  logic        write_en,

    input  logic [4:0]  rs1_addr,
    input  logic [4:0]  rs2_addr,
    input  logic [4:0]  rd_addr,

    input  logic [31:0] write_data,

    output logic [31:0] rs1_data,
    output logic [31:0] rs2_data
);

    // Register storage
    logic [31:0] regs [0:31];

    // Synchronous write and asynchronous reset
    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            for (int i = 0; i < 32; i++) begin
                regs[i] <= 32'd0;
            end

        end
        else if (write_en && (rd_addr != 5'd0)) begin

            regs[rd_addr] <= write_data;

        end

    end

    // Asynchronous read port 1
    assign rs1_data = (rs1_addr == 5'd0)
                      ? 32'd0 : regs[rs1_addr];

    // Asynchronous read port 2
    assign rs2_data = (rs2_addr == 5'd0)
                      ? 32'd0 : regs[rs2_addr];

endmodule

