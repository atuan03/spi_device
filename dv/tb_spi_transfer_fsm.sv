`timescale 1ns/1ps

module tb_spi_transfer_fsm;

    //------------------------------------------------------------
    // Signals
    //------------------------------------------------------------
    logic       sys_clk;
    logic       sys_rst_n;
    
    logic       cs_sync;
    logic       byte_done;
    logic [7:0] mosi_shift_reg;
    
    logic       is_write_cmd;
    logic       cs_rise_intr;
    logic [1:0] current_state;

    // Local Enum for Testbench Checks
    typedef enum logic [1:0] {
        ST_IDLE     = 2'b00, 
        ST_HEADER   = 2'b01, 
        ST_PAYLOAD  = 2'b10, 
        ST_DESELECT = 2'b11
    } spi_state_e;

    //------------------------------------------------------------
    // DUT Instantiation
    //------------------------------------------------------------
    spi_transfer_fsm u_fsm (
        .sys_clk        (sys_clk),
        .sys_rst_n      (sys_rst_n),
        .cs_sync        (cs_sync),
        .byte_done      (byte_done),
        .mosi_shift_reg (mosi_shift_reg),
        .is_write_cmd   (is_write_cmd),
        .cs_rise_intr   (cs_rise_intr),
        .current_state  (current_state)
    );

    //------------------------------------------------------------
    // Clock Generation (100MHz)
    //------------------------------------------------------------
    initial sys_clk = 0;
    always #5 sys_clk = ~sys_clk;

    //------------------------------------------------------------
    // Helper Tasks
    //------------------------------------------------------------
    task automatic trigger_byte_done(input logic [7:0] data);
        begin
            mosi_shift_reg <= data;
            byte_done      <= 1'b1;
            @(posedge sys_clk);
            byte_done      <= 1'b0;
            mosi_shift_reg <= 8'h00;
        end
    endtask

    task automatic check_state(input spi_state_e expected_state, input string msg);
        begin
	    #1;
            if (current_state === expected_state)
                $display("[PASS] %s -> State is %s", msg, expected_state.name());
            else
                $display("[FAIL] %s -> Expected %s, Got %0d", msg, expected_state.name(), current_state);
        end
    endtask

    //------------------------------------------------------------
    // Main Test Sequence
    //------------------------------------------------------------
    initial begin
        $dumpfile("sim_fsm.vcd");
        $dumpvars(0, tb_spi_transfer_fsm);

        // System Reset
        sys_rst_n      <= 0;
        cs_sync        <= 0;
        byte_done      <= 0;
        mosi_shift_reg <= 0;

        repeat(5) @(posedge sys_clk);
        sys_rst_n <= 1;
        repeat(2) @(posedge sys_clk);

        //==================================================
        // TEST CASE 1: FULL TRANSFER
        //==================================================
        $display("\n==================================================");
        $display("TC1: FULL TRANSFER (IDLE -> HEADER -> PAYLOAD -> DESELECT -> IDLE)");
        $display("==================================================");
        
        check_state(ST_IDLE, "Initial reset state");
        
        cs_sync <= 1'b1;
        @(posedge sys_clk);
        check_state(ST_HEADER, "CS asserted");

        repeat(2) @(posedge sys_clk);
        trigger_byte_done(8'h80);
        check_state(ST_PAYLOAD, "Header byte completed");

        repeat(3) @(posedge sys_clk);
        trigger_byte_done(8'hAA);
        repeat(2) @(posedge sys_clk);
        trigger_byte_done(8'hBB);
        
        cs_sync <= 1'b0;
        @(posedge sys_clk);
        check_state(ST_DESELECT, "CS de-asserted (End of Transfer)");
        
        @(posedge sys_clk);
        check_state(ST_IDLE, "Auto-return to IDLE");

        //==================================================
        // TEST CASE 2: MID-TRANSFER ABORT (C7)
        //==================================================
        $display("\n==================================================");
        $display("TC2: MID-TRANSFER ABORT IN HEADER (C7 Compliance)");
        $display("==================================================");
        
        cs_sync <= 1'b1;
        @(posedge sys_clk);
        check_state(ST_HEADER, "CS asserted for new transfer");

        repeat(3) @(posedge sys_clk);
        $display("-> Injecting unexpected CS drop during HEADER...");
        cs_sync <= 1'b0; 
        
        @(posedge sys_clk);
        check_state(ST_DESELECT, "FSM successfully aborted to DESELECT");
        
        @(posedge sys_clk);
        check_state(ST_IDLE, "FSM safely returned to IDLE");

        //==================================================
        // TEST CASE 3: BACK-TO-BACK TRANSFERS
        //==================================================
        $display("\n==================================================");
        $display("TC3: BACK-TO-BACK TRANSFERS (Deselect/Idle Timing)");
        $display("==================================================");
        
        // Start Transfer A
        cs_sync <= 1'b1; 
        @(posedge sys_clk);
        trigger_byte_done(8'h00);
        
        repeat(2) @(posedge sys_clk);
        cs_sync <= 1'b0; 
        
        @(posedge sys_clk);
        check_state(ST_DESELECT, "Transfer A ended, currently in DESELECT");
        
        $display("-> Asserting CS immediately for Transfer B...");
        cs_sync <= 1'b1; 
        
        @(posedge sys_clk);
        check_state(ST_IDLE, "Must pass through IDLE first (1-cycle buffer)");
        
        @(posedge sys_clk);
        check_state(ST_HEADER, "Successfully started Transfer B");

        trigger_byte_done(8'h01);
        cs_sync <= 1'b0;
        @(posedge sys_clk);
        @(posedge sys_clk);

        $display("\n==================================================");
        $display("All FSM Test Cases Completed.");
        $display("==================================================");
        $finish;
    end

endmodule
