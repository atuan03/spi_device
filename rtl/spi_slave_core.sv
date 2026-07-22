`timescale 1ns / 1ps

module spi_slave_core (
    // --------------------------------------------------------
    // Cổng Giao tiếp Xung nhịp & Reset
    // --------------------------------------------------------
    input  logic       sys_clk,
    input  logic       sys_rst_n,

    // --------------------------------------------------------
    // Cổng Giao tiếp SPI Ngoại vi (Giao tiếp vật lý)
    // --------------------------------------------------------
    input  logic       sclk_i,
    input  logic       cs_n_i,
    input  logic       mosi_i,
    output logic       miso_o,

    // --------------------------------------------------------
    // Cổng Giao tiếp Thanh ghi (CSR Interface - kết nối lên SoC)
    // --------------------------------------------------------
    input  logic       csr_fifo_mode,
    
    // Giao diện TX FIFO (CPU ghi xuống)
    input  logic       csr_tx_we,
    input  logic [7:0] csr_tx_wdata,
    
    // Giao diện RX FIFO (CPU đọc lên)
    input  logic       csr_rx_re,
    output logic [7:0] csr_rx_rdata,
    
    // Giao diện Payload Buffer 64B (CPU đọc ngẫu nhiên)
    input  logic [5:0] csr_buf_rd_idx,
    output logic [7:0] csr_buf_rdata,

    // Các cờ trạng thái và Ngắt (Status & Interrupts)
    output logic       status_tx_empty,
    output logic       status_tx_full,
    output logic       status_rx_empty,
    output logic       status_rx_full,
    output logic       intr_rx_overflow,
    output logic       intr_cs_rise
);

    // =========================================================================
    // KHAI BÁO DÂY DẪN NỘI BỘ (INTERNAL WIRES)
    // =========================================================================
    // Từ CDC
    logic       sclk_sync, cs_sync, mosi_sync;
    // Từ Edge Detect
    logic       sclk_rise, sclk_fall;
    // Từ Shift Register
    logic [7:0] mosi_shift_reg;
    logic       byte_done;
    // Từ FSM
    logic       is_write_cmd;
    // Từ Backend
    logic [7:0] fsm_miso_data;

    // Logic điều khiển nạp dữ liệu cho Shift Register và rút dữ liệu từ TX FIFO
    logic       load_miso;
    logic       fsm_tx_rd_en;

    // Tự động nạp byte mới vào MISO và rút từ TX FIFO ngay khi nhận xong 1 byte lệnh Đọc
    assign load_miso    = byte_done & ~is_write_cmd;
    assign fsm_tx_rd_en = load_miso;

    // =========================================================================
    // INSTANTIATION: CÁC MODULE FRONT-END
    // =========================================================================
    
    // 1. Đồng bộ hóa 2-FF (CDC)
    spi_sync_2ff u_sync (
        .sys_clk   (sys_clk),
        .sys_rst_n (sys_rst_n),
        .sclk_i    (sclk_i),
        .cs_n_i    (cs_n_i),
        .mosi_i    (mosi_i),
        .sclk_sync (sclk_sync),
        .cs_sync   (cs_sync),   // Đã tự động đảo chiều (Active-high)
        .mosi_sync (mosi_sync)
    );

    // 2. Mạch dò sườn xung nhịp
    spi_edge_detect u_edge (
        .sys_clk   (sys_clk),
        .sys_rst_n (sys_rst_n),
        .sclk_sync (sclk_sync),
        .sclk_rise (sclk_rise),
        .sclk_fall (sclk_fall)
    );

    // 3. Thanh ghi dịch (Đọc sườn lên, Xuất sườn xuống)
    spi_shift_reg #(
        .WIDTH(8)
    ) u_shift_reg (
        .sys_clk        (sys_clk),
        .sys_rst_n      (sys_rst_n),
        .cs_sync        (cs_sync),
        .sclk_rise      (sclk_rise),
        .sclk_fall      (sclk_fall),
        .mosi_sync      (mosi_sync),
        .load           (load_miso),
        .miso_load_data (fsm_miso_data),
        .miso_o         (miso_o),
        .mosi_shift_reg (mosi_shift_reg),
        .byte_done      (byte_done)
    );

    // =========================================================================
    // INSTANTIATION: MÁY TRẠNG THÁI (FSM)
    // =========================================================================
    spi_transfer_fsm u_fsm (
        .sys_clk        (sys_clk),
        .sys_rst_n      (sys_rst_n),
        .cs_sync        (cs_sync),
        .byte_done      (byte_done),
        .mosi_shift_reg (mosi_shift_reg),
        .is_write_cmd   (is_write_cmd),
        .cs_rise_intr   (intr_cs_rise),
        .current_state  () // Không kết nối chân debug để tránh Verilator cảnh báo
    );

    // =========================================================================
    // INSTANTIATION: HỆ THỐNG BACKEND ROUTER & MEMORY
    // =========================================================================
    spi_backend_top u_backend (
        .sys_clk          (sys_clk),
        .sys_rst_n        (sys_rst_n),
        
        // Giao tiếp với FSM (Ngoại vi)
        .fsm_cs_sync      (cs_sync),
        .fsm_is_write_cmd (is_write_cmd),
        .fsm_byte_done    (byte_done),
        .fsm_mosi_data    (mosi_shift_reg),
        .fsm_tx_rd_en     (fsm_tx_rd_en),
        .fsm_miso_data    (fsm_miso_data),
        
        // Giao tiếp với Register File (Phần mềm)
        .csr_fifo_mode    (csr_fifo_mode),
        .csr_fifo_clr     (1'b0), // Tạm thời nối cứng, có thể nối vào thanh ghi CTRL sau
        
        .csr_tx_we        (csr_tx_we),
        .csr_tx_wdata     (csr_tx_wdata),
        .status_tx_empty  (status_tx_empty),
        .status_tx_full   (status_tx_full),
        
        .csr_rx_re        (csr_rx_re),
        .csr_rx_rdata     (csr_rx_rdata),
        .status_rx_empty  (status_rx_empty),
        .status_rx_full   (status_rx_full),
        
        .csr_buf_rd_idx   (csr_buf_rd_idx),
        .csr_buf_rdata    (csr_buf_rdata),
        .intr_rx_overflow (intr_rx_overflow)
    );

endmodule
