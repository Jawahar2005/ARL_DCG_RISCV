
module adaptive_pmu #(

    parameter bit ENABLE_COUNTERS = 1'b1

)(

    input logic clk,
    input logic rst_n,

    // Experimental mode
    input logic [2:0] power_mode,

    // Pipeline safety signals
    input logic id_valid,
    input logic id_illegal,
    input logic stall,
    input logic flush,

    // Previous low-power modules
    input logic [8:0] id_update_mask,
    input logic [8:0] data_change_mask,
    input logic [8:0] mandatory_mask,

    // Functional bank enables
    output logic rs1_en,
    output logic rs2_en,
    output logic imm_en,
    output logic rd_en,

    output logic [3:0] bank_enable_mask,

    // Diagnostic masks
    output logic [3:0] resource_bank_mask,
    output logic [3:0] changed_bank_mask,
    output logic [3:0] mandatory_bank_mask,

    output logic capture_allowed,
    output logic operand_isolation_en,
    output logic mode_error,

    // Research activity counters
    output logic [63:0] total_cycles,
    output logic [63:0] capture_cycles,

    output logic [63:0] possible_bank_events,
    output logic [63:0] enabled_bank_events,
    output logic [63:0] suppressed_bank_events,

    output logic [63:0] resource_saved_events,
    output logic [63:0] data_saved_events,

    output logic [63:0] enabled_bit_events,
    output logic [63:0] suppressed_bit_events

);

    // =====================================
    // 1. OPERATING MODE DEFINITIONS
    // =====================================

    localparam logic [2:0] MODE_D0 = 3'd0;
    localparam logic [2:0] MODE_D1 = 3'd1;
    localparam logic [2:0] MODE_D2 = 3'd2;
    localparam logic [2:0] MODE_D3 = 3'd3;
    localparam logic [2:0] MODE_D4 = 3'd4;

    logic [3:0] selected_bank_mask;
    logic [3:0] eligible_bank_mask;

    // =====================================
    // 2. PIPELINE CAPTURE AUTHORIZATION
    // =====================================

    assign capture_allowed =

        rst_n       &&
        id_valid    &&
        !id_illegal &&
        !stall      &&
        !flush;

    // =====================================
    // 3. RESOURCE MASK MAPPING
    // =====================================

    // Physical bank order:
    // Bit 3 = RS1
    // Bit 2 = RS2 / Store data
    // Bit 1 = Immediate
    // Bit 0 = RD

    assign resource_bank_mask = {

        id_update_mask[8],

        id_update_mask[7] |
        id_update_mask[0],

        id_update_mask[6],

        id_update_mask[4]

    };

    // =====================================
    // 4. DATA CHANGE MASK MAPPING
    // =====================================

    assign changed_bank_mask = {

        data_change_mask[8],

        data_change_mask[7] |
        data_change_mask[0],

        data_change_mask[6],

        data_change_mask[4]

    };

    // =====================================
    // 5. MANDATORY UPDATE MASK
    // =====================================

    assign mandatory_bank_mask = {

        mandatory_mask[8],

        mandatory_mask[7] |
        mandatory_mask[0],

        mandatory_mask[6],

        mandatory_mask[4]

    };

    assign eligible_bank_mask =

        resource_bank_mask |
        mandatory_bank_mask;

    // =====================================
    // 6. ADAPTIVE MODE SELECTION
    // =====================================

    always_comb begin

        selected_bank_mask = 4'b1111;

        operand_isolation_en = 1'b0;
        mode_error = 1'b0;

        case (power_mode)

            MODE_D0,
            MODE_D1: begin

                // Conventional capture policy

                selected_bank_mask = 4'b1111;

            end

            MODE_D2: begin

                // Resource-aware gating

                selected_bank_mask =

                    resource_bank_mask |
                    mandatory_bank_mask;

            end

            MODE_D3,
            MODE_D4: begin

                // Resource + data-aware gating

                selected_bank_mask =

                    (resource_bank_mask &
                     changed_bank_mask) |

                    mandatory_bank_mask;

                if (power_mode == MODE_D4)

                    operand_isolation_en = 1'b1;

            end

            default: begin

                // Conservative fallback:
                // do not suppress required payloads.

                selected_bank_mask = 4'b1111;

                mode_error = 1'b1;

            end

        endcase

    end

    // =====================================
    // 7. FINAL FUNCTIONAL ENABLES
    // =====================================

    assign bank_enable_mask =

        capture_allowed ?

        selected_bank_mask : 4'b0000;

    assign rs1_en = bank_enable_mask[3];
    assign rs2_en = bank_enable_mask[2];
    assign imm_en = bank_enable_mask[1];
    assign rd_en  = bank_enable_mask[0];

    // =====================================
    // 8. WEIGHTED BIT EVENT FUNCTION
    // =====================================

    function automatic logic [63:0] bit_events(

        input logic [3:0] mask

    );

        bit_events =

            (mask[3] ? 64'd32 : 64'd0) +

            (mask[2] ? 64'd32 : 64'd0) +

            (mask[1] ? 64'd32 : 64'd0) +

            (mask[0] ? 64'd5  : 64'd0);

    endfunction

    // =====================================
    // 9. RESEARCH ACTIVITY COUNTERS
    // =====================================

    generate

        if (ENABLE_COUNTERS) begin : g_counters

            always_ff @(posedge clk or negedge rst_n) begin

                if (!rst_n) begin

                    total_cycles <= 64'd0;
                    capture_cycles <= 64'd0;

                    possible_bank_events <= 64'd0;
                    enabled_bank_events <= 64'd0;
                    suppressed_bank_events <= 64'd0;

                    resource_saved_events <= 64'd0;
                    data_saved_events <= 64'd0;

                    enabled_bit_events <= 64'd0;
                    suppressed_bit_events <= 64'd0;

                end
                else begin

                    total_cycles <= total_cycles + 64'd1;

                    // Four possible bank-clock events
                    // per original source-clock cycle.

                    possible_bank_events <=

                        possible_bank_events + 64'd4;

                    enabled_bank_events <=

                        enabled_bank_events +

                        $countones(bank_enable_mask);

                    suppressed_bank_events <=

                        suppressed_bank_events +

                        (64'd4 -
                         $countones(bank_enable_mask));

                    enabled_bit_events <=

                        enabled_bit_events +

                        bit_events(bank_enable_mask);

                    suppressed_bit_events <=

                        suppressed_bit_events +

                        (64'd101 -
                         bit_events(bank_enable_mask));

                    if (capture_allowed) begin

                        capture_cycles <=

                            capture_cycles + 64'd1;

                        // Resource-aware contribution

                        if ((power_mode == MODE_D2) ||
                            (power_mode == MODE_D3) ||
                            (power_mode == MODE_D4)) begin

                            resource_saved_events <=

                                resource_saved_events +

                                (64'd4 -

                                 $countones(
                                     eligible_bank_mask
                                 ));

                        end

                        // Additional data-aware contribution

                        if ((power_mode == MODE_D3) ||
                            (power_mode == MODE_D4)) begin

                            data_saved_events <=

                                data_saved_events +

                                $countones(

                                    eligible_bank_mask &
                                    ~bank_enable_mask

                                );

                        end

                    end

                end

            end

        end
        else begin : g_no_counters

            assign total_cycles = 64'd0;
            assign capture_cycles = 64'd0;

            assign possible_bank_events = 64'd0;
            assign enabled_bank_events = 64'd0;
            assign suppressed_bank_events = 64'd0;

            assign resource_saved_events = 64'd0;
            assign data_saved_events = 64'd0;

            assign enabled_bit_events = 64'd0;
            assign suppressed_bit_events = 64'd0;

        end

    endgenerate

endmodule

