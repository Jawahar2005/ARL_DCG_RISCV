
module riscv_core_baseline #(

    parameter logic [31:0] RESET_PC = 32'h00000000,
    parameter int IMEM_DEPTH = 1024,
    parameter int DMEM_BYTES = 4096,
    parameter string INIT_FILE = ""

)(

    input logic clk,
    input logic rst_n,
    input logic halt_req,

    output logic halted,
    output logic fault_halted,

    output logic [31:0] current_pc,

    // Architectural retirement interface
    output logic retire_valid,
    output logic [63:0] retire_order,
    output logic [31:0] retire_pc,
    output logic [31:0] retire_instr,
    output logic [31:0] retire_next_pc,

    output logic retire_reg_write,
    output logic [4:0] retire_rd,
    output logic [31:0] retire_rd_data,

    output logic retire_mem_read,
    output logic retire_mem_write,
    output logic [31:0] retire_mem_addr,
    output logic [31:0] retire_mem_wdata,
    output logic [31:0] retire_mem_rdata,

    output logic [3:0] retire_mem_rmask,
    output logic [3:0] retire_mem_wmask,

    // Performance counters
    output logic [63:0] cycle_count,
    output logic [63:0] instruction_count,
    output logic [63:0] stall_count,
    output logic [63:0] redirect_count

);

    // =====================================
    // INSTRUCTION FETCH SIGNALS
    // =====================================

    logic [31:0] if_pc;
    logic [31:0] if_pc_plus4;
    logic [31:0] if_instruction;
    logic if_addr_error;

    // =====================================
    // INSTRUCTION DECODE SIGNALS
    // =====================================

    logic id_valid;
    logic [31:0] id_pc;
    logic [31:0] id_instruction;
    logic id_fetch_error;

    logic [6:0] id_opcode;
    logic [2:0] id_funct3;
    logic [6:0] id_funct7;

    logic [4:0] id_rs1;
    logic [4:0] id_rs2;
    logic [4:0] id_rd;

    logic [31:0] rf_rs1_data;
    logic [31:0] rf_rs2_data;

    logic [31:0] id_rs1_data;
    logic [31:0] id_rs2_data;
    logic [31:0] id_imm;

    logic id_rs1_required;
    logic id_rs2_required;

    logic [3:0] id_alu_ctrl;
    logic id_alu_illegal;
    logic id_illegal;

    logic id_reg_write;
    logic id_mem_read;
    logic id_mem_write;
    logic id_branch;
    logic id_jump;
    logic id_jalr;

    logic [2:0] id_imm_sel;
    logic [1:0] id_src_a_sel;
    logic id_src_b_sel;
    logic [1:0] id_wb_sel;
    logic [1:0] id_mem_size;
    logic id_load_unsigned;

    // =====================================
    // EXECUTION STAGE SIGNALS
    // =====================================

    logic ex_valid;

    logic [31:0] ex_pc;
    logic [31:0] ex_instruction;

    logic [31:0] ex_rs1_data;
    logic [31:0] ex_rs2_data;
    logic [31:0] ex_imm;

    logic [4:0] ex_rd;
    logic [2:0] ex_funct3;

    logic [3:0] ex_alu_ctrl;

    logic ex_reg_write;
    logic ex_mem_read;
    logic ex_mem_write;
    logic ex_branch;
    logic ex_jump;
    logic ex_jalr;

    logic [1:0] ex_src_a_sel;
    logic ex_src_b_sel;
    logic [1:0] ex_wb_sel;
    logic [1:0] ex_mem_size;
    logic ex_load_unsigned;

    logic ex_decode_error;
    logic ex_fetch_error;

    logic [31:0] ex_operand_a;
    logic [31:0] ex_operand_b;
    logic [31:0] ex_alu_result;
    logic ex_alu_zero;

    logic [31:0] ex_pc_plus4;

    logic [31:0] ex_mem_rdata;
    logic ex_mem_error;

    logic ex_branch_taken;
    logic ex_redirect_valid;
    logic [31:0] ex_redirect_pc;

    logic ex_target_misaligned;
    logic ex_branch_illegal;

    logic ex_ready;
    logic ex_fault;

    // =====================================
    // WRITEBACK SIGNALS
    // =====================================

    logic wb_write_en;
    logic [31:0] wb_write_data;

    logic ex_result_ready;

    // =====================================
    // HAZARD CONTROL SIGNALS
    // =====================================

    logic pc_stall;

    logic if_id_stall;
    logic if_id_flush;

    logic id_ex_stall;
    logic id_ex_flush;

    logic dependency_stall;
    logic redirect_accept;
    logic ex_commit;
    logic id_advance;
    logic fetch_accept;
    logic fault_accept;
    logic pipeline_stall;

    logic [3:0] mem_access_mask;

    // =====================================
    // PROCESSOR STATUS
    // =====================================

    assign halted = halt_req || fault_halted;

    assign current_pc = if_pc;

    // Current memory implementation has
    // asynchronous reads and single-cycle writes.
    assign ex_ready = 1'b1;

    assign ex_result_ready =
        ex_valid && ex_ready && !ex_fault;

    // =====================================
    // STAGE 1: INSTRUCTION FETCH
    // =====================================

    program_counter #(
        .RESET_PC(RESET_PC)
    ) u_pc (

        .clk(clk),
        .rst_n(rst_n),

        .stall(pc_stall),

        .redirect_valid(redirect_accept),
        .redirect_pc(ex_redirect_pc),

        .pc(if_pc),
        .pc_plus4(if_pc_plus4)

    );

    instruction_memory #(

        .MEM_DEPTH(IMEM_DEPTH),
        .BASE_ADDR(RESET_PC),
        .INIT_FILE(INIT_FILE)

    ) u_imem (

        .addr(if_pc),
        .instruction(if_instruction),
        .addr_error(if_addr_error)

    );

    // =====================================
    // IF/ID PIPELINE REGISTER
    //
    // Reference integration implementation.
    // Replace with Module 11 after matching
    // its exact port names and semantics.
    // =====================================

    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            id_valid       <= 1'b0;
            id_pc          <= 32'd0;
            id_instruction <= 32'h00000013;
            id_fetch_error <= 1'b0;

        end
        else if (if_id_flush) begin

            id_valid       <= 1'b0;
            id_pc          <= 32'd0;
            id_instruction <= 32'h00000013;
            id_fetch_error <= 1'b0;

        end
        else if (!if_id_stall) begin

            id_valid       <= fetch_accept;
            id_pc          <= if_pc;
            id_instruction <= if_instruction;
            id_fetch_error <= if_addr_error;

        end

    end

    // =====================================
    // STAGE 2: INSTRUCTION DECODE
    // =====================================

    assign id_opcode = id_instruction[6:0];
    assign id_rd     = id_instruction[11:7];
    assign id_funct3 = id_instruction[14:12];
    assign id_rs1    = id_instruction[19:15];
    assign id_rs2    = id_instruction[24:20];
    assign id_funct7 = id_instruction[31:25];

    alu_control u_alu_control (

        .opcode(id_opcode),
        .funct3(id_funct3),
        .funct7(id_funct7),

        .alu_ctrl(id_alu_ctrl),
        .illegal(id_alu_illegal)

    );

    control_unit u_control (

        .opcode(id_opcode),
        .funct3(id_funct3),
        .alu_illegal(id_alu_illegal),

        .reg_write(id_reg_write),
        .mem_read(id_mem_read),
        .mem_write(id_mem_write),

        .branch(id_branch),
        .jump(id_jump),
        .jalr(id_jalr),

        .imm_sel(id_imm_sel),

        .src_a_sel(id_src_a_sel),
        .src_b_sel(id_src_b_sel),

        .wb_sel(id_wb_sel),

        .mem_size(id_mem_size),
        .load_unsigned(id_load_unsigned),

        .illegal(id_illegal)

    );

    immediate_generator u_imm (

        .instruction(id_instruction),
        .imm_sel(id_imm_sel),
        .imm_out(id_imm)

    );

    register_file u_rf (

        .clk(clk),
        .rst_n(rst_n),

        .write_en(wb_write_en),

        .rs1_addr(id_rs1),
        .rs2_addr(id_rs2),

        .rd_addr(ex_rd),
        .write_data(wb_write_data),

        .rs1_data(rf_rs1_data),
        .rs2_data(rf_rs2_data)

    );

    // =====================================
    // BASIC OPERAND USAGE DECODER
    //
    // Functional dependency information.
    // Not the proposed adaptive PMU.
    // =====================================

    always_comb begin

        id_rs1_required = 1'b0;
        id_rs2_required = 1'b0;

        if (id_valid &&
            !id_illegal &&
            !id_fetch_error) begin

            case (id_opcode)

                7'h33, 7'h23, 7'h63: begin
                    id_rs1_required = 1'b1;
                    id_rs2_required = 1'b1;
                end

                7'h13, 7'h03, 7'h67: begin
                    id_rs1_required = 1'b1;
                end

                default: begin
                    id_rs1_required = 1'b0;
                    id_rs2_required = 1'b0;
                end

            endcase

        end

    end

    // =====================================
    // FORWARDING LOGIC
    //
    // Reference implementation for Module 13.
    // =====================================

    always_comb begin

        id_rs1_data = rf_rs1_data;
        id_rs2_data = rf_rs2_data;

        dependency_stall = 1'b0;

        if (id_valid &&
            ex_valid &&
            ex_reg_write &&
            !ex_fault &&
            (ex_rd != 5'd0)) begin

            if (id_rs1_required &&
                (id_rs1 == ex_rd)) begin

                if (ex_result_ready)
                    id_rs1_data = wb_write_data;
                else
                    dependency_stall = 1'b1;

            end

            if (id_rs2_required &&
                (id_rs2 == ex_rd)) begin

                if (ex_result_ready)
                    id_rs2_data = wb_write_data;
                else
                    dependency_stall = 1'b1;

            end

        end

    end

    // =====================================
    // ID/EX PIPELINE REGISTER
    //
    // Reference integration implementation.
    // Replace with Module 12 after checking
    // its exact interface.
    // =====================================

    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            ex_valid         <= 1'b0;
            ex_pc            <= 32'd0;
            ex_instruction   <= 32'h00000013;

            ex_rs1_data      <= 32'd0;
            ex_rs2_data      <= 32'd0;
            ex_imm           <= 32'd0;

            ex_rd            <= 5'd0;
            ex_funct3        <= 3'd0;
            ex_alu_ctrl      <= 4'd0;

            ex_reg_write     <= 1'b0;
            ex_mem_read      <= 1'b0;
            ex_mem_write     <= 1'b0;

            ex_branch        <= 1'b0;
            ex_jump          <= 1'b0;
            ex_jalr          <= 1'b0;

            ex_src_a_sel     <= 2'd0;
            ex_src_b_sel     <= 1'b0;
            ex_wb_sel        <= 2'd0;

            ex_mem_size      <= 2'd2;
            ex_load_unsigned <= 1'b0;

            ex_decode_error  <= 1'b0;
            ex_fetch_error   <= 1'b0;

        end
        else if (!id_ex_stall) begin

            ex_valid <= id_advance && !id_ex_flush;

            // Ordinary functional register updates.
            // No data-aware or resource-aware gating.

            ex_pc            <= id_pc;
            ex_instruction   <= id_instruction;

            ex_rs1_data      <= id_rs1_data;
            ex_rs2_data      <= id_rs2_data;
            ex_imm           <= id_imm;

            ex_rd            <= id_rd;
            ex_funct3        <= id_funct3;
            ex_alu_ctrl      <= id_alu_ctrl;

            ex_reg_write     <= id_reg_write;
            ex_mem_read      <= id_mem_read;
            ex_mem_write     <= id_mem_write;

            ex_branch        <= id_branch;
            ex_jump          <= id_jump;
            ex_jalr          <= id_jalr;

            ex_src_a_sel     <= id_src_a_sel;
            ex_src_b_sel     <= id_src_b_sel;
            ex_wb_sel        <= id_wb_sel;

            ex_mem_size      <= id_mem_size;
            ex_load_unsigned <= id_load_unsigned;

            ex_decode_error  <= id_illegal;
            ex_fetch_error   <= id_fetch_error;

        end

    end

    // =====================================
    // STAGE 3: EXECUTION
    // =====================================

    assign ex_pc_plus4 = ex_pc + 32'd4;

    // ALU operand A multiplexer
    always_comb begin

        case (ex_src_a_sel)

            2'b00: ex_operand_a = ex_rs1_data;
            2'b01: ex_operand_a = ex_pc;
            2'b10: ex_operand_a = 32'd0;

            default: ex_operand_a = 32'd0;

        endcase

    end

    // ALU operand B multiplexer
    assign ex_operand_b =
        ex_src_b_sel ? ex_imm : ex_rs2_data;

    alu u_alu (

        .operand_a(ex_operand_a),
        .operand_b(ex_operand_b),

        .alu_ctrl(riscv_pkg::alu_op_t'(ex_alu_ctrl)),

        .result(ex_alu_result),
        .zero(ex_alu_zero)

    );

    // =====================================
    // BRANCH AND JUMP UNIT
    // =====================================

    branch_unit u_branch (

        .ex_valid(ex_valid &&
                  !ex_decode_error &&
                  !ex_fetch_error),

        .branch(ex_branch),
        .jump(ex_jump),
        .jalr(ex_jalr),

        .funct3(ex_funct3),

        .pc(ex_pc),
        .rs1_data(ex_rs1_data),
        .rs2_data(ex_rs2_data),
        .imm_out(ex_imm),

        .branch_taken(ex_branch_taken),

        .redirect_valid(ex_redirect_valid),
        .redirect_pc(ex_redirect_pc),

        .target_misaligned(ex_target_misaligned),
        .illegal(ex_branch_illegal)

    );

    // =====================================
    // DATA MEMORY
    // Requires corrected Module 8 interface.
    // =====================================

    data_memory #(

        .MEM_BYTES(DMEM_BYTES),
        .BASE_ADDR(32'h00000000)

    ) u_dmem (

        .clk(clk),
        .rst_n(rst_n),

        .mem_read(ex_valid &&
                  !ex_decode_error &&
                  !ex_fetch_error &&
                  ex_mem_read),

        .mem_write(ex_valid &&
                   !ex_decode_error &&
                   !ex_fetch_error &&
                   ex_mem_write),

        .write_commit(ex_commit && rst_n),

        .addr(ex_alu_result),
        .write_data(ex_rs2_data),

        .mem_size(ex_mem_size),
        .load_unsigned(ex_load_unsigned),

        .read_data(ex_mem_rdata),
        .addr_error(ex_mem_error)

    );

    // =====================================
    // EXECUTION FAULT DETECTION
    // =====================================

    assign ex_fault = ex_valid && (

        ex_decode_error     ||
        ex_fetch_error      ||
        ex_mem_error        ||
        ex_target_misaligned ||
        ex_branch_illegal

    );

    // =====================================
    // WRITEBACK MULTIPLEXER
    //
    // Reference implementation for Module 10.
    // =====================================

    always_comb begin

        case (ex_wb_sel)

            2'b00: wb_write_data = ex_alu_result;
            2'b01: wb_write_data = ex_mem_rdata;
            2'b10: wb_write_data = ex_pc_plus4;
            2'b11: wb_write_data = ex_imm;

            default: wb_write_data = 32'd0;

        endcase

    end

    assign wb_write_en =

        rst_n &&
        ex_commit &&
        ex_reg_write &&
        (ex_rd != 5'd0);

    // =====================================
    // HAZARD DETECTION UNIT
    // =====================================

    hazard_unit u_hazard (

        .id_valid(id_valid),
        .ex_valid(ex_valid),
        .ex_ready(ex_ready),

        .dependency_stall(dependency_stall),

        .ex_redirect_valid(ex_redirect_valid),
        .ex_fault(ex_fault),

        .fetch_ready(1'b1),

        .halt_req(halted || !rst_n),

        .pc_stall(pc_stall),

        .if_id_stall(if_id_stall),
        .if_id_flush(if_id_flush),

        .id_ex_stall(id_ex_stall),
        .id_ex_flush(id_ex_flush),

        .redirect_accept(redirect_accept),
        .ex_commit(ex_commit),

        .id_advance(id_advance),
        .fetch_accept(fetch_accept),

        .fault_accept(fault_accept),
        .pipeline_stall(pipeline_stall)

    );

    // =====================================
    // PERSISTENT FAULT STATUS
    // =====================================

    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n)
            fault_halted <= 1'b0;

        else if (fault_accept)
            fault_halted <= 1'b1;

    end

    // =====================================
    // RETIREMENT INTERFACE
    // Sample at the committing rising edge.
    // =====================================

    assign retire_valid = rst_n && ex_commit;

    assign retire_order = instruction_count;

    assign retire_pc = ex_pc;
    assign retire_instr = ex_instruction;

    assign retire_next_pc =
        redirect_accept ?
        ex_redirect_pc : ex_pc_plus4;

    assign retire_reg_write = wb_write_en;

    assign retire_rd =
        wb_write_en ? ex_rd : 5'd0;

    assign retire_rd_data =
        wb_write_en ? wb_write_data : 32'd0;

    assign retire_mem_read =
        retire_valid && ex_mem_read;

    assign retire_mem_write =
        retire_valid && ex_mem_write;

    assign retire_mem_addr =

        (retire_mem_read || retire_mem_write) ?
        ex_alu_result : 32'd0;

    // Byte-lane mask convention:
    // mask and data refer to an aligned word.

    always_comb begin

        case (ex_mem_size)

            2'b00:
                mem_access_mask =
                    4'b0001 << ex_alu_result[1:0];

            2'b01:
                mem_access_mask =
                    4'b0011 << ex_alu_result[1:0];

            2'b10:
                mem_access_mask = 4'b1111;

            default:
                mem_access_mask = 4'b0000;

        endcase

    end

    assign retire_mem_rmask =
        retire_mem_read ? mem_access_mask : 4'd0;

    assign retire_mem_wmask =
        retire_mem_write ? mem_access_mask : 4'd0;

    assign retire_mem_wdata =

        retire_mem_write ?
        (ex_rs2_data <<
         (8 * ex_alu_result[1:0])) : 32'd0;

    assign retire_mem_rdata =

        retire_mem_read ?
        (ex_mem_rdata <<
         (8 * ex_alu_result[1:0])) : 32'd0;

    // =====================================
    // PERFORMANCE COUNTERS
    // =====================================

    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            cycle_count       <= 64'd0;
            instruction_count <= 64'd0;
            stall_count       <= 64'd0;
            redirect_count    <= 64'd0;

        end
        else if (!halted) begin

            cycle_count <= cycle_count + 64'd1;

            if (retire_valid)
                instruction_count <=
                    instruction_count + 64'd1;

            if (pipeline_stall)
                stall_count <= stall_count + 64'd1;

            if (redirect_accept)
                redirect_count <= redirect_count + 64'd1;

        end

    end

endmodule

