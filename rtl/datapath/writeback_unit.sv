
module writeback_unit (

    // Execution stage control
    input  logic        ex_valid,
    input  logic        ex_commit,
    input  logic        reg_write,
    input  logic        exception,

    // Writeback selection
    input  logic [1:0]  wb_sel,

    // Destination register
    input  logic [4:0]  rd_addr,

    // Writeback data sources
    input  logic [31:0] alu_result,
    input  logic [31:0] mem_read_data,
    input  logic [31:0] pc_plus4,
    input  logic [31:0] imm_out,

    // Register file writeback interface
    output logic        wb_we,
    output logic [4:0]  wb_rd,
    output logic [31:0] wb_data

);

    // Writeback source encoding
    localparam WB_ALU = 2'b00,
               WB_MEM = 2'b01,
               WB_PC4 = 2'b10,
               WB_IMM = 2'b11;

    // Writeback data selection
    always_comb begin

        case (wb_sel)

            WB_ALU: begin
                wb_data = alu_result;
            end

            WB_MEM: begin
                wb_data = mem_read_data;
            end

            WB_PC4: begin
                wb_data = pc_plus4;
            end

            WB_IMM: begin
                wb_data = imm_out;
            end

            default: begin
                wb_data = 32'd0;
            end

        endcase

    end

    // Destination register forwarding
    assign wb_rd = rd_addr;

    // Architectural write qualification
    assign wb_we =
        ex_valid       &&
        ex_commit      &&
        reg_write      &&
        !exception     &&
        (rd_addr != 5'd0);

endmodule

