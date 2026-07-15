`timescale 1ns/1ps

module tb_spi_backend;

    // =========================================================================
    // KHAI BÁO TÍN HIỆU
    // =========================================================================
    logic       sys_clk = 0;
    logic       sys_rst_n;

    // Giao tiếp với FSM
    logic       fsm_cs_sync;
    logic       fsm_is_write_cmd;
    logic       fsm_byte_done;
    logic [7:0] fsm_mosi_data;
    logic       fsm_tx_rd_en;
    logic [7:0] fsm_miso_data;

    // Giao tiếp với CSR (Thanh ghi)
    logic       csr_fifo_mode;
    logic       csr_fifo_clr;
    logic       csr_tx_we;
    logic [7:0] csr_tx_wdata;
    logic       csr_rx_re;
    logic [7:0] csr_rx_rdata;
    logic [5:0] csr_buf_rd_idx;
    logic [7:0] csr_buf_rdata;

    // Trạng thái xuất ra
    logic       status_tx_empty;
    logic       status_tx_full;
    logic       status_rx_empty;
    logic       status_rx_full;
    logic       intr_rx_overflow;

    // =========================================================================
    // KHỞI TẠO MODULE CẦN KIỂM TRA (DUT - Design Under Test)
    // =========================================================================
    spi_backend_top dut (.*);

    // Tạo xung nhịp 100MHz
    always #5 sys_clk = ~sys_clk;

    // =========================================================================
    // KỊCH BẢN KIỂM TRA (TEST SCENARIOS)
    // =========================================================================

    initial begin
	int i,j;
	int error_count;
  	$dumpfile("spi_backend.vcd");
        $dumpvars(0, tb_spi_backend);

        // Khởi tạo trạng thái ban đầu
        sys_rst_n = 0;
        fsm_cs_sync = 0; fsm_is_write_cmd = 0; fsm_byte_done = 0; fsm_mosi_data = 0; fsm_tx_rd_en = 0;
        csr_fifo_mode = 0; csr_fifo_clr = 0; csr_tx_we = 0; csr_tx_wdata = 0; csr_rx_re = 0; csr_buf_rd_idx = 0;
        
        #20 sys_rst_n = 1;
        #10;

        $display("======================================================");
        $display(" BẮT ĐẦU CHẠY KIỂM CHỨNG (ICARUS VERILOG) ");
        $display("======================================================");

        // ---------------------------------------------------------------------
        // SCENARIO 1: KIỂM TRA TX/RX FIFO (FULL, EMPTY, LEVEL)
        // ---------------------------------------------------------------------
        $display("\n[SCENARIO 1] Kiem tra FIFO 8-deep (Mode = 1)");
        csr_fifo_mode = 1;

        // 1A. TX FIFO: CPU ghi 8 byte, kiểm tra empty/full và level
        if (status_tx_empty === 1'b1) $display("  [PASS] TX FIFO khoi tao Empty = 1");
        
        for (i=0; i<8; i++) begin
            @(posedge sys_clk);
            csr_tx_we = 1; csr_tx_wdata = 8'hA0 + i;
            @(posedge sys_clk);
            csr_tx_we = 0;
        end
        
        @(posedge sys_clk);
        if (status_tx_full === 1'b1) $display("  [PASS] TX FIFO bao Full = 1 sau 8 byte.");
        else $display("  [FAIL] TX FIFO khong bao Full.");
        
        // Truy xuất trực tiếp tín hiệu level bên trong FIFO để assert
        if (dut.u_tx_fifo.level === 4'd8) $display("  [PASS] TX FIFO Level = 8.");
        else $display("  [FAIL] TX FIFO Level sai: %d", dut.u_tx_fifo.level);

        // 1B. RX FIFO: FSM ghi 8 byte (Mô phỏng nhận từ MOSI)
        fsm_cs_sync = 1; fsm_is_write_cmd = 1;
        for (i=0; i<8; i++) begin
            @(posedge sys_clk);
            fsm_byte_done = 1; fsm_mosi_data = 8'hB0 + i;
            @(posedge sys_clk);
            fsm_byte_done = 0;
        end
        @(posedge sys_clk);
        if (status_rx_full === 1'b1) $display("  [PASS] RX FIFO bao Full = 1 sau 8 byte.");
        else $display("  [FAIL] RX FIFO khong bao Full.");
        fsm_cs_sync = 0;

        // ---------------------------------------------------------------------
        // SCENARIO 2: KIỂM TRA PAYLOAD BUFFER (GHI 64 BYTE VÀ ĐÚNG THỨ TỰ)
        // ---------------------------------------------------------------------
        $display("\n[SCENARIO 2] Kiem tra Buffer 64B TPM-Lite (Mode = 0)");
        csr_fifo_mode = 0; // Chuyển mode
        fsm_cs_sync = 1;
        fsm_is_write_cmd = 1;
        
        // FSM đẩy liên tục 64 byte (giá trị từ 0 đến 63)
        for (i=0; i<64; i++) begin
            @(posedge sys_clk);
            fsm_byte_done = 1; fsm_mosi_data = i; 
            @(posedge sys_clk);
            fsm_byte_done = 0;
        end
        @(posedge sys_clk);
        
        // CPU đọc lại để kiểm tra thứ tự
        $display("  Dang kiem tra tinh toan ven cua 64 byte...");
        for (j=0; j<64; j++) begin
            csr_buf_rd_idx = j;
            #1; // Đợi mạch tổ hợp xuất dữ liệu
            if (csr_buf_rdata !== j) error_count++;
        end
        
        if (error_count == 0) $display("  [PASS] Buffer 64B luu tru dung thu tu 100%%.");
        else $display("  [FAIL] Phat hien %d loi sai lech thu tu trong Buffer.", error_count);

        // ---------------------------------------------------------------------
        // SCENARIO 3: KIỂM TRA LỖI OVERFLOW (BYTE THỨ 65)
        // ---------------------------------------------------------------------
        $display("\n[SCENARIO 3] Kiem tra loi Overflow C6 (Byte thu 65)");
        
        // Cố tình đẩy byte thứ 65 (Giá trị 0xFF)
        @(posedge sys_clk);
        fsm_byte_done = 1; fsm_mosi_data = 8'hFF;
                
        #1; 
        // 1. Kiểm tra cờ ngắt
        if (intr_rx_overflow === 1'b1) 
            $display("  [PASS] Co rx_overflow DA BAT len 1.");
        else 
            $display("  [FAIL] Co rx_overflow KHONG bat.");
        @(posedge sys_clk);
        fsm_byte_done = 0;

        // 2. Kiểm tra tính toàn vẹn (Không được ghi đè byte đầu tiên)
        csr_buf_rd_idx = 0;
        #1;
        if (csr_buf_rdata === 8'h00) 
            $display("  [PASS] Du lieu byte 0 (0x00) an toan, KHONG bi ghi de.");
        else 
            $display("  [FAIL] Du lieu byte 0 bi ghi de thanh %h", csr_buf_rdata);

        // Kết thúc giao dịch
        fsm_cs_sync = 0;
        @(posedge sys_clk);
        
        $display("\n======================================================");
        $display(" KET THUC KIEM CHUNG - ALL TESTS EXECUTED");
        $display("======================================================");
        $finish;
    end

endmodule
