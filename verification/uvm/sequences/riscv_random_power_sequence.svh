`ifndef RISCV_RANDOM_POWER_SEQUENCE_SVH
`define RISCV_RANDOM_POWER_SEQUENCE_SVH

class riscv_random_power_sequence
    extends uvm_sequence #(riscv_control_item);

    `uvm_object_utils(riscv_random_power_sequence)

    // Configuration

    int unsigned seed = 2026;

    int unsigned num_operations = 100;

    bit stop_on_completion = 1;

    riscv_scoreboard scoreboard;

    riscv_random_power_item random_item;

    // Transaction accounting

    int unsigned generated_operations = 0;

    int unsigned executed_operations = 0;

    int unsigned driver_transactions = 0;

    int unsigned requested_cycles = 0;

    int unsigned executed_cycles = 0;

    int unsigned operation_hits[3];

    int unsigned operation_cycles[3];

    int unsigned transition_hits[3][3];

    int unsigned truncated_operations = 0;

    int previous_operation = -1;

    bit completion_reached = 0;

    // Transaction history

    riscv_random_power_op_e operation_history[$];

    int unsigned requested_history[$];

    int unsigned executed_history[$];

    // Constructor

    function new(
        string name = "riscv_random_power_sequence"
    );

        super.new(name);

    endfunction


    // =====================================
    // Check program completion
    // =====================================

    function bit program_completed();

        if (!stop_on_completion)
            return 0;

        if (scoreboard == null)
            return 0;

        return scoreboard.completed;

    endfunction


    // =====================================
    // Send existing driver transaction
    // =====================================

    task automatic send_control(
        riscv_random_power_item source,
        int unsigned cycles
    );

        riscv_control_item control;

        control = source.to_control_item();

        control.duration_cycles = cycles;

        start_item(control);

        finish_item(control);

        // Allow monitor and scoreboard updates.

        #1ps;

        driver_transactions++;

        executed_cycles += cycles;

    endtask


    // =====================================
    // Execute one randomized operation
    // =====================================

    task automatic execute_operation(
        riscv_random_power_item source
    );

        int unsigned actual_cycles;

        int op;

        actual_cycles = 0;

        op = int'(source.operation);

        if (!source.is_valid())

            `uvm_fatal(
                "RAND_POWER_SEQ",
                "Invalid randomized operation"
            )

        if (program_completed())
            return;


        // RUN is split into one-cycle requests.

        if (source.operation == PWR_RUN) begin

            for (int c = 0;
                 c < source.duration_cycles;
                 c++) begin

                if (program_completed())
                    break;

                send_control(source, 1);

                actual_cycles++;

                if (program_completed())
                    break;

            end

        end

        else begin

            // HALT and BYPASS use full duration.

            send_control(
                source,
                source.duration_cycles
            );

            actual_cycles =
                source.duration_cycles;

        end


        if (actual_cycles == 0)
            return;


        executed_operations++;

        operation_hits[op]++;

        operation_cycles[op] += actual_cycles;

        operation_history.push_back(
            source.operation
        );

        requested_history.push_back(
            source.duration_cycles
        );

        executed_history.push_back(
            actual_cycles
        );


        if (previous_operation >= 0)

            transition_hits[previous_operation]
                           [op]++;

        previous_operation = op;


        if (actual_cycles <
            source.duration_cycles)

            truncated_operations++;


        `uvm_info(
            "RAND_POWER_OP",
            $sformatf(
                "Index=%0d Operation=%s Requested=%0d Executed=%0d",
                executed_operations,
                source.operation.name(),
                source.duration_cycles,
                actual_cycles
            ),
            UVM_MEDIUM
        )

    endtask


    // =====================================
    // Main randomized sequence
    // =====================================

    virtual task body();

        if (num_operations == 0)

            `uvm_fatal(
                "RAND_POWER_SEQ",
                "Number of operations must be positive"
            )


        if (stop_on_completion &&
            scoreboard == null)

            `uvm_fatal(
                "RAND_POWER_SEQ",
                "Completion protection requires scoreboard"
            )


        random_item =
            riscv_random_power_item::
            type_id::create("random_item");


        random_item.srandom(seed);


        for (int i = 0;
             i < num_operations;
             i++) begin

            if (program_completed())
                break;


            if (!random_item.randomize())

                `uvm_fatal(
                    "RAND_POWER_SEQ",
                    "Randomization failed"
                )


            generated_operations++;

            requested_cycles +=
                random_item.duration_cycles;


            execute_operation(random_item);


            if (program_completed())
                break;

        end


        completion_reached =
            program_completed();


        `uvm_info(
            "RAND_POWER_SUMMARY",
            $sformatf(
                "Seed=%0d Generated=%0d Executed=%0d Driver_Transactions=%0d Requested_Cycles=%0d Executed_Cycles=%0d Truncated=%0d Completed=%0b",
                seed,
                generated_operations,
                executed_operations,
                driver_transactions,
                requested_cycles,
                executed_cycles,
                truncated_operations,
                completion_reached
            ),
            UVM_LOW
        )

    endtask


    // =====================================
    // Operation coverage
    // =====================================

    function int unsigned get_operation_bins();

        int unsigned count = 0;

        for (int i = 0; i < 3; i++)

            if (operation_hits[i] > 0)
                count++;

        return count;

    endfunction


    // =====================================
    // Transition coverage
    // =====================================

    function int unsigned get_transition_bins();

        int unsigned count = 0;

        for (int i = 0; i < 3; i++)

            for (int j = 0; j < 3; j++)

                if (transition_hits[i][j] > 0)
                    count++;

        return count;

    endfunction


    // =====================================
    // Internal accounting validation
    // =====================================

    function bit accounting_valid();

        int unsigned op_sum;

        int unsigned cycle_sum;

        int unsigned transition_sum;

        int unsigned history_requested;

        int unsigned history_executed;

        op_sum = 0;

        cycle_sum = 0;

        transition_sum = 0;

        history_requested = 0;

        history_executed = 0;


        for (int i = 0; i < 3; i++) begin

            op_sum += operation_hits[i];

            cycle_sum += operation_cycles[i];

            for (int j = 0; j < 3; j++)

                transition_sum +=
                    transition_hits[i][j];

        end


        if (generated_operations !=
            executed_operations)

            return 0;


        if (op_sum != executed_operations)
            return 0;


        if (cycle_sum != executed_cycles)
            return 0;


        if (executed_cycles > requested_cycles)
            return 0;


        if (operation_history.size() !=
            executed_operations)

            return 0;


        if (requested_history.size() !=
            executed_operations)

            return 0;


        if (executed_history.size() !=
            executed_operations)

            return 0;


        if (executed_operations > 0) begin

            if (transition_sum !=
                executed_operations-1)

                return 0;

        end

        else if (transition_sum != 0)

            return 0;


        for (int i = 0;
             i < executed_operations;
             i++) begin

            if (executed_history[i] == 0)

                return 0;


            if (executed_history[i] >
                requested_history[i])

                return 0;


            history_requested +=
                requested_history[i];

            history_executed +=
                executed_history[i];

        end


        if (history_requested != requested_cycles)
            return 0;

        if (history_executed != executed_cycles)
            return 0;

        return 1;

    endfunction


    // =====================================
    // Save transaction history
    // =====================================

    function void save_history(string filename);

        int fd;

        riscv_random_power_op_e op;

        fd = $fopen(filename, "w");

        if (fd == 0)

            `uvm_fatal(
                "RAND_POWER_SEQ",
                "Cannot create history CSV"
            )


        $fdisplay(
            fd,
            "Index,Operation,Requested_Cycles,Executed_Cycles"
        );


        for (int i = 0;
             i < operation_history.size();
             i++) begin

            op = operation_history[i];

            $fdisplay(
                fd,
                "%0d,%s,%0d,%0d",
                i+1,
                op.name(),
                requested_history[i],
                executed_history[i]
            );

        end


        $fclose(fd);

    endfunction

endclass

`endif
