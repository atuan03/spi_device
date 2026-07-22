`timescale 1ns / 1ps
module spi_transfer_fsm (
    input  logic       sys_clk,
    input  logic       sys_rst_n,
    
    // Inputs from SPI Front-end
    input  logic       cs_sync,
    input  logic       byte_done,
    input  logic [7:0] mosi_shift_reg,
    
    // Outputs to System/FIFOs
    output logic       is_write_cmd,
    output logic       cs_rise_intr,
    output logic [1:0] current_state // Optional: Exposed for debug/waveform
);

    //------------------------------------------------------------
    // State Definitions & Parameters
    //------------------------------------------------------------
    typedef enum logic [1:0] {
        ST_IDLE     = 2'b00, 
        ST_HEADER   = 2'b01, 
        ST_PAYLOAD  = 2'b10, 
        ST_DESELECT = 2'b11
    } spi_state_e;

    localparam int HEADER_BYTES = 1;

    spi_state_e state, state_n;
    logic [7:0] header_reg;
    logic [3:0] header_byte_cnt;

    // Output assignment
    assign current_state = state;
    assign cs_rise_intr  = (state == ST_DESELECT);

    //------------------------------------------------------------
    // Block 1: State Register (Sequential)
    //------------------------------------------------------------
    always_ff @(posedge sys_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) 
            state <= ST_IDLE;
        else 
            state <= state_n;
    end

    //------------------------------------------------------------
    // Block 2: Next-State Logic (Combinational)
    //------------------------------------------------------------
    always_comb begin
        state_n = state; // Default assignment to prevent latches

        unique case (state)
            ST_IDLE: begin
                if (cs_sync) 
                    state_n = ST_HEADER;
            end

            ST_HEADER: begin
                if (!cs_sync) 
                    state_n = ST_DESELECT; // Mid-transfer abort
                else if (byte_done && (header_byte_cnt == 4'(HEADER_BYTES-1))) 
                    state_n = ST_PAYLOAD;
            end

            ST_PAYLOAD: begin
                if (!cs_sync) 
                    state_n = ST_DESELECT;
            end

            ST_DESELECT: begin
                state_n = ST_IDLE;
            end
            
            default: state_n = ST_IDLE;
        endcase
    end

    //------------------------------------------------------------
    // Block 3: Datapath & Output Logic (Sequential)
    //------------------------------------------------------------
    always_ff @(posedge sys_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            header_reg      <= '0; 
            header_byte_cnt <= '0; 
            is_write_cmd    <= 1'b0;
        end else if (state == ST_IDLE) begin
            header_byte_cnt <= '0;
        end else if (state == ST_HEADER && byte_done) begin
            header_reg      <= mosi_shift_reg;
            header_byte_cnt <= header_byte_cnt + 1'b1;
            is_write_cmd    <= mosi_shift_reg[7]; // Assuming bit 7 is R/W
        end
    end
//------------------------------------------------------------
    // Formal Property Verification (FPV) Assertions - C10
    //------------------------------------------------------------
    `ifdef FORMAL

    // Default clocking definition for assertions
    default clocking cb_fsm @(posedge sys_clk);
    endclocking

    // 1. FSM State Encoding Safety: State must always be one of the defined valid states.
    assert_valid_state: assert property (
        disable iff (!sys_rst_n)
        (state inside {ST_IDLE, ST_HEADER, ST_PAYLOAD, ST_DESELECT})
    ) else $error("FPV [1]: FSM entered an undefined state!");

    // 2. Abort during HEADER: If CS drops in HEADER, must go to DESELECT next cycle.
    assert_abort_header: assert property (
        disable iff (!sys_rst_n)
        (state == ST_HEADER && !cs_sync) |=> (state == ST_DESELECT)
    ) else $error("FPV [2]: Failed to abort from HEADER to DESELECT!");

    // 3. Abort during PAYLOAD: If CS drops in PAYLOAD, must go to DESELECT next cycle.
    assert_abort_payload: assert property (
        disable iff (!sys_rst_n)
        (state == ST_PAYLOAD && !cs_sync) |=> (state == ST_DESELECT)
    ) else $error("FPV [3]: Failed to abort from PAYLOAD to DESELECT!");

    // 4. DESELECT Exit: FSM must unconditionally return to IDLE after DESELECT.
    assert_deselect_to_idle: assert property (
        disable iff (!sys_rst_n)
        (state == ST_DESELECT) |=> (state == ST_IDLE)
    ) else $error("FPV [4]: FSM stuck in DESELECT or transitioned incorrectly!");

    // 5. Header Byte Counter Limit: Counter must never exceed defined HEADER_BYTES.
    assert_header_limit: assert property (
        disable iff (!sys_rst_n)
        (header_byte_cnt <= HEADER_BYTES)
    ) else $error("FPV [5]: header_byte_cnt overflowed HEADER_BYTES limit!");

    // 6. IDLE to HEADER Transition: FSM must enter HEADER when CS asserts in IDLE.
    assert_idle_to_header: assert property (
        disable iff (!sys_rst_n)
        (state == ST_IDLE && cs_sync) |=> (state == ST_HEADER)
    ) else $error("FPV [6]: FSM failed to enter HEADER upon CS assertion!");

    // 7. HEADER to PAYLOAD Transition: Must transition when header byte is fully received.
    assert_header_to_payload: assert property (
        disable iff (!sys_rst_n)
        (state == ST_HEADER && cs_sync && byte_done && (header_byte_cnt == 4'(HEADER_BYTES-1))) |=> (state == ST_PAYLOAD)
    ) else $error("FPV [7]: FSM failed to enter PAYLOAD after header completion!");

    // 8. Interrupt Generation: cs_rise_intr must strictly follow the DESELECT state.
    assert_intr_sync: assert property (
        disable iff (!sys_rst_n)
        (cs_rise_intr == (state == ST_DESELECT))
    ) else $error("FPV [8]: cs_rise_intr is asserted outside of DESELECT state!");

    `endif
endmodule
