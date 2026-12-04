
`ifndef RISCV_RETIRE_ITEM_SVH
`define RISCV_RETIRE_ITEM_SVH

class riscv_retire_item extends uvm_sequence_item;

    // ==========================================
    // ARCHITECTURAL RETIREMENT FIELDS
    // ==========================================

    logic valid;

    logic [63:0] order;

    logic [31:0] pc;
    logic [31:0] instr;
    logic [31:0] next_pc;

    logic reg_write;

    logic [4:0] rd;

    logic [31:0] rd_data;

    logic mem_read;
    logic mem_write;

    logic [31:0] mem_addr;
    logic [31:0] mem_wdata;
    logic [31:0] mem_rdata;

    logic [3:0] mem_rmask;
    logic [3:0] mem_wmask;

    // Verification metadata.

    logic [2:0] power_mode;

    int unsigned reset_epoch;

    time sample_time;

    // ==========================================
    // UVM FACTORY REGISTRATION
    // ==========================================

    `uvm_object_utils_begin(riscv_retire_item)

        `uvm_field_int(valid, UVM_ALL_ON)

        `uvm_field_int(order, UVM_ALL_ON)

        `uvm_field_int(pc, UVM_ALL_ON)
        `uvm_field_int(instr, UVM_ALL_ON)
        `uvm_field_int(next_pc, UVM_ALL_ON)

        `uvm_field_int(reg_write, UVM_ALL_ON)

        `uvm_field_int(rd, UVM_ALL_ON)
        `uvm_field_int(rd_data, UVM_ALL_ON)

        `uvm_field_int(mem_read, UVM_ALL_ON)
        `uvm_field_int(mem_write, UVM_ALL_ON)

        `uvm_field_int(mem_addr, UVM_ALL_ON)
        `uvm_field_int(mem_wdata, UVM_ALL_ON)
        `uvm_field_int(mem_rdata, UVM_ALL_ON)

        `uvm_field_int(mem_rmask, UVM_ALL_ON)
        `uvm_field_int(mem_wmask, UVM_ALL_ON)

        `uvm_field_int(power_mode, UVM_ALL_ON | UVM_NOCOMPARE)

        `uvm_field_int(reset_epoch, UVM_ALL_ON | UVM_NOCOMPARE)

        `uvm_field_int(sample_time, UVM_ALL_ON | UVM_NOCOMPARE)

    `uvm_object_utils_end

    // ==========================================
    // CONSTRUCTOR
    // ==========================================

    function new(
        string name = "riscv_retire_item"
    );

        super.new(name);

    endfunction

    // ==========================================
    // CONVERT TO REFERENCE MODEL PACKET
    // ==========================================

    function rv32i_retire_t to_packet();

        rv32i_retire_t packet;

        packet = '0;

        packet.valid = valid;
        packet.order = order;

        packet.pc = pc;
        packet.instr = instr;
        packet.next_pc = next_pc;

        packet.reg_write = reg_write;

        packet.rd = rd;
        packet.rd_data = rd_data;

        packet.mem_read = mem_read;
        packet.mem_write = mem_write;

        packet.mem_addr = mem_addr;
        packet.mem_wdata = mem_wdata;
        packet.mem_rdata = mem_rdata;

        packet.mem_rmask = mem_rmask;
        packet.mem_wmask = mem_wmask;

        return packet;

    endfunction

    // ==========================================
    // LOAD FROM REFERENCE MODEL PACKET
    // ==========================================

    function void from_packet(
        input rv32i_retire_t packet
    );

        valid = packet.valid;
        order = packet.order;

        pc = packet.pc;
        instr = packet.instr;
        next_pc = packet.next_pc;

        reg_write = packet.reg_write;

        rd = packet.rd;
        rd_data = packet.rd_data;

        mem_read = packet.mem_read;
        mem_write = packet.mem_write;

        mem_addr = packet.mem_addr;
        mem_wdata = packet.mem_wdata;
        mem_rdata = packet.mem_rdata;

        mem_rmask = packet.mem_rmask;
        mem_wmask = packet.mem_wmask;

    endfunction

    // ==========================================
    // UNKNOWN VALUE DETECTION
    // ==========================================

    function bit has_unknown();

        return $isunknown(to_packet());

    endfunction

    // ==========================================
    // ARCHITECTURAL COMPARISON
    // ==========================================

    function bit matches_packet(
        input rv32i_retire_t expected
    );

        if (has_unknown() ||
            $isunknown(expected))

            return 0;

        return (to_packet() === expected);

    endfunction

    // ==========================================
    // STRING REPRESENTATION
    // ==========================================

    virtual function string convert2string();

        return $sformatf(

            "D%0d epoch=%0d order=%0d PC=%08h instr=%08h next_PC=%08h reg_write=%b rd=%0d rd_data=%08h mem_read=%b mem_write=%b mem_addr=%08h",

            power_mode,
            reset_epoch,
            order,
            pc,
            instr,
            next_pc,
            reg_write,
            rd,
            rd_data,
            mem_read,
            mem_write,
            mem_addr

        );

    endfunction

endclass

`endif

