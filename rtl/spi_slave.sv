import tlul_pkg::*;
import spi_slave_reg_pkg::*;

module spi_slave (
    // 1. Dây hệ thống
    input  logic clk_i,
    input  logic rst_ni,
    // TL-UL slave interface
    input  tl_h2d_t tl_i,
    output tl_d2h_t tl_o,

    // SPI pins
    // 2. Dây SPI vật lý (Nối ra chân chip)
    input  logic sclk_i,
    input  logic cs_ni,
    input  logic mosi_i,
    output logic miso_o

    // Ghi chú: Ở môi trường thật, chỗ này sẽ có thêm cổng giao tiếp với CPU
    // (ví dụ: bus TL-UL) nhưng ta tạm ẩn đi để tập trung vào logic lõi.
);
	spi_slave_reg2hw_t reg2hw;
	spi_slave_hw2reg_t hw2reg;

	logic intg_err;
// --------------------------------------------------
// CTRL register signals
// --------------------------------------------------

logic spi_enable;
logic [1:0] spi_mode;
logic cpol;
logic cpha;

logic msb_first;

logic tpm_mode;
    // =================================================================
    // DÂY NỐI NỘI BỘ (Internal Wires)
    // =================================================================
    logic       rx_valid;
    logic [7:0] rx_data;
    // Dây từ FSM điều khiển FIFOs
    logic       payload_en;
    logic       header_done;

    // Dây dữ liệu của FIFOs
    logic [7:0] tx_data_out; // Đưa từ TX FIFO ra Core để phát
    logic       tx_ready;    // Core báo đã phát xong, lấy byte tiếp theo
	spi_slave_reg_top u_reg_top (
   	 .clk_i      (clk_i),
   	 .rst_ni     (rst_ni),

	    .tl_i       (tl_i),
	    .tl_o       (tl_o),

	    .reg2hw     (reg2hw),
	    .hw2reg     (hw2reg),

 	   .intg_err_o (intg_err)
	);
assign spi_enable = reg2hw.ctrl.enable.q;
assign spi_mode = reg2hw.ctrl.mode.q;
assign msb_first = reg2hw.ctrl.msb_first.q;

assign tpm_mode = reg2hw.ctrl.tpm_mode.q;
// Decode SPI mode
always_comb begin
  unique case (spi_mode)
    2'd0: begin
      cpol = 1'b0;
      cpha = 1'b0;
    end

    2'd1: begin
      cpol = 1'b0;
      cpha = 1'b1;
    end

    2'd2: begin
      cpol = 1'b1;
      cpha = 1'b0;
    end

    default: begin
      cpol = 1'b1;
      cpha = 1'b1;
    end
  endcase
end
    // =================================================================
    // KHỐI 1: BĂNG CHUYỀN SPI (Lấy từ Bước 3)
    // =================================================================
    spi_slave_core u_core (
        .clk_i      (clk_i),
        .rst_ni     (rst_ni),
        .sclk_i     (sclk_i),
        .cs_ni      (cs_ni),
        .mosi_i     (mosi_i),
        .miso_o     (miso_o),
        
        // Giả sử CPU đã cài đặt chạy Mode 0 (CPOL=0, CPHA=0)
        .cpol_i     (cpol),
        .cpha_i     (cpha),

        // Giao tiếp nội bộ
        .tx_data_i  (tx_data_out),
        .tx_ready_o (tx_ready),
        .rx_data_o  (rx_data),
        .rx_valid_o (rx_valid)
    );

    // =================================================================
    // KHỐI 2: BỘ NÃO QUẢN ĐỐC FSM (Lấy từ Bước 4)
    // =================================================================
    // Trích xuất tín hiệu cs_fall và cs_rise từ mạch dò cạnh của Core
    // (Để đơn giản, giả sử u_core đã xuất các tín hiệu này ra, 
    // thực tế bạn có thể cần lôi chúng ra khỏi u_core ở port list).
    
    spi_slave_fsm u_fsm (
        .clk_i         (clk_i),
        .rst_ni        (rst_ni),
        .cs_fall_i     (cs_fall), // Tạm cắm đất, sẽ nối với cs_fall thực tế
        .cs_rise_i     (cs_rise), // Tạm cắm đất, sẽ nối với cs_rise thực tế
        .rx_valid_i    (rx_valid),
        .rx_data_i     (rx_data),
        .header_done_o (header_done),
        .payload_en_o  (payload_en)
    );

    // =================================================================
    // KHỐI 3: KHO CHỨA (TX FIFO và RX FIFO)
    // =================================================================
    // Đây là 2 kho chứa siêu đơn giản (sâu 8 phần tử). 
    // Khi payload_en bật lên, cứ có rx_valid thì nhét vào kho RX.
    
    logic [7:0] rx_fifo [0:7];
    logic [2:0] rx_ptr; // Con trỏ chỉ vị trí cất hàng
//------------------------------------------------------
// Simple TX FIFO (Phase A Goal #3)
//------------------------------------------------------

logic [7:0] tx_fifo [0:7];

logic [2:0] tx_wr_ptr;
logic [2:0] tx_rd_ptr;

logic [3:0] tx_level;
logic [3:0] rx_level;
    always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            rx_ptr <= 3'd0;
            // Xóa kho RX
            for (int i=0; i<8; i++) rx_fifo[i] <= 8'h00;
        end else begin
            // Nếu Quản đốc cho phép bốc hàng VÀ băng chuyền có hàng mới
            if (payload_en && rx_valid) begin
                rx_fifo[rx_ptr] <= rx_data; // Cất vào kho
                rx_ptr          <= rx_ptr + 3'd1; // Tăng con trỏ lên
            end
        end
    end

    // Giả lập TX FIFO luôn có sẵn một byte (0xAA) để phát ra ngoài
   assign tx_data_out = tx_fifo[tx_rd_ptr];
endmodule
