`timescale 1ns / 1ps
module spi_byte_fifo #(
    parameter int DEPTH = 8,
    parameter int AW    = 3  // log2(DEPTH)
) (
    input  logic          sys_clk,
    input  logic          sys_rst_n,
    input  logic          clear,     // Xóa FIFO từ thanh ghi FIFO_CTRL
    
    // Cổng Ghi (Write Port)
    input  logic          we,
    input  logic [7:0]    din,
    output logic          full,
    
    // Cổng Đọc (Read Port)
    input  logic          re,
    output logic [7:0]    dout,
    output logic          empty,
    
    // Trạng thái (Báo cáo mức FIFO)
    output logic [AW:0]   level
);

    logic [7:0]    mem [0:DEPTH-1];
    logic [AW-1:0] wptr, rptr;
    logic [AW:0]   cnt;

    // Logic điều khiển con trỏ và đếm số lượng
    always_ff @(posedge sys_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            wptr <= '0; rptr <= '0; cnt  <= '0;
        end else if (clear) begin
            wptr <= '0; rptr <= '0; cnt  <= '0;
        end else begin
            // Thao tác ghi
            if (we && !full) begin 
                mem[wptr] <= din; 
                wptr      <= wptr + 1'b1; 
            end
            
            // Thao tác đọc
            if (re && !empty) begin
                rptr <= rptr + 1'b1;
            end
            
            // Cập nhật biến đếm (Tránh xung đột nếu vừa đọc vừa ghi)
            case ({we && !full, re && !empty})
                2'b10: cnt <= cnt + 1'b1; // Chỉ ghi
                2'b01: cnt <= cnt - 1'b1; // Chỉ đọc
                default: cnt <= cnt;      // Vừa đọc vừa ghi, hoặc không gì cả
            endcase
        end
    end

    // FWFT: Dữ liệu luôn xuất hiện ở cửa ra theo con trỏ đọc
    assign dout  = mem[rptr]; 
    assign full  = (cnt == 4'(DEPTH));
    assign empty = (cnt == 0);
    assign level = cnt;

endmodule
