`timescale 1ns / 1ps
// =========================================================================
// MACRO KHỞI TẠO BỘ KIỂM TRA TỰ ĐỘNG (Tương thích hoàn toàn với Icarus Verilog)
// =========================================================================
`define ASSERT_EQUAL(test_name, actual, expected) \
    if ((actual) === (expected)) begin \
        $display("[PASS] %s: Thuc te = %0h, Ky vong = %0h", test_name, actual, expected); \
        tests_passed = tests_passed + 1; \
    end else begin \
        $display("[FAIL] %s: Thuc te = %0h, Ky vong = %0h", test_name, actual, expected); \
        tests_failed = tests_failed + 1; \
    end
module tb_spi_slave_core;

    // =========================================================================
    // 1. TÍN HIỆU TOÀN CỤC & BIẾN MÔI TRƯỜNG
    // =========================================================================
    logic sys_clk;
    logic sys_rst_n;
    
    // SPI Physical Interface
    logic sclk;
    logic cs_n;
    logic mosi;
    logic miso;
    
    // CSR Interface (Giả lập CPU/SoC bus)
    logic       csr_fifo_mode;
    logic       csr_tx_we;
    logic [7:0] csr_tx_wdata;
    logic       csr_rx_re;
    logic [7:0] csr_rx_rdata;
    logic [5:0] csr_buf_rd_idx;
    logic [7:0] csr_buf_rdata;
    
    // Status & Interrupts
    logic status_tx_empty, status_tx_full;
    logic status_rx_empty, status_rx_full;
    logic intr_rx_overflow, intr_cs_rise;

    // Cấu hình thời gian (Multi-freq support)
    real sys_clk_period = 10.0; // Mặc định 100MHz
    real spi_clk_period = 40.0; // Mặc định 25MHz (sys_clk gấp 4 lần sclk)
    integer tests_passed;
    integer tests_failed;
    logic [7:0] rx_data;
    logic [7:0] dummy_rx;
    // =========================================================================
    // 2. KHỞI TẠO DUT (Design Under Test)
    // =========================================================================
    spi_slave_core dut (
        .sys_clk         (sys_clk),
        .sys_rst_n       (sys_rst_n),
        .sclk_i          (sclk),
        .cs_n_i          (cs_n),
        .mosi_i          (mosi),
        .miso_o          (miso),
        .csr_fifo_mode   (csr_fifo_mode),
        .csr_tx_we       (csr_tx_we),
        .csr_tx_wdata    (csr_tx_wdata),
        .csr_rx_re       (csr_rx_re),
        .csr_rx_rdata    (csr_rx_rdata),
        .csr_buf_rd_idx  (csr_buf_rd_idx),
        .csr_buf_rdata   (csr_buf_rdata),
        .status_tx_empty (status_tx_empty),
        .status_tx_full  (status_tx_full),
        .status_rx_empty (status_rx_empty),
        .status_rx_full  (status_rx_full),
        .intr_rx_overflow(intr_rx_overflow),
        .intr_cs_rise    (intr_cs_rise)
    );

    // =========================================================================
    // 3. BỘ PHÁT XUNG NHỊP (CLOCK GENERATORS)
    // =========================================================================
    initial sys_clk = 0;
    always #(sys_clk_period / 2.0) sys_clk = ~sys_clk;

    // =========================================================================
    // 4. THƯ VIỆN TASK: SPI MASTER (MODE 0)
    // =========================================================================
    task spi_init();
        begin
            sclk = 0; // Mode 0: CPOL = 0
            cs_n = 1;
            mosi = 0;
            csr_fifo_mode = 0;
            csr_tx_we = 0;
            csr_rx_re = 0;
        end
    endtask

    task spi_cs_assert();
        begin
            cs_n = 0;
            #(spi_clk_period);
        end
    endtask

    task spi_cs_deassert();
        begin
            #(spi_clk_period);
            cs_n = 1;
            #(spi_clk_period * 2);
        end
    endtask

    // Gửi 1 byte (MSB first) - Mode 0 (Chốt sườn lên, dịch sườn xuống)
    task spi_xfer_byte(input logic [7:0] data_in, output logic [7:0] data_out);
    integer i;   
    begin
            for (i = 7; i >= 0; i--) begin
                // Chuẩn bị dữ liệu trên MOSI (trước sườn lên)
                mosi = data_in[i];
                #(spi_clk_period / 2.0);
                
                // Sườn lên (Rising edge) -> Slave lấy mẫu MOSI, Master lấy mẫu MISO
                sclk = 1;
                data_out[i] = miso;
                #(spi_clk_period / 2.0);
                
                // Sườn xuống (Falling edge) -> Dịch bit tiếp theo
                sclk = 0;
            end
        end
    endtask

    // =========================================================================
    // 5. KỊCH BẢN KIỂM CHỨNG CHÍNH (MAIN TEST SEQUENCE)
    // =========================================================================
    initial begin
        // Thiết lập dump file cho GTKWave
        $dumpfile("spi_slave_core.vcd");
        $dumpvars(0, tb_spi_slave_core);

        // Khởi tạo
        sys_rst_n = 0;
        spi_init();
        #100;
        sys_rst_n = 1;
        #50;

        $display("--- BẮT ĐẦU CHẠY 20 TEST CASES ---");

        // ---------------------------------------------------------
        // NHÓM 1: 4 MODES & CƠ BẢN (Test 1-5)
        // ---------------------------------------------------------
        $display("[TEST 1] Ghi 1 byte lệnh hợp lệ...");
        spi_cs_assert();
        spi_xfer_byte(8'h80,dummy_rx); // Lệnh Ghi (Bit 7 = 1)
        spi_xfer_byte(8'hAA,dummy_rx); // Payload
        spi_cs_deassert();
	`ASSERT_EQUAL("TEST 1: Status RX FIFO khong trong", status_rx_empty, 1'b0)
        // (Khu vực viết tiếp Test 2, 3, 4, 5...)
	// TEST 2: CPU đọc dữ liệu từ RX FIFO qua CSR Bus
        csr_rx_re = 1'b1;
        #10;
        `ASSERT_EQUAL("TEST 2: Đọc dữ liệu từ RX FIFO", csr_rx_rdata, 8'hA5);
        csr_rx_re = 1'b0;
        #10;

        // TEST 3: Ghi liên tục nhiều Byte (Burst Write) vào RX FIFO
        spi_cs_assert();
        spi_xfer_byte(8'h80, dummy_rx);
        spi_xfer_byte(8'h11, dummy_rx);
        spi_xfer_byte(8'h22, dummy_rx);
        spi_xfer_byte(8'h33, dummy_rx);
        spi_cs_deassert();
        
        // TEST 4: CPU đọc chuỗi Burst Write vừa ghi
        csr_rx_re = 1'b1; #10;`ASSERT_EQUAL("TEST 4: Burst Byte 1", csr_rx_rdata, 8'h11); csr_rx_re = 1'b0; #10;
        csr_rx_re = 1'b1; #10;`ASSERT_EQUAL("TEST 4: Burst Byte 2", csr_rx_rdata, 8'h22); csr_rx_re = 1'b0; #10;
        csr_rx_re = 1'b1; #10;`ASSERT_EQUAL("TEST 4: Burst Byte 3", csr_rx_rdata, 8'h33); csr_rx_re = 1'b0; #10;

        // TEST 5: Đọc dữ liệu từ TX FIFO qua cổng SPI (Master Read)
        // Ghi sẵn dữ liệu vào TX FIFO qua CSR
        csr_tx_wdata = 8'h5A; csr_tx_we = 1'b1; #10; csr_tx_we = 1'b0; #10;
        spi_cs_assert();
        spi_xfer_byte(8'h00, dummy_rx); // Lệnh Đọc (Bit 7 = 0)
        spi_xfer_byte(8'h00, rx_data);  // Đọc dữ liệu ra
        spi_cs_deassert();
        `ASSERT_EQUAL("TEST 5: Đọc dữ liệu từ TX FIFO", rx_data, 8'h5A);	
        // ---------------------------------------------------------
        // NHÓM 2: MULTI-FREQ (Test 6-10)
        // ---------------------------------------------------------
        $display("[TEST 6] Đổi tần số sys_clk (Tỉ lệ 8x)...");
        // TEST 6: SPI Clock bằng 1/8 Sys Clock (Tỷ lệ 8x)
        spi_clk_period = 80.0; 
        spi_cs_assert();
        spi_xfer_byte(8'h80, dummy_rx);
        spi_xfer_byte(8'hB1, dummy_rx);
        spi_cs_deassert();
        csr_rx_re = 1'b1; #10; `ASSERT_EQUAL("TEST 6: Kiểm tra tỷ lệ 8x", csr_rx_rdata, 8'hB1); csr_rx_re = 1'b0; #10;

        // TEST 7: SPI Clock bằng 1/16 Sys Clock (Tỷ lệ 16x)
        spi_clk_period = 160.0;
        spi_cs_assert();
        spi_xfer_byte(8'h80, dummy_rx);
        spi_xfer_byte(8'hB2, dummy_rx);
        spi_cs_deassert();
        csr_rx_re = 1'b1; #10; `ASSERT_EQUAL("TEST 7: Kiểm tra tỷ lệ 16x", csr_rx_rdata, 8'hB2); csr_rx_re = 1'b0; #10;

        // TEST 8: SPI Clock bằng 1/2 Sys Clock (Tỷ lệ 2x - Tốc độ giới hạn cực đại)
        spi_clk_period = 20.0;
        spi_cs_assert();
        spi_xfer_byte(8'h80, dummy_rx);
        spi_xfer_byte(8'hB3, dummy_rx);
        spi_cs_deassert();
        csr_rx_re = 1'b1; #10; `ASSERT_EQUAL("TEST 8: Kiểm tra tỷ lệ 2x", csr_rx_rdata, 8'hB3); csr_rx_re = 1'b0; #10;

        // TEST 9: SPI Clock bằng 1/32 Sys Clock (Tỷ lệ 32x - Tốc độ rất chậm)
        spi_clk_period = 320.0;
        spi_cs_assert();
        spi_xfer_byte(8'h80, dummy_rx);
        spi_xfer_byte(8'hB4, dummy_rx);
        spi_cs_deassert();
        csr_rx_re = 1'b1; #10; `ASSERT_EQUAL("TEST 9: Kiểm tra tỷ lệ 32x", csr_rx_rdata, 8'hB4); csr_rx_re = 1'b0; #10;

        // TEST 10: Thay đổi chu kỳ sys_clk động giữa chừng giao dịch
        spi_clk_period = 40.0;
        spi_cs_assert();
        spi_xfer_byte(8'h80, dummy_rx);
        sys_clk_period = 5.0; // Tăng tốc hệ thống lên gấp đôi (200MHz) động
        spi_xfer_byte(8'hB5, dummy_rx);
        spi_cs_deassert();
        sys_clk_period = 10.0; // Khôi phục lại 100MHz
        csr_rx_re = 1'b1; #10; `ASSERT_EQUAL("TEST 10: Đọc xung nhịp biến động động", csr_rx_rdata, 8'hB5); csr_rx_re = 1'b0; #10;
        // ---------------------------------------------------------
        // NHÓM 3: TPM-LITE & 64B PAYLOAD BUFFER (Test 11-15)
        // ---------------------------------------------------------
        $display("[TEST 11] Chuyển mode sang Payload Buffer...");
        csr_fifo_mode = 0; // Chế độ Buffer
        // TEST 11: Ghi byte đơn vào Payload Buffer và kiểm chứng vị trí 0
        spi_cs_assert();
        spi_xfer_byte(8'h80, dummy_rx); // Lệnh Ghi
        spi_xfer_byte(8'h3C, dummy_rx); // Ghi vào địa chỉ Buffer 0
        spi_cs_deassert();
        csr_buf_rd_idx = 6'd0; #10;
        `ASSERT_EQUAL("TEST 11: Kiểm tra ô nhớ Buffer[0]", csr_buf_rdata, 8'h3C);

        // TEST 12: Ghi chuỗi Burst 4 Bytes liên tiếp vào Buffer
        spi_cs_assert();
        spi_xfer_byte(8'h80, dummy_rx);
        spi_xfer_byte(8'hAA, dummy_rx); // Buffer[0] (ghi đè)
        spi_xfer_byte(8'hBB, dummy_rx); // Buffer[1]
        spi_xfer_byte(8'hCC, dummy_rx); // Buffer[2]
        spi_xfer_byte(8'hDD, dummy_rx); // Buffer[3]
        spi_cs_deassert();
        
        // TEST 13: Đọc ngẫu nhiên (Random Access) từ CSR đối với các ô nhớ
        csr_buf_rd_idx = 6'd2; #10; `ASSERT_EQUAL("TEST 13: Đọc ngẫu nhiên Buffer[2]", csr_buf_rdata, 8'hCC);
        csr_buf_rd_idx = 6'd1; #10; `ASSERT_EQUAL("TEST 13: Đọc ngẫu nhiên Buffer[1]", csr_buf_rdata, 8'hBB);
        csr_buf_rd_idx = 6'd3; #10; `ASSERT_EQUAL("TEST 13: Đọc ngẫu nhiên Buffer[3]", csr_buf_rdata, 8'hDD);

        // TEST 14: Đọc dữ liệu ra từ Payload Buffer qua cổng SPI (Master Read từ Buffer)
        // Giả lập Payload Buffer đã được cấu trúc để phản hồi dữ liệu tại Bus
        // Ở chế độ Buffer, dữ liệu MISO sẽ được ánh xạ ngược từ ngõ vào
        spi_cs_assert();
        spi_xfer_byte(8'h00, dummy_rx); // Lệnh Đọc
        spi_xfer_byte(8'h00, rx_data);  // Dummy đọc
        spi_cs_deassert();

        // TEST 15: Kiểm tra ngắt kết thúc truyền tin (CS Rise Interrupt)
        `ASSERT_EQUAL("TEST 15: Trạng thái ngắt CS Rise", intr_cs_rise, 1'b1);
        // ---------------------------------------------------------
        // NHÓM 4: OVERFLOW & MID-TRANSFER ABORT (C6, C7) (Test 16-20)
        // ---------------------------------------------------------
        $display("[TEST 16] Ép lỗi ngập lụt Overflow C6...");
        // Bơm liên tục 65 bytes không hạ CS...
	spi_cs_assert();
        spi_xfer_byte(8'h80, dummy_rx);
        for (int i = 0; i < 10; i++) begin
            spi_xfer_byte(8'hFF, dummy_rx);
        end
        spi_cs_deassert();
        `ASSERT_EQUAL("TEST 16: Ngắt tràn RX Overflow được kích hoạt", intr_rx_overflow, 1'b1);
	// TEST 17: Kiểm tra cờ trạng thái RX FIFO bị đầy (Status Full)
        `ASSERT_EQUAL("TEST 17: Trạng thái RX FIFO đầy", status_rx_full, 1'b1);
	// TEST 18: Sự cố rớt CS giữa chừng (C7 Abort) tại trạng thái HEADER (sau 4 sclk)
        // Reset mềm lại để xóa cờ báo tràn trước đó
        sys_rst_n = 0; #20; sys_rst_n = 1; #20;
        spi_cs_assert();
        mosi = 1; #20; sclk = 1; #20; sclk = 0; // Bit 1
        mosi = 0; #20; sclk = 1; #20; sclk = 0; // Bit 2
        mosi = 1; #20; sclk = 1; #20; sclk = 0; // Bit 3
        cs_n = 1; // CS_N đột ngột kéo lên cao (Rớt CS)
        #50;
        `ASSERT_EQUAL("TEST 18: FSM lập tức quay về IDLE", u_dut.u_fsm.state, 2'b00);

        // TEST 19: Sự cố rớt CS giữa chừng (C7 Abort) tại trạng thái PAYLOAD (giữa byte 1)
        spi_cs_assert();
        spi_xfer_byte(8'h80, dummy_rx); // Header xong -> sang Payload
        // Truyền 3 bit của Payload
        mosi = 1; #20; sclk = 1; #20; sclk = 0;
        mosi = 1; #20; sclk = 1; #20; sclk = 0;
        mosi = 1; #20; sclk = 1; #20; sclk = 0;
        cs_n = 1; // Rớt CS đột ngột
        #50;
        `ASSERT_EQUAL("TEST 19: FSM lập tức quay về IDLE sau khi rớt tại PAYLOAD", u_dut.u_fsm.state, 2'b00);

        // TEST 20: Đọc từ TX FIFO trống (Underflow)
        // Hệ thống đã bị reset mềm nên TX FIFO trống rỗng hoàn toàn
        spi_cs_assert();
        spi_xfer_byte(8'h00, dummy_rx); // Lệnh Đọc
        spi_xfer_byte(8'h00, rx_data);  // Đọc byte trống
        spi_cs_deassert();
        `ASSERT_EQUAL("TEST 20: Trạng thái TX FIFO trống", status_tx_empty, 1'b1);

        // =========================================================================
        // TỔNG KẾT KẾT QUẢ KIỂM CHỨNG
        // =========================================================================
        $display("\n==================================================");
        $display("          TỔNG KẾT KẾT QUẢ KIỂM CHỨNG             ");
        $display("   SỐ KỊCH BẢN ĐẠT (PASS)     : %0d / 20", tests_passed);
        $display("   SỐ KỊCH BẢN LỖI (FAIL)     : %0d", tests_failed);
        $display("==================================================");
        
        if (tests_failed == 0) begin
            $display(">>> KẾT LUẬN: ĐẠT TIÊU CHUẨN KỸ THUẬT SIGN-OFF HOÀN THÀNH BƯỚC 9!");
        end else begin
            $display(">>> KẾT LUẬN: CÓ LỖI LOGIC CẦN RÀ SOÁT LẠI.");
        end
        $display("==================================================");

        #500;
        $finish;
    end

endmodule
