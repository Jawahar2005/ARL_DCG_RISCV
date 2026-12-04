
`timescale 1ns/1ps

module riscv_core_low_power_tb;

    localparam int MODES = 5;

    logic clk = 1'b0;
    logic rst_n = 1'b0;
    logic halt_req = 1'b0;
    logic test_en = 1'b0;

    always #5 clk = ~clk;

    // Architectural retirement packet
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

    retire_packet_t trace [0:MODES-1];

    wire [MODES-1:0] halted;
    wire [MODES-1:0] fault_halted;

    wire [31:0] current_pc [0:MODES-1];

    wire [63:0] cycle_count [0:MODES-1];
    wire [63:0] instruction_count [0:MODES-1];
    wire [63:0] stall_count [0:MODES-1];
    wire [63:0] redirect_count [0:MODES-1];

    wire [63:0] possible_edges [0:MODES-1];
    wire [63:0] actual_edges [0:MODES-1];

    wire [63:0] possible_bits [0:MODES-1];
    wire [63:0] actual_bits [0:MODES-1];

    logic [31:0] shadow_regs [0:31];

    int passed = 0;
    int failed = 0;
    int retired = 0;

    bit done = 0;

    // Instantiate D0 through D4
    generate
        for (genvar g = 0; g < MODES; g++) begin : GEN_CORE

            localparam logic [2:0] MODE = g;

            riscv_core_low_power #(
                .RESET_PC(32'h00000000),
                .IMEM_DEPTH(1024),
                .DMEM_BYTES(4096),
                .INIT_FILE(
                    "../programs/hex/low_power_test.hex"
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

            assign possible_edges[g] =
                dut.u_cgu.possible_bank_edges;

            assign actual_edges[g] =
                dut.u_cgu.actual_bank_edges;

            assign possible_bits[g] =
                dut.u_cgu.possible_bit_edges;

            assign actual_bits[g] =
                dut.u_cgu.actual_bit_edges;

        end
    endgenerate

    // Common checking task
    task automatic check(
        input logic condition,
        input string message
    );
        if (condition === 1'b1) begin
            passed++;
        end
        else begin
            failed++;
            $error("FAIL: %s", message);
        end
    endtask

    task automatic check_reg(
        input int index,
        input logic [31:0] expected
    );
        check(
            shadow_regs[index] === expected,
            $sformatf(
                "x%0d expected=%h actual=%h",
                index, expected, shadow_regs[index]
            )
        );
    endtask

    // Sample retirement before NBA updates
    always @(posedge clk) begin
        if (rst_n && !halt_req && !done) begin

            for (int m = 0; m < MODES; m++) begin
                check(
                    fault_halted[m] === 1'b0,
                    $sformatf("D%0d unexpected fault", m)
                );
            end

            // Compare all gated modes with D0
            for (int m = 1; m < MODES; m++) begin

                check(
                    trace[m].valid === trace[0].valid,
                    $sformatf(
                        "D%0d retirement validity", m
                    )
                );

                if (trace[0].valid === 1'b1) begin

                    check(
                        trace[m] === trace[0],
                        $sformatf(
                            "D%0d retirement mismatch PC=%h",
                            m, trace[0].pc
                        )
                    );

                    if (trace[m] !== trace[0]) begin
                        $display(
                            "D0 packet = %h", trace[0]
                        );
                        $display(
                            "D%0d packet = %h", m, trace[m]
                        );
                    end
                end
            end

            if (trace[0].valid === 1'b1) begin

                check(
                    trace[0].order === 64'(retired),
                    "Retirement order"
                );

                retired++;

                $display(
                    "RETIRE %0d PC=%h INSTR=%h RD=%0d DATA=%h",
                    retired,
                    trace[0].pc,
                    trace[0].instr,
                    trace[0].rd,
                    trace[0].rd_data
                );

                if (trace[0].reg_write) begin

                    check(
                        trace[0].rd != 5'd0,
                        "No architectural write to x0"
                    );

                    if (trace[0].rd != 5'd0)
                        shadow_regs[trace[0].rd] =
                            trace[0].rd_data;
                end

                // Check the directed store
                if (trace[0].mem_write) begin
                    check(
                        trace[0].mem_addr === 32'd0,
                        "Store address"
                    );
                    check(
                        trace[0].mem_wdata === 32'd15,
                        "Store data"
                    );
                    check(
                        trace[0].mem_wmask === 4'b1111,
                        "Store mask"
                    );
                end

                // Check the directed load
                if (trace[0].mem_read) begin
                    check(
                        trace[0].mem_addr === 32'd0,
                        "Load address"
                    );
                    check(
                        trace[0].mem_rdata === 32'd15,
                        "Load data"
                    );
                    check(
                        trace[0].mem_rmask === 4'b1111,
                        "Load mask"
                    );
                end

                if (trace[0].reg_write &&
                    trace[0].rd == 5'd31 &&
                    trace[0].rd_data == 32'd1)
                    done = 1'b1;

            end
        end
    end

    initial begin

        foreach (shadow_regs[i])
            shadow_regs[i] = 32'd0;

        $display("======================================");
        $display(" ARL-DCG PROCESSOR D0-D4 REGRESSION");
        $display("======================================");

        repeat (5) @(negedge clk);
        rst_n = 1'b1;

        // Wait for completion marker
        wait (done);

        // Allow retirement counter NBA updates
        @(negedge clk);
        halt_req = 1'b1;
        #1;

        // Independent expected register results
        check_reg(0,  32'd0);
        check_reg(1,  32'd5);
        check_reg(2,  32'd10);
        check_reg(3,  32'd15);
        check_reg(4,  32'd5);
        check_reg(5,  32'd0);
        check_reg(6,  32'd15);
        check_reg(7,  32'd15);
        check_reg(8,  32'd15);
        check_reg(9,  32'd20);
        check_reg(10, 32'd42);
        check_reg(11, 32'd56);
        check_reg(12, 32'd7);
        check_reg(13, 32'h12345000);
        check_reg(14, 32'd68);
        check_reg(31, 32'd1);

        check(retired == 18, "Expected 18 retirements");

        for (int m = 0; m < MODES; m++) begin

            check(
                instruction_count[m] === 64'd18,
                $sformatf(
                    "D%0d instruction count", m
                )
            );

            check(
                redirect_count[m] === 64'd2,
                $sformatf(
                    "D%0d redirect count", m
                )
            );

            check(
                cycle_count[m] === cycle_count[0],
                $sformatf(
                    "D%0d cycle equivalence", m
                )
            );

            check(
                actual_edges[m] <= possible_edges[m],
                $sformatf(
                    "D%0d valid clock edge count", m
                )
            );

        end

        // Physical clock activity checks
        check(
            actual_edges[0] === possible_edges[0],
            "D0 ungated clock activity"
        );

        check(
            actual_edges[1] < actual_edges[0],
            "D1 clock edge suppression"
        );

        check(
            actual_edges[2] <= actual_edges[1],
            "D2 resource-aware suppression"
        );

        check(
            actual_edges[3] <= actual_edges[2],
            "D3 data-aware suppression"
        );

        check(
            actual_edges[4] === actual_edges[3],
            "D4 same clock activity as D3"
        );

        $display("======================================");
        $display(" CLOCK ACTIVITY RESULTS");
        $display("======================================");

        for (int m = 0; m < MODES; m++) begin

            $display(
                "D%0d: cycles=%0d instructions=%0d",
                m, cycle_count[m], instruction_count[m]
            );

            $display(
                "D%0d: possible=%0d actual=%0d",
                m, possible_edges[m], actual_edges[m]
            );

            if (possible_edges[m] != 0)
                $display(
                    "D%0d: bank suppression=%0.2f%%",
                    m,
                    100.0 *
                    (real'(possible_edges[m]) -
                     real'(actual_edges[m])) /
                    real'(possible_edges[m])
                );

            if (possible_bits[m] != 0)
                $display(
                    "D%0d: bit suppression=%0.2f%%",
                    m,
                    100.0 *
                    (real'(possible_bits[m]) -
                     real'(actual_bits[m])) /
                    real'(possible_bits[m])
                );

        end

        $display("======================================");
        $display(" Total checks : %0d", passed + failed);
        $display(" Passed       : %0d", passed);
        $display(" Failed       : %0d", failed);
        $display(" Retired      : %0d", retired);

        if (failed == 0) begin
            $display(" MODULE 25 SMOKE TEST PASSED");
            $finish;
        end
        else begin
            $fatal(1, "MODULE 25 SMOKE TEST FAILED");
        end

    end

    // Prevent infinite simulation
    initial begin
        #10000;
        $fatal(1, "TIMEOUT: Completion marker not reached");
    end

endmodule

