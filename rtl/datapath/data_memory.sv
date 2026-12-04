
module data_memory #(

    parameter int MEM_BYTES = 4096,

    parameter logic [31:0] BASE_ADDR =
        32'h00000000

)(

    input  logic        clk,
    input  logic        rst_n,

    input  logic        mem_read,
    input  logic        mem_write,

    input  logic [31:0] addr,
    input  logic [31:0] write_data,

    input  logic [1:0]  mem_size,
    input  logic        load_unsigned,
    input  logic write_commit,
    output logic [31:0] read_data,
    output logic        addr_error

);

    localparam MEM_BYTE = 2'b00,
               MEM_HALF = 2'b01,
               MEM_WORD = 2'b10;

    // Byte-addressable memory
    logic [7:0] mem [0:MEM_BYTES-1];

    logic [31:0] offset;
    logic [2:0]  access_bytes;

    logic        misaligned;
    logic        invalid_size;

    assign offset = addr - BASE_ADDR;

    // Access size and alignment checking
    always_comb begin

        access_bytes = 3'd0;
        misaligned   = 1'b0;
        invalid_size = 1'b0;

        case (mem_size)

            MEM_BYTE: begin
                access_bytes = 3'd1;
            end

            MEM_HALF: begin
                access_bytes = 3'd2;
                misaligned   = addr[0];
            end

            MEM_WORD: begin
                access_bytes = 3'd4;
                misaligned   = (addr[1:0] != 2'b00);
            end

            default: begin
                invalid_size = 1'b1;
            end

        endcase

    end

    // Address and request validation
    always_comb begin

        addr_error = 1'b0;

        if (mem_read || mem_write) begin

            if (mem_read && mem_write)
                addr_error = 1'b1;

            else if (invalid_size || misaligned)
                addr_error = 1'b1;

            else if (addr < BASE_ADDR)
                addr_error = 1'b1;

            else if (
                ({1'b0, offset} +
                 {30'd0, access_bytes}) > MEM_BYTES
            )
                addr_error = 1'b1;

        end

    end

    // Synchronous memory write
    // Active-low asynchronous reset
    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            for (int i = 0; i < MEM_BYTES; i++) begin
                mem[i] <= 8'd0;
            end

        end
        else if (mem_write && write_commit &&!addr_error) begin

            case (mem_size)

                // SB
                MEM_BYTE: begin

                    mem[offset] <= write_data[7:0];

                end

                // SH
                MEM_HALF: begin

                    mem[offset]     <= write_data[7:0];
                    mem[offset + 1] <= write_data[15:8];

                end

                // SW
                MEM_WORD: begin

                    mem[offset]     <= write_data[7:0];
                    mem[offset + 1] <= write_data[15:8];
                    mem[offset + 2] <= write_data[23:16];
                    mem[offset + 3] <= write_data[31:24];

                end

                default: begin
                    // No memory update
                end

            endcase

        end

    end

    // Asynchronous memory read
    always_comb begin

        read_data = 32'd0;

        if (mem_read && !addr_error) begin

            case (mem_size)

                // LB and LBU
                MEM_BYTE: begin

                    if (load_unsigned)

                        read_data = {
                            24'd0,
                            mem[offset]
                        };

                    else

                        read_data = {
                            {24{mem[offset][7]}},
                            mem[offset]
                        };

                end

                // LH and LHU
                MEM_HALF: begin

                    if (load_unsigned)

                        read_data = {
                            16'd0,
                            mem[offset + 1],
                            mem[offset]
                        };

                    else

                        read_data = {
                            {16{mem[offset + 1][7]}},
                            mem[offset + 1],
                            mem[offset]
                        };

                end

                // LW
                MEM_WORD: begin

                    read_data = {
                        mem[offset + 3],
                        mem[offset + 2],
                        mem[offset + 1],
                        mem[offset]
                    };

                end

                default: read_data = 32'd0;

            endcase

        end

    end

endmodule

