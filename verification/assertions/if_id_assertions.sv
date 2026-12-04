
module if_id_assertions (

    input logic        clk,
    input logic        rst_n,

    input logic        stall,
    input logic        flush,

    input logic        if_valid,
    input logic [31:0] if_pc,
    input logic [31:0] if_pc_plus4,
    input logic [31:0] if_instruction,

    input logic        id_valid,
    input logic [31:0] id_pc,
    input logic [31:0] id_pc_plus4,
    input logic [31:0] id_instruction

);

    localparam logic [31:0] NOP =
        32'h00000013;

    // Assertion 1: Stall retains contents
    property p_stall_retention;

        @(posedge clk)
        disable iff (!rst_n)

        (stall && !flush)

        |=> $stable({
            id_valid,
            id_pc,
            id_pc_plus4,
            id_instruction
        });

    endproperty

    a_stall_retention:
        assert property (p_stall_retention)
        else $error("SVA: Stall retention failed");

    // Assertion 2: Flush inserts bubble
    property p_flush_bubble;

        @(posedge clk)
        disable iff (!rst_n)

        flush |=> (
            !id_valid &&
            id_pc == 32'd0 &&
            id_pc_plus4 == 32'd0 &&
            id_instruction == NOP
        );

    endproperty

    a_flush_bubble:
        assert property (p_flush_bubble)
        else $error("SVA: Flush failed");

    // Assertion 3: Normal valid transfer
    property p_valid_transfer;

        @(posedge clk)
        disable iff (!rst_n)

        (!stall && !flush && if_valid)

        |=> (
            id_valid &&
            id_pc == $past(if_pc) &&
            id_pc_plus4 == $past(if_pc_plus4) &&
            id_instruction == $past(if_instruction)
        );

    endproperty

    a_valid_transfer:
        assert property (p_valid_transfer)
        else $error("SVA: Valid transfer failed");

    // Assertion 4: Invalid fetch inserts bubble
    property p_invalid_fetch;

        @(posedge clk)
        disable iff (!rst_n)

        (!stall && !flush && !if_valid)

        |=> (
            !id_valid &&
            id_pc == 32'd0 &&
            id_pc_plus4 == 32'd0 &&
            id_instruction == NOP
        );

    endproperty

    a_invalid_fetch:
        assert property (p_invalid_fetch)
        else $error("SVA: Invalid fetch handling failed");

    // Assertion 5: Flush overrides stall
    property p_flush_priority;

        @(posedge clk)
        disable iff (!rst_n)

        (flush && stall) |=> !id_valid;

    endproperty

    a_flush_priority:
        assert property (p_flush_priority)
        else $error("SVA: Flush priority failed");

    // Protocol coverage
    c_stall:
        cover property (
            @(posedge clk)
            disable iff (!rst_n)
            stall && !flush
        );

    c_flush:
        cover property (
            @(posedge clk)
            disable iff (!rst_n)
            flush
        );

    c_flush_stall:
        cover property (
            @(posedge clk)
            disable iff (!rst_n)
            flush && stall
        );

    c_stall_release:
        cover property (
            @(posedge clk)
            disable iff (!rst_n)
            (stall && !flush)
            ##1 (!stall && !flush && if_valid)
        );

endmodule

// Bind assertions to every IF/ID instance
bind if_id_reg
    if_id_assertions if_id_sva_inst (.*);

