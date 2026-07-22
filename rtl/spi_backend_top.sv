`timescale 1ns / 1ps
module spi_backend_top (
    input  logic       sys_clk,
    input  logic       sys_rst_n,

    // --------------------------------------------------------
    // Giao tiếp với FSM (SPI Tốc độ cao)
    // --------------------------------------------------------
    input  logic       fsm_cs_sync,       // Cờ Chip Select
    input  logic       fsm_is_write_cmd,  // Decode từ Header
    input  logic       fsm_byte_done,     // Xung khi nhận xong 1 byte
    input  logic [7:0] fsm_mosi_data,     // Dữ liệu FSM ném vào
    input  logic       fsm_tx_rd_en,      // FSM đòi byte tiếp theo để xuất MISO
    output logic [7:0] fsm_miso_data,     // Dữ liệu đẩy ra MISO

    // --------------------------------------------------------
    // Giao tiếp với Register File (Các struct reg2hw/hw2reg)
    // --------------------------------------------------------
    input  logic       csr_fifo_mode,     // 1: FIFO Mode, 0: TPM-Lite Buffer
    input  logic       csr_fifo_clr,      // Từ FIFO_CTRL
    
    input  logic       csr_tx_we,         // Xung từ TX_DATA.qe
    input  logic [7:0] csr_tx_wdata,
    input  logic       csr_rx_re,         // Xung từ RX_DATA.re
    output logic [7:0] csr_rx_rdata,
    
    input  logic [5:0] csr_buf_rd_idx,
    output logic [7:0] csr_buf_rdata,

    output logic       status_tx_empty,
    output logic       status_tx_full,
    output logic       status_rx_empty,
    output logic       status_rx_full,
    output logic       intr_rx_overflow   // Nối vào INTR_STATE
);

    //============================================================
    // 1. TX FIFO (Luồng từ CPU xuống SPI MISO)
    //============================================================
    logic [7:0] tx_fifo_dout;
    
    spi_byte_fifo #(.DEPTH(8), .AW(3)) u_tx_fifo (
        .sys_clk(sys_clk), .sys_rst_n(sys_rst_n),
        .clear(csr_fifo_clr),
        .we(csr_tx_we), .din(csr_tx_wdata), .full(status_tx_full),
        .re(fsm_tx_rd_en && csr_fifo_mode), // FSM chỉ rút data nếu mode=1
        .dout(tx_fifo_dout), .empty(status_tx_empty), .level()
    );

    // BẢO VỆ UNDERFLOW (ĐỀ BÀI: Định nghĩa rõ hành vi phát 0x00)
    logic [7:0] safe_tx_data;
    assign safe_tx_data = status_tx_empty ? 8'h00 : tx_fifo_dout;

    //============================================================
    // 2. RX FIFO (Luồng từ SPI MOSI lên CPU)
    //============================================================
    logic fsm_we_fifo;
    assign fsm_we_fifo = fsm_byte_done && fsm_is_write_cmd && csr_fifo_mode;
    
    spi_byte_fifo #(.DEPTH(8), .AW(3)) u_rx_fifo (
        .sys_clk(sys_clk), .sys_rst_n(sys_rst_n),
        .clear(csr_fifo_clr),
        .we(fsm_we_fifo), .din(fsm_mosi_data), .full(status_rx_full),
        .re(csr_rx_re), .dout(csr_rx_rdata), .empty(status_rx_empty), .level()
    );

    //============================================================
    // 3. PAYLOAD BUFFER 64B (Chế độ TPM-Lite)
    //============================================================
    logic fsm_we_buf;
    assign fsm_we_buf = fsm_byte_done && fsm_is_write_cmd && !csr_fifo_mode;
    logic [6:0] payload_wr_idx;
    logic       buf_overflow;

    // FSM tự động quản lý con trỏ ghi cho Buffer
    always_ff @(posedge sys_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            payload_wr_idx <= '0;
        end else begin
            if (!fsm_cs_sync) begin
                payload_wr_idx <= '0; // Về IDLE đúng sau DESELECT (Reset trỏ)
            end else if (fsm_we_buf && !buf_overflow) begin
                payload_wr_idx <= payload_wr_idx + 1'b1; // Tăng dần 0..63
            end
        end
    end

    spi_payload_buffer u_payload_buffer (
        .sys_clk(sys_clk), .sys_rst_n(sys_rst_n),
        .wr_en(fsm_we_buf), .wr_idx(payload_wr_idx), .wr_data(fsm_mosi_data),
        .overflow(buf_overflow),
        .rd_idx(csr_buf_rd_idx), .rd_data(csr_buf_rdata)
    );

    //============================================================
    // 4. MUX NGÕ RA (MISO) & LỌC NGẮT
    //============================================================
    // Quyết định dữ liệu MISO lấy từ đâu
    always_comb begin
        if (csr_fifo_mode) fsm_miso_data = safe_tx_data;
        else               fsm_miso_data = csr_buf_rdata;
    end

    // Gộp cờ tràn (FIFO RX đầy mà vẫn nhồi HOẶC Buffer vượt quá 64)
    logic rx_fifo_overflow;
    always_ff @(posedge sys_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) rx_fifo_overflow <= 1'b0;
        else if (fsm_we_fifo && status_rx_full) rx_fifo_overflow <= 1'b1; 
    end

    // Đẩy tín hiệu tràn ra INTR_STATE[2]
    assign intr_rx_overflow = buf_overflow | rx_fifo_overflow;

endmodule
