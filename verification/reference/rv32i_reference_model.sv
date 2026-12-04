
package rv32i_reference_pkg;

    // ==========================================
    // ARCHITECTURAL RETIREMENT TRANSACTION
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

    } rv32i_retire_t;

    // ==========================================
    // REFERENCE MODEL CLASS
    // ==========================================

    class rv32i_reference_model;

        localparam int IMEM_DEPTH = 1024;
        localparam int DMEM_BYTES = 4096;

        logic [31:0] regs [0:31];

        logic [31:0] imem [0:IMEM_DEPTH-1];

        logic [7:0] dmem [0:DMEM_BYTES-1];

        logic [31:0] pc;

        logic [63:0] retired_count;

        bit faulted;

        string fault_reason;

        // ======================================
        // CONSTRUCTOR
        // ======================================

        function new();

            foreach (imem[i])
                imem[i] = 32'h00000013;

            reset();

        endfunction

        // ======================================
        // RESET ARCHITECTURAL STATE
        // ======================================

        function void reset(
            input logic [31:0] reset_pc = 0
        );

            foreach (regs[i])
                regs[i] = 0;

            foreach (dmem[i])
                dmem[i] = 0;

            pc = reset_pc;

            retired_count = 0;

            faulted = 0;

            fault_reason = "";

        endfunction

        // ======================================
        // LOAD PROGRAM
        // ======================================

        function void load_program(
            input string filename
        );

            int fd;

            fd = $fopen(filename, "r");

            if (fd == 0)
                $fatal(
                    1,
                    "Reference model cannot open %s",
                    filename
                );

            $fclose(fd);

            foreach (imem[i])
                imem[i] = 32'h00000013;

            $readmemh(filename, imem);

        endfunction

        // ======================================
        // REGISTER READ
        // ======================================

        function logic [31:0] read_reg(
            input logic [4:0] addr
        );

            if (addr == 0)
                return 32'b0;

            return regs[addr];

        endfunction

        // ======================================
        // FAULT HANDLING
        // ======================================

        function void set_fault(
            input string reason
        );

            faulted = 1;

            fault_reason = reason;

        endfunction

        // ======================================
        // DATA MEMORY ADDRESS VALIDATION
        // ======================================

        function bit valid_mem_access(
            input logic [31:0] addr,
            input int size
        );

            if ($isunknown(addr))
                return 0;

            if (size != 1 &&
                size != 2 &&
                size != 4)
                return 0;

            if (addr > DMEM_BYTES - size)
                return 0;

            if ((addr % size) != 0)
                return 0;

            return 1;

        endfunction

        // ======================================
        // RAW LITTLE-ENDIAN MEMORY READ
        // ======================================

        function logic [31:0] read_memory(
            input logic [31:0] addr,
            input int size
        );

            logic [31:0] data;

            data = 0;

            for (int i = 0; i < size; i++)
                data[i*8 +: 8] = dmem[addr+i];

            return data;

        endfunction

        // ======================================
        // RAW LITTLE-ENDIAN MEMORY WRITE
        // ======================================

        function void write_memory(
            input logic [31:0] addr,
            input int size,
            input logic [31:0] data
        );

            for (int i = 0; i < size; i++)
                dmem[addr+i] = data[i*8 +: 8];

        endfunction

        // ======================================
        // MEMORY BYTE MASK
        // ======================================

        function logic [3:0] byte_mask(
            input int size,
            input logic [1:0] lane
        );

            logic [3:0] mask;

            case (size)

                1: mask = 4'b0001;
                2: mask = 4'b0011;
                4: mask = 4'b1111;

                default: mask = 0;

            endcase

            return mask << lane;

        endfunction

        // ======================================
        // EXECUTE ONE ARCHITECTURAL INSTRUCTION
        // ======================================

        function rv32i_retire_t step();

            rv32i_retire_t txn;

            logic [31:0] instr;

            logic [6:0] opcode;
            logic [2:0] funct3;
            logic [6:0] funct7;

            logic [4:0] rs1;
            logic [4:0] rs2;
            logic [4:0] rd;

            logic [31:0] a;
            logic [31:0] b;

            logic [31:0] imm_i;
            logic [31:0] imm_s;
            logic [31:0] imm_b;
            logic [31:0] imm_u;
            logic [31:0] imm_j;

            logic [31:0] result;
            logic [31:0] next_pc;

            logic [31:0] mem_addr;
            logic [31:0] raw_data;

            logic [31:0] store_data;

            logic [1:0] lane;

            int mem_size;

            bit legal;
            bit write_rd;
            bit branch_taken;
            bit load_unsigned;

            txn = '0;

            if (faulted)
                return txn;

            // ----------------------------------
            // INSTRUCTION FETCH
            // ----------------------------------

            if ($isunknown(pc) ||
                pc[1:0] != 0 ||
                pc >= IMEM_DEPTH*4) begin

                set_fault(
                    "Invalid instruction fetch address"
                );

                return txn;

            end

            instr = imem[pc >> 2];

            if ($isunknown(instr)) begin

                set_fault("Unknown instruction");

                return txn;

            end

            // ----------------------------------
            // INSTRUCTION FIELD EXTRACTION
            // ----------------------------------

            opcode = instr[6:0];
            funct3 = instr[14:12];
            funct7 = instr[31:25];

            rd  = instr[11:7];
            rs1 = instr[19:15];
            rs2 = instr[24:20];

            a = read_reg(rs1);
            b = read_reg(rs2);

            // ----------------------------------
            // IMMEDIATE DECODING
            // ----------------------------------

            imm_i = {
                {20{instr[31]}},
                instr[31:20]
            };

            imm_s = {
                {20{instr[31]}},
                instr[31:25],
                instr[11:7]
            };

            imm_b = {
                {19{instr[31]}},
                instr[31],
                instr[7],
                instr[30:25],
                instr[11:8],
                1'b0
            };

            imm_u = {
                instr[31:12],
                12'b0
            };

            imm_j = {
                {11{instr[31]}},
                instr[31],
                instr[19:12],
                instr[20],
                instr[30:21],
                1'b0
            };

            // ----------------------------------
            // DEFAULT EXECUTION STATE
            // ----------------------------------

            legal = 1;

            write_rd = 0;

            branch_taken = 0;

            load_unsigned = 0;

            result = 0;

            next_pc = pc + 4;

            mem_addr = 0;

            mem_size = 0;

            raw_data = 0;

            store_data = 0;

            // ----------------------------------
            // INDEPENDENT EXECUTION DECODER
            // ----------------------------------

            case (opcode)

                // ==============================
                // R-TYPE: 10 INSTRUCTIONS
                // ==============================

                7'h33: begin

                    write_rd = 1;

                    case ({funct7, funct3})

                        {7'h00, 3'h0}:
                            result = a + b;

                        {7'h20, 3'h0}:
                            result = a - b;

                        {7'h00, 3'h1}:
                            result = a << b[4:0];

                        {7'h00, 3'h2}:
                            result =
                                ($signed(a) < $signed(b))
                                ? 32'd1 : 32'd0;

                        {7'h00, 3'h3}:
                            result =
                                (a < b)
                                ? 32'd1 : 32'd0;

                        {7'h00, 3'h4}:
                            result = a ^ b;

                        {7'h00, 3'h5}:
                            result = a >> b[4:0];

                        {7'h20, 3'h5}:
                            result =
                                $signed(a) >>> b[4:0];

                        {7'h00, 3'h6}:
                            result = a | b;

                        {7'h00, 3'h7}:
                            result = a & b;

                        default:
                            legal = 0;

                    endcase

                end

                // ==============================
                // I-TYPE: 9 INSTRUCTIONS
                // ==============================

                7'h13: begin

                    write_rd = 1;

                    case (funct3)

                        // ADDI

                        3'h0:
                            result = a + imm_i;

                        // SLTI

                        3'h2:
                            result =
                                ($signed(a) <
                                 $signed(imm_i))
                                ? 32'd1 : 32'd0;

                        // SLTIU

                        3'h3:
                            result =
                                (a < imm_i)
                                ? 32'd1 : 32'd0;

                        // XORI

                        3'h4:
                            result = a ^ imm_i;

                        // ORI

                        3'h6:
                            result = a | imm_i;

                        // ANDI

                        3'h7:
                            result = a & imm_i;

                        // SLLI

                        3'h1: begin

                            if (funct7 == 7'h00)

                                result =
                                    a << instr[24:20];

                            else
                                legal = 0;

                        end

                        // SRLI / SRAI

                        3'h5: begin

                            if (funct7 == 7'h00)

                                result =
                                    a >> instr[24:20];

                            else if (funct7 == 7'h20)

                                result =
                                    $signed(a) >>>
                                    instr[24:20];

                            else
                                legal = 0;

                        end

                        default:
                            legal = 0;

                    endcase

                end

                // ==============================
                // LOAD: 5 INSTRUCTIONS
                // ==============================

                7'h03: begin

                    write_rd = 1;

                    mem_addr = a + imm_i;

                    case (funct3)

                        3'h0: mem_size = 1;
                        3'h1: mem_size = 2;
                        3'h2: mem_size = 4;

                        3'h4: begin

                            mem_size = 1;
                            load_unsigned = 1;

                        end

                        3'h5: begin

                            mem_size = 2;
                            load_unsigned = 1;

                        end

                        default:
                            legal = 0;

                    endcase

                    if (legal) begin

                        if (!valid_mem_access(
                            mem_addr, mem_size
                        )) begin

                            set_fault(
                                "Invalid load address"
                            );

                            return txn;

                        end

                        raw_data = read_memory(
                            mem_addr,
                            mem_size
                        );

                        case (mem_size)

                            1: begin

                                if (load_unsigned)

                                    result = {
                                        24'b0,
                                        raw_data[7:0]
                                    };

                                else

                                    result = {
                                        {24{raw_data[7]}},
                                        raw_data[7:0]
                                    };

                            end

                            2: begin

                                if (load_unsigned)

                                    result = {
                                        16'b0,
                                        raw_data[15:0]
                                    };

                                else

                                    result = {
                                        {16{raw_data[15]}},
                                        raw_data[15:0]
                                    };

                            end

                            4:
                                result = raw_data;

                        endcase

                        lane = mem_addr[1:0];

                        txn.mem_read = 1;

                        txn.mem_addr = {
                            mem_addr[31:2],
                            2'b00
                        };

                        txn.mem_rmask =
                            byte_mask(mem_size, lane);

                        txn.mem_rdata =
                            raw_data << (8 * lane);

                    end

                end

                // ==============================
                // STORE: 3 INSTRUCTIONS
                // ==============================

                7'h23: begin

                    mem_addr = a + imm_s;

                    case (funct3)

                        3'h0: mem_size = 1;
                        3'h1: mem_size = 2;
                        3'h2: mem_size = 4;

                        default:
                            legal = 0;

                    endcase

                    if (legal) begin

                        if (!valid_mem_access(
                            mem_addr, mem_size
                        )) begin

                            set_fault(
                                "Invalid store address"
                            );

                            return txn;

                        end

                        case (mem_size)

                            1:
                                store_data = {
                                    24'b0,
                                    b[7:0]
                                };

                            2:
                                store_data = {
                                    16'b0,
                                    b[15:0]
                                };

                            4:
                                store_data = b;

                        endcase

                        lane = mem_addr[1:0];

                        txn.mem_write = 1;

                        txn.mem_addr = {
                            mem_addr[31:2],
                            2'b00
                        };

                        txn.mem_wmask =
                            byte_mask(mem_size, lane);

                        txn.mem_wdata =
                            store_data << (8 * lane);

                    end

                end

                // ==============================
                // BRANCH: 6 INSTRUCTIONS
                // ==============================

                7'h63: begin

                    case (funct3)

                        // BEQ
                        3'h0:
                            branch_taken = (a == b);

                        // BNE
                        3'h1:
                            branch_taken = (a != b);

                        // BLT
                        3'h4:
                            branch_taken =
                                ($signed(a) < $signed(b));

                        // BGE
                        3'h5:
                            branch_taken =
                                ($signed(a) >= $signed(b));

                        // BLTU
                        3'h6:
                            branch_taken = (a < b);

                        // BGEU
                        3'h7:
                            branch_taken = (a >= b);

                        default:
                            legal = 0;

                    endcase

                    if (branch_taken)
                        next_pc = pc + imm_b;

                end

                // ==============================
                // LUI
                // ==============================

                7'h37: begin

                    write_rd = 1;

                    result = imm_u;

                end

                // ==============================
                // AUIPC
                // ==============================

                7'h17: begin

                    write_rd = 1;

                    result = pc + imm_u;

                end

                // ==============================
                // JAL
                // ==============================

                7'h6F: begin

                    write_rd = 1;

                    result = pc + 4;

                    next_pc = pc + imm_j;

                end

                // ==============================
                // JALR
                // ==============================

                7'h67: begin

                    if (funct3 != 0)

                        legal = 0;

                    else begin

                        write_rd = 1;

                        result = pc + 4;

                        next_pc =
                            (a + imm_i) &
                            32'hFFFFFFFE;

                    end

                end

                // ==============================
                // UNSUPPORTED INSTRUCTION
                // ==============================

                default:
                    legal = 0;

            endcase

            // ----------------------------------
            // LEGALITY AND ALIGNMENT CHECKS
            // ----------------------------------

            if (!legal) begin

                set_fault(
                    $sformatf(
                        "Illegal instruction %08h",
                        instr
                    )
                );

                txn = '0;

                return txn;

            end

            if (next_pc[1:0] != 0) begin

                set_fault(
                    "Misaligned instruction target"
                );

                txn = '0;

                return txn;

            end

            // ----------------------------------
            // ARCHITECTURAL COMMIT
            // ----------------------------------

            txn.valid = 1;

            txn.order = retired_count;

            txn.pc = pc;

            txn.instr = instr;

            txn.next_pc = next_pc;

            // Commit memory store

            if (txn.mem_write)

                write_memory(
                    mem_addr,
                    mem_size,
                    store_data
                );

            // Commit register write

            if (write_rd && rd != 0) begin

                regs[rd] = result;

                txn.reg_write = 1;

                txn.rd = rd;

                txn.rd_data = result;

            end

            // x0 must remain zero

            regs[0] = 0;

            // Advance architectural PC

            pc = next_pc;

            retired_count++;

            return txn;

        endfunction

    endclass

endpackage

