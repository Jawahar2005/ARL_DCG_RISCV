
`timescale 1ns/1ps

module rv32i_full_test_tb;

    localparam int NUM_MODES = 5;
    localparam int NUM_INSTRUCTIONS = 37;
    localparam int MAX_CYCLES = 5000;

    logic clk = 0;
    logic rst_n = 0;
    logic halt_req = 0;
    logic test_en = 0;

    always #5 clk = ~clk;

    // ==========================================
    // RETIREMENT PACKET
    // ==========================================

    typedef struct packed {

        logic        valid;
        logic [63:0] order;

        logic [31:0] pc;
        logic [31:0] instr;
        logic [31:0] next_pc;

        logic        reg_write;
        logic [4:0]  rd;
        logic [31:0] rd_data;

        logic        mem_read;
        logic        mem_write;

        logic [31:0] mem_addr;
        logic [31:0] mem_wdata;
        logic [31:0] mem_rdata;

        logic [3:0]  mem_rmask;
        logic [3:0]  mem_wmask;

    } retire_packet_t;

    retire_packet_t trace [0:NUM_MODES-1];

    logic halted [0:NUM_MODES-1];
    logic fault_halted [0:NUM_MODES-1];

    logic [31:0] current_pc [0:NUM_MODES-1];

    logic [63:0] cycle_count [0:NUM_MODES-1];
    logic [63:0] instruction_count [0:NUM_MODES-1];
    logic [63:0] stall_count [0:NUM_MODES-1];
    logic [63:0] redirect_count [0:NUM_MODES-1];

    // ==========================================
    // CLOCK-GATING STATISTICS
    // ==========================================

    wire [63:0] possible_bank_edges [0:NUM_MODES-1];
    wire [63:0] actual_bank_edges [0:NUM_MODES-1];

    wire [63:0] possible_bit_edges [0:NUM_MODES-1];
    wire [63:0] actual_bit_edges [0:NUM_MODES-1];

    // ==========================================
    // VERIFICATION DATA
    // ==========================================

    logic [31:0] shadow_regs
        [0:NUM_MODES-1][0:31];

    int unsigned instruction_hits
        [0:NUM_MODES-1][0:NUM_INSTRUCTIONS-1];

    int unsigned branch_taken
        [0:NUM_MODES-1][0:5];

    int unsigned branch_not_taken
        [0:NUM_MODES-1][0:5];

    int unsigned retired [0:NUM_MODES-1];

    bit completed [0:NUM_MODES-1];

    int checks = 0;
    int passed = 0;
    int failed = 0;

    int sim_cycles = 0;

    int coverage_total = 0;
    int coverage_mode;

    int csv_fd;

    real bank_suppression;
    real bit_suppression;
    real ipc;
    real cpi;

    string instruction_names [0:36] = '{

        "ADD", "SUB", "SLL", "SLT", "SLTU",
        "XOR", "SRL", "SRA", "OR", "AND",

        "ADDI", "SLTI", "SLTIU", "XORI",
        "ORI", "ANDI", "SLLI", "SRLI", "SRAI",

        "LB", "LH", "LW", "LBU", "LHU",

        "SB", "SH", "SW",

        "BEQ", "BNE", "BLT", "BGE",
        "BLTU", "BGEU",

        "LUI", "AUIPC", "JAL", "JALR"

    };

    // ==========================================
    // INSTANTIATE ALL FIVE PROCESSORS
    // ==========================================

    generate

        for (genvar g = 0; g < NUM_MODES; g++)
        begin : gen_core

            localparam logic [2:0] MODE = g;

            riscv_core_low_power #(

                .RESET_PC(32'h00000000),

                .IMEM_DEPTH(1024),
                .DMEM_BYTES(4096),

                .INIT_FILE(
                    "../programs/hex/rv32i_full_test.hex"
                ),

                .POWER_MODE(MODE),

                .ENABLE_POWER_COUNTERS(1'b1)

            ) dut (

                .clk(clk),
                .rst_n(rst_n),

                .halt_req(halt_req),
                .test_en(test_en),

                .halted(halted[g]),
                .fault_halted(fault_halted[g]),

                .current_pc(current_pc[g]),

                .retire_valid(trace[g].valid),
                .retire_order(trace[g].order),

                .retire_pc(trace[g].pc),
                .retire_instr(trace[g].instr),
                .retire_next_pc(trace[g].next_pc),

                .retire_reg_write(trace[g].reg_write),
                .retire_rd(trace[g].rd),
                .retire_rd_data(trace[g].rd_data),

                .retire_mem_read(trace[g].mem_read),
                .retire_mem_write(trace[g].mem_write),

                .retire_mem_addr(trace[g].mem_addr),
                .retire_mem_wdata(trace[g].mem_wdata),
                .retire_mem_rdata(trace[g].mem_rdata),

                .retire_mem_rmask(trace[g].mem_rmask),
                .retire_mem_wmask(trace[g].mem_wmask),

                .cycle_count(cycle_count[g]),
                .instruction_count(instruction_count[g]),
                .stall_count(stall_count[g]),
                .redirect_count(redirect_count[g])

            );

            assign possible_bank_edges[g] =
                dut.u_cgu.possible_bank_edges;

            assign actual_bank_edges[g] =
                dut.u_cgu.actual_bank_edges;

            assign possible_bit_edges[g] =
                dut.u_cgu.possible_bit_edges;

            assign actual_bit_edges[g] =
                dut.u_cgu.actual_bit_edges;

        end

    endgenerate

    // ==========================================
    // GENERIC CHECK TASK
    // ==========================================

    task automatic check(
        input logic condition,
        input string message
    );

        checks++;

        if (condition === 1'b1)
            passed++;

        else begin

            failed++;

            $error(
                "FAIL: %s | cycle=%0d",
                message, sim_cycles
            );

        end

    endtask

    // ==========================================
    // INSTRUCTION CLASSIFIER
    //
    // Returns instruction ID 0-36.
    // Returns -1 for unsupported encodings.
    // ==========================================

    function automatic int decode_instruction(
        input logic [31:0] instr
    );

        logic [6:0] opcode;
        logic [2:0] funct3;
        logic [6:0] funct7;

        opcode = instr[6:0];
        funct3 = instr[14:12];
        funct7 = instr[31:25];

        case (opcode)

            // R-type

            7'h33: begin

                case ({funct7, funct3})

                    {7'h00, 3'h0}: return 0;
                    {7'h20, 3'h0}: return 1;
                    {7'h00, 3'h1}: return 2;
                    {7'h00, 3'h2}: return 3;
                    {7'h00, 3'h3}: return 4;
                    {7'h00, 3'h4}: return 5;
                    {7'h00, 3'h5}: return 6;
                    {7'h20, 3'h5}: return 7;
                    {7'h00, 3'h6}: return 8;
                    {7'h00, 3'h7}: return 9;

                    default: return -1;

                endcase

            end

            // I-type

            7'h13: begin

                case (funct3)

                    3'h0: return 10;
                    3'h2: return 11;
                    3'h3: return 12;
                    3'h4: return 13;
                    3'h6: return 14;
                    3'h7: return 15;

                    3'h1: begin

                        if (funct7 == 7'h00)
                            return 16;
                        else
                            return -1;

                    end

                    3'h5: begin

                        if (funct7 == 7'h00)
                            return 17;

                        else if (funct7 == 7'h20)
                            return 18;

                        else
                            return -1;

                    end

                    default: return -1;

                endcase

            end

            // Load

            7'h03: begin

                case (funct3)

                    3'h0: return 19;
                    3'h1: return 20;
                    3'h2: return 21;
                    3'h4: return 22;
                    3'h5: return 23;

                    default: return -1;

                endcase

            end

            // Store

            7'h23: begin

                case (funct3)

                    3'h0: return 24;
                    3'h1: return 25;
                    3'h2: return 26;

                    default: return -1;

                endcase

            end

            // Branch

            7'h63: begin

                case (funct3)

                    3'h0: return 27;
                    3'h1: return 28;
                    3'h4: return 29;
                    3'h5: return 30;
                    3'h6: return 31;
                    3'h7: return 32;

                    default: return -1;

                endcase

            end

            7'h37: return 33; // LUI
            7'h17: return 34; // AUIPC
            7'h6F: return 35; // JAL

            7'h67: begin

                if (funct3 == 0)
                    return 36; // JALR
                else
                    return -1;

            end

            default: return -1;

        endcase

    endfunction

    // ==========================================
    // RETIREMENT MONITOR
    // ==========================================

    task automatic monitor_retirement(
        input int mode
    );

        int instruction_id;
        int branch_id;

        check(
            !$isunknown(trace[mode]),
            $sformatf(
                "D%0d retirement packet known",
                mode
            )
        );

        check(
            trace[mode].order == retired[mode],
            $sformatf(
                "D%0d retirement order",
                mode
            )
        );

        retired[mode]++;

        instruction_id =
            decode_instruction(trace[mode].instr);

        check(
            instruction_id >= 0 &&
            instruction_id < NUM_INSTRUCTIONS,
            $sformatf(
                "D%0d supported retired instruction",
                mode
            )
        );

        if (instruction_id >= 0 &&
            instruction_id < NUM_INSTRUCTIONS) begin

            instruction_hits[mode][instruction_id]++;

            // Conditional branch outcome coverage.
            // This workload uses nonzero targets
            // different from PC+4 for taken branches.

            if (instruction_id >= 27 &&
                instruction_id <= 32) begin

                branch_id = instruction_id - 27;

                if (trace[mode].next_pc !=
                    trace[mode].pc + 32'd4)

                    branch_taken[mode][branch_id]++;

                else

                    branch_not_taken[mode][branch_id]++;

            end

        end

        // Register write monitoring

        if (trace[mode].reg_write) begin

            check(
                trace[mode].rd != 0,
                $sformatf(
                    "D%0d no architectural x0 write",
                    mode
                )
            );

            if (trace[mode].rd != 0)

                shadow_regs[mode][trace[mode].rd] =
                    trace[mode].rd_data;

            // Completion indicator

            if (trace[mode].rd == 31) begin

                if (trace[mode].rd_data ==
                    32'hFFFFFFFF)

                    $fatal(
                        1,
                        "D%0d PROGRAM FAILED at PC=%08h",
                        mode,
                        trace[mode].pc
                    );

                if (trace[mode].rd_data ==
                    32'h00000001) begin

                    completed[mode] = 1;

                    $display(
                        "D%0d PROGRAM PASSED: PC=%08h retired=%0d",
                        mode,
                        trace[mode].pc,
                        retired[mode]
                    );

                end

            end

        end

        // Memory transaction consistency

        check(
            !(trace[mode].mem_read &&
              trace[mode].mem_write),
            $sformatf(
                "D%0d exclusive memory operation",
                mode
            )
        );

        if (trace[mode].mem_read)

            check(
                trace[mode].mem_rmask != 0,
                $sformatf(
                    "D%0d valid load mask",
                    mode
                )
            );

        if (trace[mode].mem_write)

            check(
                trace[mode].mem_wmask != 0,
                $sformatf(
                    "D%0d valid store mask",
                    mode
                )
            );

        // PC alignment

        check(
            trace[mode].pc[1:0] == 0 &&
            trace[mode].next_pc[1:0] == 0,
            $sformatf(
                "D%0d aligned retirement PC",
                mode
            )
        );

    endtask

    // ==========================================
    // MAIN REGRESSION
    // ==========================================

    initial begin

        $display("====================================");
        $display(" ARL-DCG RV32I FULL REGRESSION");
        $display("====================================");

        for (int m = 0; m < NUM_MODES; m++) begin

            completed[m] = 0;
            retired[m] = 0;

            for (int r = 0; r < 32; r++)
                shadow_regs[m][r] = 0;

            for (int i = 0; i < NUM_INSTRUCTIONS; i++)
                instruction_hits[m][i] = 0;

            for (int b = 0; b < 6; b++) begin

                branch_taken[m][b] = 0;
                branch_not_taken[m][b] = 0;

            end

        end

        // Reset sequence

        rst_n = 0;
        halt_req = 0;
        test_en = 0;

        repeat (5) @(negedge clk);

        rst_n = 1;

        // Sample retirement before NBA updates.

        for (int c = 0; c < MAX_CYCLES; c++) begin

            @(posedge clk);

            sim_cycles++;

            for (int m = 0; m < NUM_MODES; m++) begin

                if (fault_halted[m] !== 1'b0)

                    $fatal(
                        1,
                        "D%0d unexpected fault PC=%08h",
                        m, current_pc[m]
                    );

                check(
                    !$isunknown(trace[m].valid),
                    $sformatf(
                        "D%0d retirement valid known",
                        m
                    )
                );

                if (trace[m].valid === 1'b1)

                    monitor_retirement(m);

            end

            // ==================================
            // D0-D4 DIFFERENTIAL COMPARISON
            // ==================================

            for (int m = 1; m < NUM_MODES; m++) begin

                check(
                    trace[m].valid === trace[0].valid,
                    $sformatf(
                        "D%0d retirement valid matches D0",
                        m
                    )
                );

                if (trace[0].valid === 1'b1 &&
                    trace[m].valid === 1'b1) begin

                    if (trace[m] !== trace[0]) begin

                        $display(
                            "D0: PC=%08h INSTR=%08h RD=%0d DATA=%08h",
                            trace[0].pc,
                            trace[0].instr,
                            trace[0].rd,
                            trace[0].rd_data
                        );

                        $display(
                            "D%0d: PC=%08h INSTR=%08h RD=%0d DATA=%08h",
                            m,
                            trace[m].pc,
                            trace[m].instr,
                            trace[m].rd,
                            trace[m].rd_data
                        );

                    end

                    check(
                        trace[m] === trace[0],
                        $sformatf(
                            "D%0d retirement packet matches D0",
                            m
                        )
                    );

                end

            end

            // Stop after all modes retire
            // the success instruction.

            if (completed[0] &&
                completed[1] &&
                completed[2] &&
                completed[3] &&
                completed[4])

                break;

        end

        // Wait for final NBA updates and
        // gated-clock counter updates.

        @(negedge clk);

        // ======================================
        // COMPLETION AND REGISTER CHECKS
        // ======================================

        for (int m = 0; m < NUM_MODES; m++) begin

            check(
                completed[m],
                $sformatf(
                    "D%0d completed before timeout",
                    m
                )
            );

            check(
                shadow_regs[m][31] == 1,
                $sformatf(
                    "D%0d final success signature",
                    m
                )
            );

            check(
                shadow_regs[m][0] == 0,
                $sformatf(
                    "D%0d architectural x0 shadow",
                    m
                )
            );

            check(
                instruction_count[m] == retired[m],
                $sformatf(
                    "D%0d instruction counter",
                    m
                )
            );

            check(
                shadow_regs[m][17] == 25,
                $sformatf(
                    "D%0d repeated ADDI result",
                    m
                )
            );

            check(
                shadow_regs[m][18] == 50,
                $sformatf(
                    "D%0d repeated ADD result",
                    m
                )
            );

            check(
                shadow_regs[m][19] == 100,
                $sformatf(
                    "D%0d wakeup result",
                    m
                )
            );

            check(
                shadow_regs[m][4] == 70,
                $sformatf(
                    "D%0d forwarding result",
                    m
                )
            );

            check(
                shadow_regs[m][7] == 71,
                $sformatf(
                    "D%0d load-use result",
                    m
                )
            );

            check(
                shadow_regs[m][6] == 0,
                $sformatf(
                    "D%0d wrong-path store suppressed",
                    m
                )
            );

            check(
                shadow_regs[m][25] == 11,
                $sformatf(
                    "D%0d wrong-path write suppressed",
                    m
                )
            );

        end

        // ======================================
        // FINAL ARCHITECTURAL EQUIVALENCE
        // ======================================

        for (int m = 1; m < NUM_MODES; m++) begin

            for (int r = 0; r < 32; r++)

                check(
                    shadow_regs[m][r] ===
                    shadow_regs[0][r],
                    $sformatf(
                        "D%0d final x%0d matches D0",
                        m, r
                    )
                );

            check(
                retired[m] == retired[0],
                $sformatf(
                    "D%0d retirement count",
                    m
                )
            );

            check(
                cycle_count[m] == cycle_count[0],
                $sformatf(
                    "D%0d cycle count",
                    m
                )
            );

            check(
                stall_count[m] == stall_count[0],
                $sformatf(
                    "D%0d stall count",
                    m
                )
            );

            check(
                redirect_count[m] == redirect_count[0],
                $sformatf(
                    "D%0d redirect count",
                    m
                )
            );

        end

        // ======================================
        // DYNAMIC INSTRUCTION COVERAGE
        // ======================================

        $display("====================================");
        $display(" DYNAMIC INSTRUCTION COVERAGE");
        $display("====================================");

        $display(
            "Instruction       D0     D1     D2     D3     D4"
        );

        for (int i = 0; i < NUM_INSTRUCTIONS; i++) begin

            $display(
                "%-12s %6d %6d %6d %6d %6d",
                instruction_names[i],
                instruction_hits[0][i],
                instruction_hits[1][i],
                instruction_hits[2][i],
                instruction_hits[3][i],
                instruction_hits[4][i]
            );

            for (int m = 0; m < NUM_MODES; m++) begin

                if (instruction_hits[m][i] > 0)
                    coverage_total++;

                check(
                    instruction_hits[m][i] > 0,
                    $sformatf(
                        "D%0d coverage of %s",
                        m,
                        instruction_names[i]
                    )
                );

            end

        end

        for (int m = 0; m < NUM_MODES; m++) begin

            coverage_mode = 0;

            for (int i = 0; i < NUM_INSTRUCTIONS; i++)

                if (instruction_hits[m][i] > 0)
                    coverage_mode++;

            $display(
                "D%0d instruction coverage: %0d/37 (%0.2f%%)",
                m,
                coverage_mode,
                100.0 * coverage_mode /
                NUM_INSTRUCTIONS
            );

        end

        $display(
            "Instruction-mode coverage: %0d/185 (%0.2f%%)",
            coverage_total,
            100.0 * coverage_total /
            (NUM_MODES * NUM_INSTRUCTIONS)
        );

        // ======================================
        // BRANCH OUTCOME COVERAGE
        // ======================================

        $display("====================================");
        $display(" BRANCH OUTCOME COVERAGE");
        $display("====================================");

        for (int m = 0; m < NUM_MODES; m++) begin

            for (int b = 0; b < 6; b++) begin

                $display(
                    "D%0d %-5s taken=%0d not_taken=%0d",
                    m,
                    instruction_names[27+b],
                    branch_taken[m][b],
                    branch_not_taken[m][b]
                );

                check(
                    branch_taken[m][b] > 0,
                    $sformatf(
                        "D%0d %s taken",
                        m,
                        instruction_names[27+b]
                    )
                );

                check(
                    branch_not_taken[m][b] > 0,
                    $sformatf(
                        "D%0d %s not taken",
                        m,
                        instruction_names[27+b]
                    )
                );

            end

        end

        // ======================================
        // CLOCK-GATING CONSISTENCY
        // ======================================

        for (int m = 0; m < NUM_MODES; m++) begin

            check(
                possible_bank_edges[m] > 0 &&
                actual_bank_edges[m] <=
                possible_bank_edges[m],
                $sformatf(
                    "D%0d bank edge consistency",
                    m
                )
            );

            check(
                possible_bit_edges[m] > 0 &&
                actual_bit_edges[m] <=
                possible_bit_edges[m],
                $sformatf(
                    "D%0d bit edge consistency",
                    m
                )
            );

            check(
                possible_bank_edges[m] ==
                possible_bank_edges[0],
                $sformatf(
                    "D%0d equal bank opportunities",
                    m
                )
            );

            check(
                possible_bit_edges[m] ==
                possible_bit_edges[0],
                $sformatf(
                    "D%0d equal bit opportunities",
                    m
                )
            );

        end

        check(
            actual_bank_edges[0] ==
            possible_bank_edges[0],
            "D0 ungated bank clocks"
        );

        check(
            actual_bit_edges[0] ==
            possible_bit_edges[0],
            "D0 ungated bit clocks"
        );

        check(
            actual_bank_edges[1] <
            actual_bank_edges[0],
            "D1 local gating reduces clock events"
        );

        check(
            actual_bank_edges[2] <=
            actual_bank_edges[1],
            "D2 resource-aware gating"
        );

        check(
            actual_bank_edges[3] <
            actual_bank_edges[2],
            "D3 data-aware gating improvement"
        );

        check(
            actual_bank_edges[4] ==
            actual_bank_edges[3],
            "D4 preserves D3 clock activity"
        );

        check(
            actual_bit_edges[1] <
            actual_bit_edges[0],
            "D1 weighted clock reduction"
        );

        check(
            actual_bit_edges[2] <=
            actual_bit_edges[1],
            "D2 weighted clock reduction"
        );

        check(
            actual_bit_edges[3] <
            actual_bit_edges[2],
            "D3 weighted clock reduction"
        );

        check(
            actual_bit_edges[4] ==
            actual_bit_edges[3],
            "D4 weighted clock consistency"
        );

        // ======================================
        // PERFORMANCE AND CLOCK STATISTICS
        // ======================================

        csv_fd = $fopen(
            "../reports/rtl_verification/rv32i_full_results.csv",
            "w"
        );

        if (csv_fd == 0)
            $fatal(1, "Cannot create result CSV");

        $fdisplay(
            csv_fd,
            "Mode,Cycles,Retired,Stalls,Redirects,CPI,IPC,Possible_Bank_Edges,Actual_Bank_Edges,Bank_Suppression_Percent,Possible_Bit_Edges,Actual_Bit_Edges,Bit_Suppression_Percent,Instruction_Coverage"
        );

        $display("====================================");
        $display(" PERFORMANCE AND CLOCK STATISTICS");
        $display("====================================");

        for (int m = 0; m < NUM_MODES; m++) begin

            bank_suppression = 0.0;
            bit_suppression = 0.0;
            cpi = 0.0;
            ipc = 0.0;

            if (possible_bank_edges[m] != 0)

                bank_suppression =
                    100.0 *
                    (real'(possible_bank_edges[m]) -
                     real'(actual_bank_edges[m])) /
                    real'(possible_bank_edges[m]);

            if (possible_bit_edges[m] != 0)

                bit_suppression =
                    100.0 *
                    (real'(possible_bit_edges[m]) -
                     real'(actual_bit_edges[m])) /
                    real'(possible_bit_edges[m]);

            if (retired[m] != 0)

                cpi =
                    real'(cycle_count[m]) /
                    real'(retired[m]);

            if (cycle_count[m] != 0)

                ipc =
                    real'(retired[m]) /
                    real'(cycle_count[m]);

            coverage_mode = 0;

            for (int i = 0; i < NUM_INSTRUCTIONS; i++)

                if (instruction_hits[m][i] > 0)
                    coverage_mode++;

            $display("------------------------------------");

            $display("D%0d:", m);

            $display(
                "Cycles                : %0d",
                cycle_count[m]
            );

            $display(
                "Retired instructions  : %0d",
                retired[m]
            );

            $display(
                "Stalls                : %0d",
                stall_count[m]
            );

            $display(
                "Redirects             : %0d",
                redirect_count[m]
            );

            $display("CPI                   : %0.4f", cpi);
            $display("IPC                   : %0.4f", ipc);

            $display(
                "Possible bank edges   : %0d",
                possible_bank_edges[m]
            );

            $display(
                "Actual bank edges     : %0d",
                actual_bank_edges[m]
            );

            $display(
                "Bank suppression      : %0.2f%%",
                bank_suppression
            );

            $display(
                "Possible bit edges    : %0d",
                possible_bit_edges[m]
            );

            $display(
                "Actual bit edges      : %0d",
                actual_bit_edges[m]
            );

            $display(
                "Bit suppression       : %0.2f%%",
                bit_suppression
            );

            $fdisplay(
                csv_fd,
                "D%0d,%0d,%0d,%0d,%0d,%0.6f,%0.6f,%0d,%0d,%0.4f,%0d,%0d,%0.4f,%0.2f",
                m,
                cycle_count[m],
                retired[m],
                stall_count[m],
                redirect_count[m],
                cpi,
                ipc,
                possible_bank_edges[m],
                actual_bank_edges[m],
                bank_suppression,
                possible_bit_edges[m],
                actual_bit_edges[m],
                bit_suppression,
                100.0 * coverage_mode /
                NUM_INSTRUCTIONS
            );

        end

        $fclose(csv_fd);

        // ======================================
        // FINAL VERIFICATION SUMMARY
        // ======================================

        $display("====================================");
        $display(" FULL REGRESSION SUMMARY");
        $display("====================================");

        $display(
            "Simulation cycles     : %0d",
            sim_cycles
        );

        $display(
            "Instruction coverage  : %0d/185",
            coverage_total
        );

        $display(
            "Total checks          : %0d",
            checks
        );

        $display(
            "Passed                : %0d",
            passed
        );

        $display(
            "Failed                : %0d",
            failed
        );

        if (failed == 0) begin

            $display(
                "MODULE 25 FULL RV32I REGRESSION PASSED"
            );

            $finish;

        end

        else begin

            $fatal(
                1,
                "MODULE 25 FULL RV32I REGRESSION FAILED"
            );

        end

    end

endmodule

