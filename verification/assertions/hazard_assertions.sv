
module hazard_assertions (

    input logic clk,
    input logic rst_n,

    input logic id_valid,
    input logic ex_valid,
    input logic ex_ready,

    input logic dependency_stall,
    input logic ex_redirect_valid,
    input logic ex_fault,

    input logic fetch_ready,
    input logic halt_req,

    input logic pc_stall,

    input logic if_id_stall,
    input logic if_id_flush,

    input logic id_ex_stall,
    input logic id_ex_flush,

    input logic redirect_accept,
    input logic ex_commit,

    input logic id_advance,
    input logic fetch_accept,

    input logic fault_accept,
    input logic pipeline_stall

);

    // 1. IF/ID cannot stall and flush
    // simultaneously.
    a_if_id_exclusive:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            !(if_id_stall && if_id_flush)
        )
        else $error("SVA: IF/ID control conflict");

    // 2. ID/EX cannot stall and flush
    // simultaneously.
    a_id_ex_exclusive:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            !(id_ex_stall && id_ex_flush)
        )
        else $error("SVA: ID/EX control conflict");

    // 3. Execution waiting must preserve
    // the pending instruction.
    a_ex_backpressure:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            (!halt_req && ex_valid &&
             !ex_ready && !ex_fault)

            |-> (
                pc_stall &&
                if_id_stall &&
                id_ex_stall &&
                !id_ex_flush &&
                !ex_commit
            )
        )
        else $error("SVA: EX hold failed");

    // 4. Only a ready, valid, fault-free
    // instruction may commit.
    a_commit_valid:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            ex_commit |-> (
                ex_valid &&
                ex_ready &&
                !ex_fault &&
                !halt_req
            )
        )
        else $error("SVA: Invalid commit");

    // 5. Accepted redirects must flush
    // both younger pipeline slots.
    a_redirect_flush:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            redirect_accept |-> (
                ex_valid &&
                ex_ready &&
                ex_redirect_valid &&
                !ex_fault &&
                !halt_req &&
                ex_commit &&
                if_id_flush &&
                id_ex_flush &&
                !id_advance &&
                !fetch_accept &&
                !pc_stall
            )
        )
        else $error("SVA: Redirect flush failed");

    // 6. Faulting instruction cannot commit.
    a_fault_no_commit:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            (ex_valid && ex_fault)

            |-> !ex_commit
        )
        else $error("SVA: Faulting instruction committed");

    // 7. Fault acceptance.
    a_fault_accept:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            (!halt_req && ex_valid && ex_fault)

            |-> (
                fault_accept &&
                pc_stall &&
                if_id_flush &&
                id_ex_flush &&
                !redirect_accept &&
                !ex_commit
            )
        )
        else $error("SVA: Fault handling failed");

    // 8. Halt must preserve pipeline state.
    a_halt_hold:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            halt_req |-> (
                pc_stall &&
                if_id_stall &&
                id_ex_stall &&
                !if_id_flush &&
                !id_ex_flush &&
                !ex_commit &&
                !id_advance &&
                !fetch_accept &&
                !redirect_accept
            )
        )
        else $error("SVA: Halt control failed");

    // 9. Unresolved dependencies cannot
    // enter the execution stage.
    a_raw_no_advance:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            (id_valid && dependency_stall)

            |-> !id_advance
        )
        else $error("SVA: Unresolved RAW advanced");

    // 10. Decode advancement safety.
    a_id_advance:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            id_advance |-> (
                id_valid &&
                !dependency_stall &&
                !id_ex_stall &&
                !id_ex_flush &&
                !halt_req
            )
        )
        else $error("SVA: Unsafe ID advance");

    // 11. Fetch acceptance safety.
    a_fetch_accept:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            fetch_accept |-> (
                fetch_ready &&
                !pc_stall &&
                !if_id_stall &&
                !if_id_flush &&
                !halt_req
            )
        )
        else $error("SVA: Unsafe fetch acceptance");

    // 12. Fetch backpressure cannot
    // accept a new fetch.
    a_fetch_wait:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            !fetch_ready |-> !fetch_accept
        )
        else $error("SVA: Invalid fetch accepted");

    // 13. Stall indication consistency.
    a_stall_status:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            pipeline_stall == pc_stall
        )
        else $error("SVA: Stall status mismatch");

    // Protocol coverage

    c_normal:
        cover property (
            @(posedge clk)
            disable iff (!rst_n)
            ex_commit && id_advance && fetch_accept
        );

    c_ex_wait:
        cover property (
            @(posedge clk)
            disable iff (!rst_n)
            ex_valid && !ex_ready && id_ex_stall
        );

    c_raw_bubble:
        cover property (
            @(posedge clk)
            disable iff (!rst_n)
            dependency_stall &&
            if_id_stall &&
            id_ex_flush
        );

    c_redirect:
        cover property (
            @(posedge clk)
            disable iff (!rst_n)
            redirect_accept
        );

    c_fault:
        cover property (
            @(posedge clk)
            disable iff (!rst_n)
            fault_accept
        );

    c_halt:
        cover property (
            @(posedge clk)
            disable iff (!rst_n)
            halt_req && pipeline_stall
        );

    c_fetch_wait:
        cover property (
            @(posedge clk)
            disable iff (!rst_n)
            !fetch_ready && id_advance
        );

    c_ex_recovery:
        cover property (
            @(posedge clk)
            disable iff (!rst_n)
            (ex_valid && !ex_ready && id_ex_stall)
            ##1 ex_commit
        );

endmodule

