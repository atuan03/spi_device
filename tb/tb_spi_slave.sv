module tb_spi_slave;

    // Các dây tín hiệu giả lập
    logic clk_i;
    logic rst_ni;
    logic sclk_i;
    logic cs_ni;
    logic mosi_i;
    logic miso_o;

    // =================================================================
    // 1. MANG NHÀ MÁY VÀO TRONG MA TRẬN (Instantiation)
    // =================================================================
    spi_slave dut ( // dut = Device Under Test (Thiết bị đang được test)
        .clk_i  (clk_i),
        .rst_ni (rst_ni),
        .sclk_i (sclk_i),
        .cs_ni  (cs_ni),
        .mosi_i (mosi_i),
        .miso_o (miso_o)
    );

    // =================================================================
    // 2. MÁY PHÁT XUNG NHỊP (Clock Generator)
    // =================================================================
    initial begin
        clk_i = 0;
        forever #5 clk_i = ~clk_i;
    end

    // =================================================================
    // 3. KỊCH BẢN TEST (Test Sequence)
    // =================================================================
    initial begin
        // Cấp điện và đặt trạng thái ban đầu
        rst_ni = 0;
        sclk_i = 0;
        cs_ni  = 1;
        mosi_i = 0;

        // Nhả nút Reset để nhà máy bắt đầu chạy
        #20 rst_ni = 1;
        #20;

        // Bắt đầu giao dịch SPI (Kéo CS xuống mức 0)
        $display("--- BAT DAU GUI DU LIEU ---");
        cs_ni = 0; 
        #20; 

        // Gửi Byte 0xC1 (1100_0001) - MSB First
        send_spi_bit(1'b1);
        send_spi_bit(1'b1);
        send_spi_bit(1'b0);
        send_spi_bit(1'b0);
        send_spi_bit(1'b0);
        send_spi_bit(1'b0);
        send_spi_bit(1'b0);
        send_spi_bit(1'b1);

        // Kết thúc giao dịch (Kéo CS lên mức 1)
        #20 cs_ni = 1; 
        $display("--- KET THUC GIAO DICH ---");

        // Chờ một lúc rồi kết thúc mô phỏng
        #100 $finish;
    end

    // =================================================================
    // 4. HÀM CON HỖ TRỢ PHÁT SPI (Task)
    // =================================================================
    task send_spi_bit(input logic bit_val);
    begin
        mosi_i = bit_val; // Ném hàng lên băng chuyền
        #20;
        sclk_i = 1;       // Nảy clock lên (Slave nhặt hàng)
        #20;
        sclk_i = 0;       // Hạ clock xuống (Slave dịch bit)
    end
    endtask

    // =================================================================
    // 5. LƯU LẠI BIỂU ĐỒ SÓNG (Waveform Dump)
    // =================================================================
    initial begin
        $dumpfile("dv/spi_waveform.vcd");
        $dumpvars(0, tb_spi_slave);
    end

endmodule
