
module instruction_memory #(

    parameter int MEM_DEPTH = 1024,

    parameter logic [31:0] BASE_ADDR =
        32'h00000000,

    parameter string INIT_FILE = ""

)(

    input  logic [31:0] addr,

    output logic [31:0] instruction,

    output logic        addr_error

);

    // RISC-V NOP: ADDI x0, x0, 0
    localparam logic [31:0] NOP =
        32'h00000013;

    // Instruction storage
    logic [31:0] mem [0:MEM_DEPTH-1];

    logic [31:0] offset;
    logic [31:0] word_index;

    // Initialize instruction memory
    initial begin

        // Fill unused locations with NOP
        for (int i = 0; i < MEM_DEPTH; i++) begin

            mem[i] = NOP;

        end

        // Load program from HEX file
        if (INIT_FILE != "") begin

            $readmemh(INIT_FILE, mem);

        end

    end

    // Address calculation
    assign offset = addr - BASE_ADDR;

    assign word_index = offset >> 2;

    // Asynchronous instruction fetch
    always_comb begin

        instruction = NOP;
        addr_error  = 1'b0;

        // Check instruction alignment
        if (addr[1:0] != 2'b00) begin

            addr_error = 1'b1;

        end

        // Check lower address boundary
        else if (addr < BASE_ADDR) begin

            addr_error = 1'b1;

        end

        // Check upper address boundary
        else if (word_index >= MEM_DEPTH) begin

            addr_error = 1'b1;

        end

        // Valid instruction address
        else begin

            instruction = mem[word_index];

        end

    end

endmodule

