
module immediate_generator (

    input  logic [31:0] instruction,
    input  logic [2:0]  imm_sel,

    output logic [31:0] imm_out
);

    localparam IMM_I = 3'b000,
               IMM_S = 3'b001,
               IMM_B = 3'b010,
               IMM_U = 3'b011,
               IMM_J = 3'b100;

    always_comb begin

        case (imm_sel)

            // I-type immediate
            IMM_I: begin

                imm_out = {
                    {20{instruction[31]}},
                    instruction[31:20]
                };

            end

            // S-type immediate
            IMM_S: begin

                imm_out = {
                    {20{instruction[31]}},
                    instruction[31:25],
                    instruction[11:7]
                };

            end

            // B-type immediate
            IMM_B: begin

                imm_out = {
                    {19{instruction[31]}},
                    instruction[31],
                    instruction[7],
                    instruction[30:25],
                    instruction[11:8],
                    1'b0
                };

            end

            // U-type immediate
            IMM_U: begin

                imm_out = {
                    instruction[31:12],
                    12'b0
                };

            end

            // J-type immediate
            IMM_J: begin

                imm_out = {
                    {11{instruction[31]}},
                    instruction[31],
                    instruction[19:12],
                    instruction[20],
                    instruction[30:21],
                    1'b0
                };

            end

            default: imm_out = 32'd0;

        endcase

    end

endmodule

