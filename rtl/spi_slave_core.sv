module spi_slave_core (
    input  logic clk_i,
    input  logic rst_ni,

    // Giao tiếp SPI vật lý
    input  logic sclk_i,
    input  logic cs_ni,
    input  logic mosi_i,
    output logic miso_o,

    // Các chân cấu hình (tạm để trống cho Mode 0)
    input  logic cpol_i,
    input  logic cpha_i,

    // Giao tiếp với FIFO và Top module
    input  logic [7:0] tx_data_i,
    output logic       tx_ready_o,
    output logic [7:0] rx_data_o,
    output logic       rx_valid_o
);

    // =======================================================
    // 1. Mạch Đồng bộ hóa (2-FF Synchronizer)
    // =======================================================
    logic sclk_q1, sclk_q2;
    logic cs_q1, cs_q2;
    logic mosi_q1, mosi_q2;

    always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            sclk_q1 <= 0; sclk_q2 <= 0;
            cs_q1   <= 1; cs_q2   <= 1;
            mosi_q1 <= 0; mosi_q2 <= 0;
        end else begin
            sclk_q1 <= sclk_i; sclk_q2 <= sclk_q1;
            cs_q1   <= cs_ni;  cs_q2   <= cs_q1;
            mosi_q1 <= mosi_i; mosi_q2 <= mosi_q1;
        end
    end

    // =======================================================
    // 2. Mạch dò cạnh xung (Edge Detector)
    // =======================================================
    logic sclk_q3;
    logic cs_q3;
    always_ff @(posedge clk_i or negedge rst_ni) begin
	    if (!rst_ni)begin
	       	sclk_q3 <= 0;
		cs_q3 <= 1;
	end
	else begin        
	       	sclk_q3 <= sclk_q2;
		cs_q3 <= cs_q2;
	end
    end

logic sclk_rise;
logic sclk_fall;

logic cs_rise;
logic cs_fall;
assign sclk_rise =  sclk_q2 & ~sclk_q3;
assign sclk_fall = ~sclk_q2 &  sclk_q3;
assign cs_fall = ~cs_q2 & cs_q3;
assign cs_rise =  cs_q2 & ~cs_q3;
// =======================================================
    // 3. Thanh ghi dịch (Shift Register)
    // =======================================================
    logic [2:0] bit_cnt;
    logic [7:0] shift_reg;

    always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            bit_cnt    <= 3'd0;
            shift_reg  <= 8'd0;
            rx_valid_o <= 1'b0;
            rx_data_o  <= 8'd0;
        end else begin
            rx_valid_o <= 1'b0; // Tự động hạ xuống 0 ở nhịp tiếp theo
            
            if (!cs_q2) begin // Nếu Master đang gọi (CS = 0)
                if (sclk_rise) begin // Ngay lúc SCLK nảy lên
                    shift_reg <= {shift_reg[6:0], mosi_q2}; // Dịch trái
                    bit_cnt   <= bit_cnt + 3'd1;
                    
                    // Nếu đã nhận đủ 8 bit
                    if (bit_cnt == 3'd7) begin
                        rx_valid_o <= 1'b1;
                        rx_data_o  <= {shift_reg[6:0], mosi_q2};
                    end
                end
            end else begin
                bit_cnt <= 3'd0; // Reset bộ đếm khi kết thúc giao dịch
            end
        end
    end

    // Tín hiệu đầu ra
    assign miso_o     = shift_reg[7];
    assign tx_ready_o = 1'b0; 

endmodule
